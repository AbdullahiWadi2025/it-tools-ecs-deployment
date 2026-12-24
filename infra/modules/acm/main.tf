resource "aws_acm_certificate" "main" {
  domain_name       = var.domain_name
  validation_method = "DNS"

  tags = {
    Name = "${var.name_prefix}-acm-certificate"
  }

  lifecycle {
    create_before_destroy = true
  }
}

# DNS records are managed externally; this waits until ACM confirms validation
# before downstream listeners attach the certificate.
resource "aws_acm_certificate_validation" "main" {
  certificate_arn = aws_acm_certificate.main.arn
}