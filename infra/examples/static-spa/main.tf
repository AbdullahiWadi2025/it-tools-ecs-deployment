# Optional ACM certificate in us-east-1 when using a custom domain with CloudFront
resource "aws_acm_certificate" "cdn" {
  count    = var.domain_name != "" ? 1 : 0
  provider = aws.us_east_1

  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_acm_certificate_validation" "cdn" {
  count    = var.domain_name != "" ? 1 : 0
  provider = aws.us_east_1

  certificate_arn = aws_acm_certificate.cdn[0].arn
}

module "static_spa" {
  source = "../../modules/static_spa"

  name_prefix         = var.name_prefix
  bucket_name         = var.bucket_name
  domain_name         = var.domain_name
  acm_certificate_arn = var.domain_name != "" ? aws_acm_certificate_validation.cdn[0].certificate_arn : ""
}

output "distribution_domain_name" {
  value = module.static_spa.distribution_domain_name
}

output "bucket_name" {
  value = module.static_spa.bucket_name
}
