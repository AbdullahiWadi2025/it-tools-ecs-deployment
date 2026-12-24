data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  effective_healthcheck_cmd = var.container_healthcheck_cmd != null ? var.container_healthcheck_cmd : [
    "CMD-SHELL",
    "wget -qO- http://127.0.0.1:${var.container_port}/health >/dev/null || exit 1"
  ]
}

resource "aws_ecs_cluster" "main" {
  name = "${var.name_prefix}-cluster"

  setting {
    name  = "containerInsights"
    value = var.enable_container_insights ? "enabled" : "disabled"
  }

  tags = {
    Name = "${var.name_prefix}-ecs-cluster"
  }
}

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.name_prefix}-frontend"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = {
    Name = "${var.name_prefix}-frontend-logs"
  }
}

data "aws_iam_policy_document" "ecs_task_execution_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${data.aws_partition.current.partition}:ecs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "ecs_task_execution" {
  name               = "${var.name_prefix}-ecs-task-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_task_execution_trust.json

  tags = {
    Name = "${var.name_prefix}-ecs-execution-role"
  }
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Security group shell only — all ingress/egress rules are defined in root
# infra/main.tf using aws_vpc_security_group_*_rule to break the ALB<->ECS cycle.
resource "aws_security_group" "ecs_frontend" {
  name        = "${var.name_prefix}-ecs-frontend-sg"
  description = "Allow ingress from ALB container port and scoped egress for ECS tasks"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name_prefix}-ecs-frontend-sg"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_ecs_task_definition" "frontend" {
  family                   = "${var.name_prefix}-frontend-task"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn

  # Empty Fargate ephemeral volume mounted at /tmp so readonlyRootFilesystem = true
  # works cleanly for nginx PID/temp buffers (NO tmpfs on Fargate).
  volume {
    name = "tmp"
  }

  container_definitions = jsonencode([
    {
      # Fargate creates empty ephemeral volumes owned by root:root (0755).
      # Reusing the pinned app image avoids an extra pull while keeping the
      # main container non-root, read-only, and with ALL capabilities dropped.
      name                   = "tmp-init"
      image                  = var.container_image
      essential              = false
      user                   = "0:0"
      readonlyRootFilesystem = true
      entryPoint             = ["sh", "-c"]
      command                = ["chown ${var.container_user} /tmp && chmod 0700 /tmp"]

      linuxParameters = {
        capabilities = {
          drop = ["ALL"]
          add  = ["CHOWN", "FOWNER"]
        }
      }

      mountPoints = [
        {
          sourceVolume  = "tmp"
          containerPath = "/tmp"
          readOnly      = false
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"

        options = {
          awslogs-group         = aws_cloudwatch_log_group.ecs.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "tmp-init"
        }
      }
    },
    merge(
      {
        name                   = "${var.name_prefix}-frontend"
        image                  = var.container_image
        essential              = true
        user                   = var.container_user
        readonlyRootFilesystem = true
        stopTimeout            = 30

        dependsOn = [
          {
            containerName = "tmp-init"
            condition     = "SUCCESS"
          }
        ]

        linuxParameters = {
          capabilities = {
            drop = ["ALL"]
          }
        }

        mountPoints = [
          {
            sourceVolume  = "tmp"
            containerPath = "/tmp"
            readOnly      = false
          }
        ]

        portMappings = [
          {
            containerPort = var.container_port
            protocol      = "tcp"
          }
        ]

        logConfiguration = {
          logDriver = "awslogs"

          options = {
            awslogs-group         = aws_cloudwatch_log_group.ecs.name
            awslogs-region        = var.aws_region
            awslogs-stream-prefix = "ecs"
          }
        }
      },
      length(local.effective_healthcheck_cmd) > 0 ? {
        healthCheck = {
          command     = local.effective_healthcheck_cmd
          interval    = 30
          timeout     = 5
          retries     = 3
          startPeriod = 10
        }
      } : {}
    )
  ])

  tags = {
    Name = "${var.name_prefix}-frontend-task"
  }
}

resource "aws_ecs_service" "frontend" {
  name                              = "${var.name_prefix}-frontend-service"
  cluster                           = aws_ecs_cluster.main.id
  task_definition                   = aws_ecs_task_definition.frontend.arn
  desired_count                     = var.desired_count
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 30

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.ecs_frontend.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = var.target_group_arn
    container_name   = "${var.name_prefix}-frontend"
    container_port   = var.container_port
  }

  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }

  tags = {
    Name = "${var.name_prefix}-frontend-service"
  }
}

# ------------------------------------------------------------------------------
# Optional Application Auto Scaling (CPU Target Tracking)
# ------------------------------------------------------------------------------
resource "aws_appautoscaling_target" "ecs" {
  count = var.enable_autoscaling ? 1 : 0

  max_capacity       = var.autoscaling_max
  min_capacity       = var.autoscaling_min
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.frontend.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "cpu" {
  count = var.enable_autoscaling ? 1 : 0

  name               = "${var.name_prefix}-ecs-cpu-scaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs[0].resource_id
  scalable_dimension = aws_appautoscaling_target.ecs[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs[0].service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    target_value       = var.autoscaling_cpu_target
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}