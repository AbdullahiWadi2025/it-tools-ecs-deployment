variable "container_image" {
  description = "Docker image URI from ECR"
  type        = string
}

variable "container_port" {
  description = "Container listening port"
  type        = number
  default     = 8080
}

variable "subnet_ids" {
  description = "Subnets where ECS tasks will run"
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

variable "alb_security_group_id" {
  description = "ALB security group ID"
  type        = string
}