variable "name_prefix" {
  description = "Naming prefix for ACM resources"
  type        = string
  default     = "it-tools"
}

variable "domain_name" {
  description = "Domain name for ACM certificate"
  type        = string
}