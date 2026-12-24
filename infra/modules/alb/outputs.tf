output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.main.dns_name
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.main.arn
}

output "alb_arn_suffix" {
  description = "ARN suffix of the Application Load Balancer (for CloudWatch Alarm dimensions)"
  value       = aws_lb.main.arn_suffix
}

output "tg_arn" {
  description = "ARN of the ALB target group"
  value       = aws_lb_target_group.frontend.arn
}

output "tg_arn_suffix" {
  description = "ARN suffix of the ALB target group (for CloudWatch Alarm dimensions)"
  value       = aws_lb_target_group.frontend.arn_suffix
}

output "alb_sg_id" {
  description = "Security group ID attached to the ALB"
  value       = aws_security_group.alb.id
}

# Backwards-compatibility aliases
output "target_group_arn" {
  description = "Deprecated alias for tg_arn"
  value       = aws_lb_target_group.frontend.arn
}

output "alb_security_group_id" {
  description = "Deprecated alias for alb_sg_id"
  value       = aws_security_group.alb.id
}

output "waf_web_acl_arn" {
  description = "ARN of the attached WAFv2 WebACL (null when enable_waf = false)"
  value       = var.enable_waf ? aws_wafv2_web_acl.main[0].arn : null
}