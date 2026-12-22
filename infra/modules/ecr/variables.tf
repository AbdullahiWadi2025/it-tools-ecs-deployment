variable "name_prefix" {
  description = "Naming prefix for ECR tags"
  type        = string
  default     = "it-tools"
}

variable "repository_name" {
  description = "ECR repository name"
  type        = string
}

variable "force_delete" {
  description = "Allow destroying the ECR repository even when it contains images"
  type        = bool
  default     = false
}

variable "enable_kms_encryption" {
  description = "Encrypt ECR images using customer-managed KMS key when kms_key_arn is provided"
  type        = bool
  default     = false
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for ECR encryption"
  type        = string
  default     = null
}

variable "keep_last_images" {
  description = "Maximum number of images to retain via lifecycle policy"
  type        = number
  default     = 15
}

variable "untagged_expiration_days" {
  description = "Days before untagged ECR images expire"
  type        = number
  default     = 7
}