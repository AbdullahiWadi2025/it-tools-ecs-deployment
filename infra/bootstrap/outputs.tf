output "state_bucket_name" {
  description = "Name of the S3 remote state bucket"
  value       = aws_s3_bucket.tfstate.id
}

output "state_bucket_arn" {
  description = "ARN of the S3 remote state bucket"
  value       = aws_s3_bucket.tfstate.arn
}

output "oidc_provider_arn" {
  description = "ARN of the GitHub Actions OIDC IAM provider"
  value       = local.oidc_provider_arn
}

output "ecr_push_role_arn" {
  description = "IAM role ARN for building and pushing container images to ECR"
  value       = aws_iam_role.ecr_push.arn
}

output "ecs_deploy_role_arn" {
  description = "IAM role ARN for deploying new revisions to ECS"
  value       = aws_iam_role.ecs_deploy.arn
}

output "tf_plan_role_arn" {
  description = "IAM role ARN for read-only Terraform plans"
  value       = aws_iam_role.tf_plan.arn
}

output "tf_apply_role_arn" {
  description = "IAM role ARN for production-environment Terraform applies"
  value       = aws_iam_role.tf_apply.arn
}

output "tf_destroy_role_arn" {
  description = "IAM role ARN for destroy-environment Terraform teardowns (null when enable_destroy_role = false)"
  value       = var.enable_destroy_role ? aws_iam_role.tf_destroy[0].arn : null
}

output "permissions_boundary_arn" {
  description = "Effective IAM Permissions Boundary ARN attached to generated roles (null if unused)"
  value       = local.effective_boundary_arn
}
