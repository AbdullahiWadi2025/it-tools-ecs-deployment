output "vpc_id" {
  value = module.vpc.vpc_id
}

output "subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "ecr_repository_url" {
  value = module.ecr.repository_url
}

output "ecs_cluster_name" {
  value = module.ecs.cluster_name
}

output "ecs_task_definition_arn" {
  value = module.ecs.task_definition_arn
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = module.alb.alb_dns_name
}

output "target_group_arn" {
  description = "ARN of the ALB target group"
  value       = module.alb.target_group_arn
}

output "acm_certificate_arn" {
  description = "ACM certificate ARN"

  value = module.acm.certificate_arn
}

output "acm_domain_validation_options" {
  description = "ACM DNS validation records"

  value = module.acm.domain_validation_options
}

output "alb_arn" {
  description = "Application Load Balancer ARN"

  value = module.alb.alb_arn
}