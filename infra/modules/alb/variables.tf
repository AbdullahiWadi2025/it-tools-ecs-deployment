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