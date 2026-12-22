output "certificate_arn" {
  description = "Validated ACM certificate ARN"

  value = aws_acm_certificate_validation.main.certificate_arn
}

output "domain_validation_options" {
  description = "ACM DNS validation records"

  value = aws_acm_certificate.main.domain_validation_options
}