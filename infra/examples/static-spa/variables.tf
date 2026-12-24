variable "aws_region" {
  description = "Primary AWS region for the S3 origin bucket"
  type        = string
  default     = "us-west-1"
}

variable "name_prefix" {
  description = "Naming prefix for S3/CloudFront resources"
  type        = string
  default     = "it-tools-static"
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name for static SPA assets"
  type        = string
}

variable "domain_name" {
  description = "Optional custom domain name for CloudFront"
  type        = string
  default     = ""
}
