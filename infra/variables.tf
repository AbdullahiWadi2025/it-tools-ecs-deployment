variable "project" {
  description = "Project name used in default naming and resource tags"
  type        = string
  default     = "it-tools"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project))
    error_message = "project must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Deployment environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "name_prefix" {
  description = "Optional explicit resource name prefix (defaults to '<project>-<environment>' when empty)"
  type        = string
  default     = ""

  validation {
    condition     = var.name_prefix == "" || can(regex("^[a-z0-9-]+$", var.name_prefix))
    error_message = "name_prefix must be empty or contain only lowercase letters, numbers, and hyphens."
  }
}

variable "owner" {
  description = "Owner or team tag value"
  type        = string
  default     = "platform-team"
}

variable "cost_center" {
  description = "Cost center tag value"
  type        = string
  default     = "engineering"
}

variable "aws_region" {
  description = "AWS region where resources are deployed"
  type        = string
  default     = "us-west-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier (e.g., us-west-1)."
  }
}

variable "azs" {
  description = "Availability Zones used for public and private subnets"
  type        = list(string)
  default     = ["us-west-1a", "us-west-1c"]

  validation {
    condition     = length(var.azs) >= 2
    error_message = "At least two Availability Zones are required."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (length must match azs)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]

  validation {
    condition     = alltrue([for c in var.public_subnet_cidrs : can(cidrhost(c, 0))])
    error_message = "All entries in public_subnet_cidrs must be valid IPv4 CIDR blocks."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (length must match azs)"
  type        = list(string)
  default     = ["10.0.3.0/24", "10.0.4.0/24"]

  validation {
    condition     = alltrue([for c in var.private_subnet_cidrs : can(cidrhost(c, 0))])
    error_message = "All entries in private_subnet_cidrs must be valid IPv4 CIDR blocks."
  }
}

variable "nat_gateway_count" {
  description = "Number of NAT Gateways (1 for dev cost control, 2 for prod multi-AZ HA)"
  type        = number
  default     = 1

  validation {
    condition     = var.nat_gateway_count >= 0 && var.nat_gateway_count <= 4 && floor(var.nat_gateway_count) == var.nat_gateway_count
    error_message = "nat_gateway_count must be an integer between 0 and 4."
  }
}

variable "domain_name" {
  description = "FQDN for the ACM certificate and HTTPS endpoint"
  type        = string
  default     = "tm.awstutorpro.com"

  validation {
    condition     = length(var.domain_name) >= 3 && can(regex("^[a-z0-9.-]+\\.[a-z]{2,}$", var.domain_name))
    error_message = "domain_name must be a valid lowercase domain name."
  }
}

variable "container_port" {
  description = "Container port exposed by the application"
  type        = number
  default     = 8080

  validation {
    condition     = var.container_port >= 1 && var.container_port <= 65535 && floor(var.container_port) == var.container_port
    error_message = "container_port must be an integer between 1 and 65535."
  }
}

variable "container_image_tag" {
  description = "Immutable ECR image tag (e.g., git SHA or release version)"
  type        = string
  default     = "v1.0.0"

  validation {
    condition     = length(trimspace(var.container_image_tag)) > 0
    error_message = "container_image_tag must not be empty."
  }
}

variable "cpu" {
  description = "Fargate task CPU units (dev default: 256; validate prod sizing)"
  type        = number
  default     = 256

  validation {
    condition     = contains([256, 512, 1024, 2048, 4096], var.cpu)
    error_message = "cpu must be a valid Fargate CPU value (256, 512, 1024, 2048, or 4096)."
  }
}

variable "memory" {
  description = "Fargate task memory in MiB (dev default: 512; validate prod sizing)"
  type        = number
  default     = 512

  validation {
    condition     = var.memory >= 512 && var.memory <= 30720
    error_message = "memory must be between 512 and 30720 MiB (matching valid Fargate CPU/memory combinations)."
  }
}

variable "desired_count" {
  description = "Desired number of ECS tasks (dev default: 1; use >= 2 for prod HA)"
  type        = number
  default     = 1

  validation {
    condition     = var.desired_count >= 0 && floor(var.desired_count) == var.desired_count
    error_message = "desired_count must be a non-negative integer."
  }
}

variable "log_retention_days" {
  description = "CloudWatch log group retention in days"
  type        = number
  default     = 7

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch Logs retention period."
  }
}

variable "enable_container_insights" {
  description = "Enable ECS Container Insights on the cluster"
  type        = bool
  default     = false
}

variable "enable_autoscaling" {
  description = "Enable ECS Application Auto Scaling (CPU target tracking)"
  type        = bool
  default     = false
}

variable "autoscaling_min" {
  description = "Minimum ECS task count when autoscaling is enabled"
  type        = number
  default     = 1

  validation {
    condition     = var.autoscaling_min >= 1 && floor(var.autoscaling_min) == var.autoscaling_min
    error_message = "autoscaling_min must be an integer >= 1."
  }
}

variable "autoscaling_max" {
  description = "Maximum ECS task count when autoscaling is enabled"
  type        = number
  default     = 4

  validation {
    condition     = var.autoscaling_max >= var.autoscaling_min && floor(var.autoscaling_max) == var.autoscaling_max
    error_message = "autoscaling_max must be an integer >= autoscaling_min."
  }
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs to CloudWatch Logs"
  type        = bool
  default     = false
}

variable "enable_alb_deletion_protection" {
  description = "Enable ALB deletion protection (recommended true for prod)"
  type        = bool
  default     = false
}

variable "enable_alb_access_logs" {
  description = "Enable ALB access logging to a dedicated encrypted S3 bucket"
  type        = bool
  default     = false
}

variable "enable_waf" {
  description = "Enable REGIONAL AWS WAFv2 WebACL on the ALB"
  type        = bool
  default     = false
}

variable "enable_kms_encryption" {
  description = "Create a customer-managed KMS key for ECR, CloudWatch Logs, and SNS encryption"
  type        = bool
  default     = false
}

variable "enable_budget_alerts" {
  description = "Create an AWS Budgets monthly cost budget with 50/80/100% actual and 100% forecasted alerts"
  type        = bool
  default     = false
}

variable "monthly_budget_usd" {
  description = "Monthly AWS budget threshold in USD"
  type        = number
  default     = 50

  validation {
    condition     = var.monthly_budget_usd > 0
    error_message = "monthly_budget_usd must be greater than 0."
  }
}

variable "alert_email" {
  description = "Optional email address for CloudWatch Alarm SNS subscriptions and AWS Budgets notifications"
  type        = string
  default     = ""

  validation {
    condition     = var.alert_email == "" || can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must be empty or a valid email address."
  }
}

variable "ecr_force_delete" {
  description = "Allow destroying a non-empty ECR repository (keep false for safety)"
  type        = bool
  default     = false
}