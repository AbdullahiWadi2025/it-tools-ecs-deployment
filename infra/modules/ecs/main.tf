resource "aws_ecs_cluster" "main" {
  name = "it-tools-cluster"

  tags = {
    Name = "it-tools-ecs-cluster"
  }
}

resource "aws_cloudwatch_log_group" "ecs" {
  name = "/ecs/it-tools-frontend"

  retention_in_days = 7

  tags = {
    Name = "it-tools-frontend-logs"
  }
}

resource "aws_iam_role" "ecs_task_execution" {
  name = "it-tools-ecs-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "it-tools-ecs-execution-role"
  }
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_security_group" "ecs_frontend" {
  name        = "it-tools-ecs-frontend-sg"
  description = "Allow traffic to ECS frontend container"

  vpc_id = var.vpc_id

  ingress {
    description = "Allow traffic from ALB"

    from_port = var.container_port
    to_port   = var.container_port
    protocol  = "tcp"

    security_groups = [
      var.alb_security_group_id
    ]
  }

  egress {
    description = "Allow outbound traffic"

    from_port = 0
    to_port   = 0
    protocol  = "-1"

    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "it-tools-ecs-frontend-sg"
  }
}
resource "aws_ecs_task_definition" "frontend" {
  family = "it-tools-frontend-task"

  requires_compatibilities = ["FARGATE"]

  network_mode = "awsvpc"

  cpu    = 512
  memory = 1024

  execution_role_arn = aws_iam_role.ecs_task_execution.arn

  container_definitions = jsonencode([
    {
      name = "it-tools-frontend"

      image = var.container_image

      essential = true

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
          awslogs-region        = "us-west-1"
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])

  tags = {
    Name = "it-tools-frontend-task"
  }
}

resource "aws_ecs_service" "frontend" {
  name = "it-tools-frontend-service"

  cluster = aws_ecs_cluster.main.id

  task_definition = aws_ecs_task_definition.frontend.arn

  desired_count = 1

  launch_type = "FARGATE"

  network_configuration {
    subnets = var.subnet_ids

    security_groups = [
      aws_security_group.ecs_frontend.id
    ]

    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = var.target_group_arn

    container_name = "it-tools-frontend"

    container_port = var.container_port
  }

  tags = {
    Name = "it-tools-frontend-service"
  }
}