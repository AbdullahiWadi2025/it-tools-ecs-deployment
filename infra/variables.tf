variable "aws_region" {
  description = "AWS region where resources are deployed"
  type        = string
  default     = "us-west-1"
}

variable "container_port" {
  description = "Container port exposed by the application"
  type        = number
  default     = 8080
}