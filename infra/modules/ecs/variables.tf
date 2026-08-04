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