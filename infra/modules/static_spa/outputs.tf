output "bucket_name" {
  description = "Private S3 bucket name for uploading built SPA assets"
  value       = aws_s3_bucket.spa.id
}

output "bucket_arn" {
  description = "ARN of the private S3 origin bucket"
  value       = aws_s3_bucket.spa.arn
}

output "distribution_id" {
  description = "CloudFront distribution ID"
  value       = aws_cloudfront_distribution.spa.id
}

output "distribution_domain_name" {
  description = "CloudFront distribution domain name"
  value       = aws_cloudfront_distribution.spa.domain_name
}
