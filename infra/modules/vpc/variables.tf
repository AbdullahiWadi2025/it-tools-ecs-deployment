variable "name_prefix" {
  description = "Naming prefix for VPC resources"
  type        = string
  default     = "it-tools"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "availability_zones" {
  description = "Availability zones used for subnets"
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2
    error_message = "At least two availability zones are required."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (must match availability_zones length)"
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (must match availability_zones length)"
  type        = list(string)
}

variable "nat_gateway_count" {
  description = "Number of NAT Gateways (0, 1 for dev, or length(availability_zones) for prod HA)"
  type        = number
  default     = 1

  validation {
    condition     = var.nat_gateway_count >= 0 && floor(var.nat_gateway_count) == var.nat_gateway_count
    error_message = "nat_gateway_count must be a non-negative integer."
  }
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs to CloudWatch Logs"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Retention period in days for VPC Flow Logs CloudWatch log group"
  type        = number
  default     = 7
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN to encrypt VPC Flow Logs CloudWatch log group"
  type        = string
  default     = null
}