variable "container_image" {
  description = "Docker image URI from ECR"
  type        = string
}

variable "container_port" {
  description = "Container listening port"
  type        = number
  default     = 8080
}