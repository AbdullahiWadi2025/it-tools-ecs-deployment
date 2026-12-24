output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "subnet_ids" {
  description = "Deprecated: use public_subnet_ids instead. Public subnet IDs attached to the ALB."
  value       = module.vpc.public_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs attached to the ALB"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs running ECS tasks"
  value       = module.vpc.private_subnet_ids
}

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = module.ecr.repository_url
}

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = module.ecs.cluster_name
}

output "ecs_service_name" {
  description = "Name of the ECS frontend service"
  value       = module.ecs.service_name
}

output "ecs_task_definition_arn" {
  description = "ARN of the ECS frontend task definition"
  value       = module.ecs.task_definition_arn
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = module.alb.alb_dns_name
}

output "alb_arn" {
  description = "Application Load Balancer ARN"
  value       = module.alb.alb_arn
}

output "target_group_arn" {
  description = "ARN of the ALB target group"
  value       = module.alb.tg_arn
}

output "acm_certificate_arn" {
  description = "Validated ACM certificate ARN"
  value       = module.acm.certificate_arn
}

output "acm_domain_validation_options" {
  description = "ACM DNS validation records"
  value       = module.acm.domain_validation_options
}

output "sns_alert_topic_arn" {
  description = "SNS topic ARN receiving CloudWatch Alarm and Budget alerts"
  value       = module.observability.sns_topic_arn
}

output "kms_key_arn" {
  description = "Shared customer-managed KMS key ARN (null when enable_kms_encryption = false)"
  value       = local.kms_key_arn
}