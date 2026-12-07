output "oidc_provider_arn" {
  description = "GitHub OIDC provider ARN."
  value       = aws_iam_openid_connect_provider.github.arn
}

output "plan_role_arns" {
  description = "Plan role ARN per environment → GitHub variable TF_PLAN_ROLE_ARN."
  value       = { for env, r in aws_iam_role.plan : env => r.arn }
}

output "apply_role_arns" {
  description = "Apply role ARN per environment → GitHub environment variable TF_APPLY_ROLE_ARN."
  value       = { for env, r in aws_iam_role.apply : env => r.arn }
}
