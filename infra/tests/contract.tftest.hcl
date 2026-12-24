mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:iam::123456789012:root"
      user_id    = "123456789012"
    }
  }

  mock_data "aws_region" {
    defaults = {
      name   = "us-west-1"
      region = "us-west-1"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_elb_service_account" {
    defaults = {
      arn = "arn:aws:iam::027434742980:root"
      id  = "027434742980"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

# ------------------------------------------------------------------------------
# Root-level integration plans (dev defaults & prod-hardened toggles)
# ------------------------------------------------------------------------------
run "root_dev_defaults" {
  command = plan

  assert {
    condition     = var.aws_region == "us-west-1"
    error_message = "Default aws_region must be us-west-1."
  }

  assert {
    condition     = var.cpu == 256 && var.memory == 512 && var.desired_count == 1 && var.ecr_force_delete == false
    error_message = "Dev defaults must be cpu=256, memory=512, desired_count=1, ecr_force_delete=false."
  }

  assert {
    condition     = length(output.public_subnet_ids) == 2 && length(output.private_subnet_ids) == 2
    error_message = "Expected 2 public and 2 private subnet outputs."
  }

  assert {
    condition     = length(aws_kms_key.main) == 0 && output.kms_key_arn == null
    error_message = "Dev defaults should not create a customer-managed KMS key."
  }

  assert {
    condition     = module.alb.waf_web_acl_arn == null && module.observability.budget_name == null
    error_message = "Dev defaults must keep WAF and AWS Budgets disabled."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb_http.from_port == 80 && aws_vpc_security_group_ingress_rule.alb_https.from_port == 443
    error_message = "ALB SG rules must allow TCP 80 and 443 ingress."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.ecs_from_alb.from_port == var.container_port && aws_vpc_security_group_egress_rule.alb_to_ecs.to_port == var.container_port
    error_message = "ALB <-> ECS SG rules must match var.container_port."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.ecs_https.from_port == 443 && aws_vpc_security_group_egress_rule.ecs_dns_tcp.from_port == 53 && aws_vpc_security_group_egress_rule.ecs_dns_udp.from_port == 53
    error_message = "ECS egress must be scoped to HTTPS (443) and VPC DNS (53/tcp, 53/udp)."
  }
}

run "root_prod_hardened" {
  command = plan

  variables {
    environment                    = "prod"
    nat_gateway_count              = 2
    enable_autoscaling             = true
    autoscaling_min                = 2
    autoscaling_max                = 6
    desired_count                  = 2
    cpu                            = 512
    memory                         = 1024
    enable_vpc_flow_logs           = true
    enable_alb_deletion_protection = true
    enable_alb_access_logs         = true
    enable_waf                     = true
    enable_kms_encryption          = true
    enable_budget_alerts           = true
    alert_email                    = "ops@example.com"
  }

  assert {
    condition     = length(aws_kms_key.main) == 1 && aws_kms_key.main[0].enable_key_rotation == true
    error_message = "Prod must create a rotating customer-managed KMS key."
  }

  override_resource {
    target          = module.alb.aws_wafv2_web_acl.main[0]
    override_during = plan
    values = {
      arn = "arn:aws:wafv2:us-west-1:123456789012:regional/webacl/it-tools-prod-alb-waf/00000000-0000-0000-0000-000000000000"
    }
  }

  assert {
    condition     = module.observability.budget_name == "it-tools-prod-monthly-cost-budget"
    error_message = "Prod must output AWS Budget name 'it-tools-prod-monthly-cost-budget'."
  }

  assert {
    condition     = module.alb.waf_web_acl_arn == "arn:aws:wafv2:us-west-1:123456789012:regional/webacl/it-tools-prod-alb-waf/00000000-0000-0000-0000-000000000000"
    error_message = "Prod must output the attached WAF WebACL ARN."
  }
}

# ------------------------------------------------------------------------------
# VPC Module Contracts (dev & prod)
# ------------------------------------------------------------------------------
run "vpc_dev_contract" {
  command = plan

  module {
    source = "./modules/vpc"
  }

  variables {
    name_prefix          = "it-tools-dev"
    vpc_cidr             = "10.0.0.0/16"
    availability_zones   = ["us-west-1a", "us-west-1c"]
    public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.3.0/24", "10.0.4.0/24"]
    nat_gateway_count    = 1
    enable_vpc_flow_logs = false
    log_retention_days   = 7
    kms_key_arn          = null
  }

  assert {
    condition     = alltrue([for s in aws_subnet.public : s.map_public_ip_on_launch == false])
    error_message = "All public subnets must set map_public_ip_on_launch = false."
  }

  assert {
    condition     = aws_vpc_endpoint.s3.vpc_endpoint_type == "Gateway"
    error_message = "S3 VPC endpoint must be Gateway type."
  }

  assert {
    condition     = aws_default_security_group.default.tags["Name"] == "it-tools-dev-default-sg-locked"
    error_message = "Default VPC security group resource must be managed and locked down."
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 1 && length(aws_flow_log.main) == 0
    error_message = "Dev VPC must have 1 NAT Gateway and 0 flow logs."
  }
}

run "vpc_dev_default_sg_apply" {
  command = apply

  module {
    source = "./modules/vpc"
  }

  variables {
    name_prefix          = "it-tools-dev"
    vpc_cidr             = "10.0.0.0/16"
    availability_zones   = ["us-west-1a", "us-west-1c"]
    public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.3.0/24", "10.0.4.0/24"]
    nat_gateway_count    = 1
    enable_vpc_flow_logs = false
    log_retention_days   = 7
    kms_key_arn          = null
  }

  assert {
    condition     = length(aws_default_security_group.default.ingress) == 0 && length(aws_default_security_group.default.egress) == 0
    error_message = "Default VPC security group must have zero ingress and egress rules."
  }
}

run "vpc_prod_contract" {
  command = plan

  module {
    source = "./modules/vpc"
  }

  variables {
    name_prefix          = "it-tools-prod"
    vpc_cidr             = "10.0.0.0/16"
    availability_zones   = ["us-west-1a", "us-west-1c"]
    public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
    private_subnet_cidrs = ["10.0.3.0/24", "10.0.4.0/24"]
    nat_gateway_count    = 2
    enable_vpc_flow_logs = true
    log_retention_days   = 30
    kms_key_arn          = "arn:aws:kms:us-west-1:123456789012:key/test-key"
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 2 && length(aws_flow_log.main) == 1
    error_message = "Prod VPC must have 2 NAT Gateways and 1 VPC Flow Log."
  }
}

# ------------------------------------------------------------------------------
# ECR Module Contract
# ------------------------------------------------------------------------------
run "ecr_contract" {
  command = plan

  module {
    source = "./modules/ecr"
  }

  variables {
    name_prefix           = "it-tools-dev"
    repository_name       = "it-tools-dev-frontend"
    force_delete          = false
    enable_kms_encryption = false
    kms_key_arn           = null
  }

  assert {
    condition     = aws_ecr_repository.it_tools_frontend.image_tag_mutability == "IMMUTABLE"
    error_message = "ECR image_tag_mutability must be IMMUTABLE."
  }

  assert {
    condition     = aws_ecr_repository.it_tools_frontend.image_scanning_configuration[0].scan_on_push == true
    error_message = "ECR scan_on_push must be true."
  }

  assert {
    condition     = aws_ecr_repository.it_tools_frontend.force_delete == false
    error_message = "ECR force_delete must default to false."
  }

  assert {
    condition     = length(jsondecode(aws_ecr_lifecycle_policy.it_tools_frontend.policy).rules) >= 1
    error_message = "ECR lifecycle policy must define at least one expiration rule."
  }
}

# ------------------------------------------------------------------------------
# ALB Module Contracts (dev & prod)
# ------------------------------------------------------------------------------
run "alb_dev_contract" {
  command = plan

  module {
    source = "./modules/alb"
  }

  variables {
    name_prefix                = "it-tools-dev"
    vpc_id                     = "vpc-12345678"
    subnet_ids                 = ["subnet-1", "subnet-2"]
    container_port             = 8080
    certificate_arn            = "arn:aws:acm:us-west-1:123456789012:certificate/test"
    enable_deletion_protection = false
    enable_alb_access_logs     = false
    enable_waf                 = false
  }

  assert {
    condition     = aws_lb.main.drop_invalid_header_fields == true
    error_message = "ALB must set drop_invalid_header_fields = true."
  }

  assert {
    condition     = tostring(aws_lb_target_group.frontend.deregistration_delay) == "30"
    error_message = "ALB target group deregistration_delay must be 30."
  }

  assert {
    condition     = aws_lb.main.enable_deletion_protection == false && length(aws_wafv2_web_acl.main) == 0 && length(aws_s3_bucket.access_logs) == 0
    error_message = "Dev ALB must disable deletion protection, WAF, and access logs bucket."
  }
}

run "alb_prod_contract" {
  command = plan

  module {
    source = "./modules/alb"
  }

  variables {
    name_prefix                = "it-tools-prod"
    vpc_id                     = "vpc-12345678"
    subnet_ids                 = ["subnet-1", "subnet-2"]
    container_port             = 8080
    certificate_arn            = "arn:aws:acm:us-west-1:123456789012:certificate/test"
    enable_deletion_protection = true
    enable_alb_access_logs     = true
    enable_waf                 = true
  }

  assert {
    condition     = aws_lb.main.enable_deletion_protection == true && aws_lb.main.drop_invalid_header_fields == true
    error_message = "Prod ALB must enable deletion protection and drop_invalid_header_fields."
  }

  assert {
    condition     = length(aws_wafv2_web_acl.main) == 1 && aws_wafv2_web_acl.main[0].scope == "REGIONAL"
    error_message = "Prod ALB must attach a REGIONAL WAFv2 WebACL."
  }

  assert {
    condition     = length(aws_s3_bucket.access_logs) == 1 && length(aws_s3_bucket_public_access_block.access_logs) == 1
    error_message = "Prod ALB must create an access logs S3 bucket with public access blocked."
  }
}

# ------------------------------------------------------------------------------
# ECS Module Contracts (dev & prod)
# ------------------------------------------------------------------------------
run "ecs_dev_contract" {
  command = plan

  module {
    source = "./modules/ecs"
  }

  variables {
    name_prefix               = "it-tools-dev"
    aws_region                = "us-west-1"
    vpc_id                    = "vpc-12345678"
    subnet_ids                = ["subnet-priv-1", "subnet-priv-2"]
    container_image           = "123456789012.dkr.ecr.us-west-1.amazonaws.com/it-tools-dev-frontend:v1.0.0"
    container_port            = 8080
    cpu                       = 256
    memory                    = 512
    desired_count             = 1
    log_retention_days        = 7
    kms_key_arn               = null
    enable_container_insights = false
    enable_autoscaling        = false
    autoscaling_min           = 1
    autoscaling_max           = 4
    target_group_arn          = "arn:aws:elasticloadbalancing:us-west-1:123456789012:targetgroup/test/12345"
  }

  assert {
    condition     = aws_ecs_service.frontend.deployment_circuit_breaker[0].enable == true && aws_ecs_service.frontend.deployment_circuit_breaker[0].rollback == true
    error_message = "ECS service must enable deployment_circuit_breaker with rollback = true."
  }

  assert {
    condition     = aws_ecs_service.frontend.health_check_grace_period_seconds == 30
    error_message = "ECS service health_check_grace_period_seconds must be 30."
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.frontend.container_definitions)[0].readonlyRootFilesystem == true
    error_message = "Container must set readonlyRootFilesystem = true."
  }

  assert {
    condition     = jsondecode(aws_ecs_task_definition.frontend.container_definitions)[0].stopTimeout == 30
    error_message = "Container must set stopTimeout = 30."
  }

  assert {
    condition     = tolist(jsondecode(aws_ecs_task_definition.frontend.container_definitions)[0].linuxParameters.capabilities.drop) == tolist(["ALL"])
    error_message = "Container must drop ALL Linux capabilities."
  }

  assert {
    condition     = anytrue([for mp in jsondecode(aws_ecs_task_definition.frontend.container_definitions)[0].mountPoints : mp.containerPath == "/tmp" && mp.sourceVolume == "tmp" && mp.readOnly == false])
    error_message = "Container must mount writable volume 'tmp' at /tmp."
  }

  assert {
    condition     = anytrue([for v in aws_ecs_task_definition.frontend.volume : v.name == "tmp"]) && !can(jsondecode(aws_ecs_task_definition.frontend.container_definitions)[0].linuxParameters.tmpfs)
    error_message = "Task definition must declare ephemeral volume 'tmp' and must NOT use tmpfs on Fargate."
  }

  assert {
    condition     = length(aws_appautoscaling_target.ecs) == 0 && length(aws_appautoscaling_policy.cpu) == 0
    error_message = "Dev ECS should disable autoscaling by default."
  }
}

run "ecs_prod_contract" {
  command = plan

  module {
    source = "./modules/ecs"
  }

  variables {
    name_prefix               = "it-tools-prod"
    aws_region                = "us-west-1"
    vpc_id                    = "vpc-12345678"
    subnet_ids                = ["subnet-priv-1", "subnet-priv-2"]
    container_image           = "123456789012.dkr.ecr.us-west-1.amazonaws.com/it-tools-prod-frontend:v1.0.0"
    container_port            = 8080
    cpu                       = 512
    memory                    = 1024
    desired_count             = 2
    log_retention_days        = 30
    kms_key_arn               = "arn:aws:kms:us-west-1:123456789012:key/test-key"
    enable_container_insights = true
    enable_autoscaling        = true
    autoscaling_min           = 2
    autoscaling_max           = 6
    target_group_arn          = "arn:aws:elasticloadbalancing:us-west-1:123456789012:targetgroup/test/12345"
  }

  assert {
    condition     = length(aws_appautoscaling_target.ecs) == 1 && length(aws_appautoscaling_policy.cpu) == 1
    error_message = "Prod ECS must create autoscaling target and CPU scaling policy."
  }
}

# ------------------------------------------------------------------------------
# Observability Module Contracts (dev & prod)
# ------------------------------------------------------------------------------
run "observability_dev_contract" {
  command = plan

  module {
    source = "./modules/observability"
  }

  variables {
    name_prefix          = "it-tools-dev"
    alb_arn_suffix       = "app/it-tools-dev-alb/123456"
    tg_arn_suffix        = "targetgroup/it-tools-dev-frontend-tg/123456"
    ecs_cluster_name     = "it-tools-dev-cluster"
    ecs_service_name     = "it-tools-dev-frontend-service"
    alert_email          = ""
    kms_key_arn          = null
    enable_budget_alerts = false
    monthly_budget_usd   = 50
  }

  assert {
    condition = length([
      aws_cloudwatch_metric_alarm.unhealthy_hosts.alarm_name,
      aws_cloudwatch_metric_alarm.elb_5xx.alarm_name,
      aws_cloudwatch_metric_alarm.target_5xx.alarm_name,
      aws_cloudwatch_metric_alarm.ecs_cpu_high.alarm_name,
      aws_cloudwatch_metric_alarm.ecs_memory_high.alarm_name,
    ]) == 5
    error_message = "Observability module must create 5 CloudWatch Alarms."
  }

  assert {
    condition     = length(aws_budgets_budget.monthly) == 0 && length(aws_sns_topic_subscription.email) == 0
    error_message = "Dev observability must create 0 budgets and 0 email subscriptions by default."
  }
}

run "observability_prod_contract" {
  command = plan

  module {
    source = "./modules/observability"
  }

  variables {
    name_prefix          = "it-tools-prod"
    alb_arn_suffix       = "app/it-tools-prod-alb/123456"
    tg_arn_suffix        = "targetgroup/it-tools-prod-frontend-tg/123456"
    ecs_cluster_name     = "it-tools-prod-cluster"
    ecs_service_name     = "it-tools-prod-frontend-service"
    alert_email          = "ops@example.com"
    kms_key_arn          = "arn:aws:kms:us-west-1:123456789012:key/test-key"
    enable_budget_alerts = true
    monthly_budget_usd   = 150
  }

  assert {
    condition     = length(aws_budgets_budget.monthly) == 1 && length(aws_sns_topic_subscription.email) == 1
    error_message = "Prod observability must create 1 AWS Budget and 1 email SNS subscription."
  }
}
