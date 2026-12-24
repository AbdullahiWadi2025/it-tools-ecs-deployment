variable "name_prefix" {
  description = "Naming prefix for ECS resources"
  type        = string
  default     = "it-tools"
}

variable "aws_region" {
  description = "AWS region used for CloudWatch log streaming"
  type        = string
  default     = "us-west-1"
}

variable "container_image" {
  description = "Full Docker image URI from ECR (e.g., <repo>:<tag>)"
  type        = string
}

variable "container_port" {
  description = "Container listening port"
  type        = number
  default     = 8080
}

variable "container_user" {
  description = "UID:GID user running the container process (default 101:101 for nginx:alpine; e.g., 65532:65532 for distroless nonroot)"
  type        = string
  default     = "101:101"
}

variable "container_healthcheck_cmd" {
  description = "Optional ECS container healthCheck command list (defaults to wget on /health; pass [] to omit for distroless images without shell/wget)"
  type        = list(string)
  default     = null
}

variable "cpu" {
  description = "Fargate task CPU units (dev default: 256; validate higher sizing for production)"
  type        = number
  default     = 256
}

variable "memory" {
  description = "Fargate task memory in MiB (dev default: 512; validate higher sizing for production)"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Desired number of ECS tasks (dev default: 1; use >= 2 across AZs for production HA)"
  type        = number
  default     = 1
}

variable "log_retention_days" {
  description = "CloudWatch log group retention in days"
  type        = number
  default     = 7
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN to encrypt ECS CloudWatch log group"
  type        = string
  default     = null
}

variable "enable_container_insights" {
  description = "Enable ECS Container Insights on the cluster"
  type        = bool
  default     = false
}

variable "enable_autoscaling" {
  description = "Enable Application Auto Scaling for the ECS service"
  type        = bool
  default     = false
}

variable "autoscaling_min" {
  description = "Minimum ECS task count when autoscaling is enabled"
  type        = number
  default     = 1
}

variable "autoscaling_max" {
  description = "Maximum ECS task count when autoscaling is enabled"
  type        = number
  default     = 4
}

variable "autoscaling_cpu_target" {
  description = "Target average CPU utilization (%) for autoscaling"
  type        = number
  default     = 70
}

variable "subnet_ids" {
  description = "Private subnets where ECS tasks will run"
  type        = list(string)
}

variable "vpc_id" {
  description = "VPC ID where ECS runs"
  type        = string
}

variable "target_group_arn" {
  description = "ALB target group ARN for ECS service"
  type        = string
}