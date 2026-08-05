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
  description = "ACM certificate ARN"

  type = string
}