variable "name_prefix" {
  description = "Naming prefix for S3/CloudFront resources"
  type        = string
}

variable "bucket_name" {
  description = "Globally unique S3 bucket name for static SPA assets"
  type        = string
}

variable "domain_name" {
  description = "Optional custom domain name for CloudFront (requires acm_certificate_arn in us-east-1)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "Optional validated ACM certificate ARN in us-east-1 for CloudFront custom domain"
  type        = string
  default     = ""
}

variable "price_class" {
  description = "CloudFront price class"
  type        = string
  default     = "PriceClass_100"
}

variable "content_security_policy" {
  description = "Content-Security-Policy header value"
  type        = string
  default     = "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self' data:; worker-src 'self' blob:; connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; form-action 'self';"
}

variable "force_destroy" {
  description = "Allow destroying the S3 bucket even if it contains objects"
  type        = bool
  default     = false
}
