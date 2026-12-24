data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  name_prefix = var.name_prefix != "" ? var.name_prefix : "${var.project}-${var.environment}"
  kms_key_arn = var.enable_kms_encryption ? aws_kms_key.main[0].arn : null
}

# ------------------------------------------------------------------------------
# Optional Customer-Managed KMS Key (shared by ECR, CloudWatch Logs, SNS)
# Explicitly grants cloudwatch.amazonaws.com and budgets.amazonaws.com so
# alarms and budget alerts can publish encrypted SNS notifications.
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "kms" {
  count = var.enable_kms_encryption ? 1 : 0

  statement {
    sid       = "EnableAccountRootPermissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }

  statement {
    sid    = "AllowCloudWatchLogsEncryption"
    effect = "Allow"
    actions = [
      "kms:Decrypt*",
      "kms:Describe*",
      "kms:Encrypt*",
      "kms:GenerateDataKey*",
      "kms:ReEncrypt*"
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.region}.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:*"]
    }
  }

  statement {
    sid    = "AllowCloudWatchAlarmsAndBudgetsSNS"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey*"
    ]
    resources = ["*"]

    principals {
      type = "Service"
      identifiers = [
        "cloudwatch.amazonaws.com",
        "budgets.amazonaws.com"
      ]
    }
  }
}

resource "aws_kms_key" "main" {
  count = var.enable_kms_encryption ? 1 : 0

  description             = "${local.name_prefix} shared encryption key (ECR, Logs, SNS)"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms[0].json

  tags = {
    Name = "${local.name_prefix}-kms-key"
  }
}

resource "aws_kms_alias" "main" {
  count = var.enable_kms_encryption ? 1 : 0

  name          = "alias/${local.name_prefix}"
  target_key_id = aws_kms_key.main[0].key_id
}

# ------------------------------------------------------------------------------
# Core Infrastructure Modules
# ------------------------------------------------------------------------------
module "vpc" {
  source = "./modules/vpc"

  name_prefix          = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  nat_gateway_count    = var.nat_gateway_count
  enable_vpc_flow_logs = var.enable_vpc_flow_logs
  log_retention_days   = var.log_retention_days
  kms_key_arn          = local.kms_key_arn
}

module "ecr" {
  source = "./modules/ecr"

  name_prefix           = local.name_prefix
  repository_name       = "${local.name_prefix}-frontend"
  force_delete          = var.ecr_force_delete
  enable_kms_encryption = var.enable_kms_encryption
  kms_key_arn           = local.kms_key_arn
}

module "acm" {
  source = "./modules/acm"

  name_prefix = local.name_prefix
  domain_name = var.domain_name
}

module "alb" {
  source = "./modules/alb"

  name_prefix                = local.name_prefix
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.public_subnet_ids
  container_port             = var.container_port
  certificate_arn            = module.acm.certificate_arn
  enable_deletion_protection = var.enable_alb_deletion_protection
  enable_alb_access_logs     = var.enable_alb_access_logs
  enable_waf                 = var.enable_waf
}

module "ecs" {
  source = "./modules/ecs"

  name_prefix               = local.name_prefix
  aws_region                = var.aws_region
  vpc_id                    = module.vpc.vpc_id
  subnet_ids                = module.vpc.private_subnet_ids
  container_image           = "${module.ecr.repository_url}:${var.container_image_tag}"
  container_port            = var.container_port
  cpu                       = var.cpu
  memory                    = var.memory
  desired_count             = var.desired_count
  log_retention_days        = var.log_retention_days
  kms_key_arn               = local.kms_key_arn
  enable_container_insights = var.enable_container_insights
  enable_autoscaling        = var.enable_autoscaling
  autoscaling_min           = var.autoscaling_min
  autoscaling_max           = var.autoscaling_max
  target_group_arn          = module.alb.tg_arn
}

# ------------------------------------------------------------------------------
# Standalone Security Group Rules (breaks ALB <-> ECS circular dependency)
# ------------------------------------------------------------------------------
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = module.alb.alb_sg_id
  description       = "Allow HTTP from internet (redirects to HTTPS)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = module.alb.alb_sg_id
  description       = "Allow HTTPS from internet"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_ecs" {
  security_group_id            = module.alb.alb_sg_id
  description                  = "Allow ALB egress only to ECS frontend container port"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = module.ecs.ecs_security_group_id
}

resource "aws_vpc_security_group_ingress_rule" "ecs_from_alb" {
  security_group_id            = module.ecs.ecs_security_group_id
  description                  = "Allow ingress only from ALB security group"
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  referenced_security_group_id = module.alb.alb_sg_id
}

resource "aws_vpc_security_group_egress_rule" "ecs_https" {
  security_group_id = module.ecs.ecs_security_group_id
  description       = "Allow HTTPS egress for ECR pulls and CloudWatch Logs APIs"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "ecs_dns_tcp" {
  security_group_id = module.ecs.ecs_security_group_id
  description       = "Allow DNS TCP egress within VPC"
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_cidr
}

resource "aws_vpc_security_group_egress_rule" "ecs_dns_udp" {
  security_group_id = module.ecs.ecs_security_group_id
  description       = "Allow DNS UDP egress within VPC"
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_cidr
}

# ------------------------------------------------------------------------------
# Observability (SNS Alerts, CloudWatch Alarms, Optional Budgets)
# ------------------------------------------------------------------------------
module "observability" {
  source = "./modules/observability"

  name_prefix          = local.name_prefix
  alb_arn_suffix       = module.alb.alb_arn_suffix
  tg_arn_suffix        = module.alb.tg_arn_suffix
  ecs_cluster_name     = module.ecs.cluster_name
  ecs_service_name     = module.ecs.service_name
  alert_email          = var.alert_email
  kms_key_arn          = local.kms_key_arn
  enable_budget_alerts = var.enable_budget_alerts
  monthly_budget_usd   = var.monthly_budget_usd
}