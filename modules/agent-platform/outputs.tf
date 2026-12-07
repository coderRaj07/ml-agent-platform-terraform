output "docs_bucket" {
  description = "Shared agent documents bucket name."
  value       = module.docs.name
}

output "secret_names" {
  description = "Secrets Manager secret name per agent."
  value       = { for agent, s in aws_secretsmanager_secret.api_keys : agent => s.name }
}

output "log_groups" {
  description = "Log group name per agent."
  value       = { for agent, lg in aws_cloudwatch_log_group.agent : agent => lg.name }
}

output "agent_role_arns" {
  description = "IAM role ARN per agent."
  value       = { for agent, r in aws_iam_role.agent : agent => r.arn }
}
