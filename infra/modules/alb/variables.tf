variable "name_prefix" {
  description = "Naming prefix for ALB, SG, log bucket, and WAF resources"
  type        = string
  default     = "it-tools"
}

variable "vpc_id" {
  description = "VPC ID where the ALB will be created"
  type        = string
}

variable "subnet_ids" {
  description = "Public subnets for the ALB"
  type        = list(string)
}

variable "container_port" {
  description = "Port where the ECS container listens"
  type        = number
  default     = 8080
}

variable "certificate_arn" {
  description = "Validated ACM certificate ARN"
  type        = string
}

variable "enable_deletion_protection" {
  description = "Enable ALB deletion protection"
  type        = bool
  default     = false
}

variable "enable_alb_access_logs" {
  description = "Create an encrypted S3 bucket and enable ALB access logs"
  type        = bool
  default     = false
}

variable "access_logs_expiration_days" {
  description = "Days before ALB access logs expire"
  type        = number
  default     = 30
}

variable "enable_waf" {
  description = "Attach a REGIONAL AWS WAFv2 WebACL with AWS managed common rules and rate limiting"
  type        = bool
  default     = false
}

variable "waf_rate_limit" {
  description = "WAFv2 rate-based rule threshold per 5-minute window per IP"
  type        = number
  default     = 2000
}