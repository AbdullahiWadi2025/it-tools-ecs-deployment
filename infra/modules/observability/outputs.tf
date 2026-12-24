output "sns_topic_arn" {
  description = "ARN of the observability SNS alert topic"
  value       = aws_sns_topic.alerts.arn
}

output "budget_name" {
  description = "Name of the AWS monthly cost budget (null when enable_budget_alerts = false)"
  value       = var.enable_budget_alerts ? aws_budgets_budget.monthly[0].name : null
}
