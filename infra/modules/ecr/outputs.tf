output "repository_url" {
  description = "URL of the ECR repository"
  value       = aws_ecr_repository.it_tools_frontend.repository_url
}

output "repository_arn" {
  description = "ARN of the ECR repository"
  value       = aws_ecr_repository.it_tools_frontend.arn
}

output "repository_name" {
  description = "Name of the ECR repository"
  value       = aws_ecr_repository.it_tools_frontend.name
}