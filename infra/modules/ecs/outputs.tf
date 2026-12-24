output "cluster_id" {
  value = aws_ecs_cluster.main.id
}

output "cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "execution_role_arn" {
  value = aws_iam_role.ecs_task_execution.arn
}

output "task_definition_arn" {
  value = aws_ecs_task_definition.frontend.arn
}

output "ecs_security_group_id" {
  value = aws_security_group.ecs_frontend.id
}