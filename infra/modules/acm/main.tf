resource "aws_acm_certificate" "main" {
  domain_name = var.domain_name

  validation_method = "DNS"

  tags = {
    Name = "it-tools-acm-certificate"
  }

  lifecycle {
    create_before_destroy = true
  }
}