variable "name_prefix" {
  description = "Naming prefix for SNS, CloudWatch Alarms, and Budgets resources"
  type        = string
}

variable "alb_arn_suffix" {
  description = "ALB arn_suffix (NOT full ARN) for CloudWatch Alarm dimensions"
  type        = string
}

variable "tg_arn_suffix" {
  description = "ALB target group arn_suffix (NOT full ARN) for CloudWatch Alarm dimensions"
  type        = string
}

variable "ecs_cluster_name" {
  description = "ECS cluster name for CloudWatch Alarm dimensions"
  type        = string
}

variable "ecs_service_name" {
  description = "ECS service name for CloudWatch Alarm dimensions"
  type        = string
}

variable "alert_email" {
  description = "Optional email address subscribed to the SNS alert topic and budget notifications"
  type        = string
  default     = ""
}

variable "kms_key_arn" {
  description = "Optional customer-managed KMS key ARN for SNS encryption (MUST allow cloudwatch.amazonaws.com and budgets.amazonaws.com — do NOT use alias/aws/sns)"
  type        = string
  default     = null
}

variable "enable_budget_alerts" {
  description = "Create an AWS Budgets monthly cost budget with 50/80/100% actual and 100% forecasted alerts"
  type        = bool
  default     = false
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget threshold in USD"
  type        = number
  default     = 50

  validation {
    condition     = var.monthly_budget_usd > 0
    error_message = "monthly_budget_usd must be greater than 0."
  }
}
