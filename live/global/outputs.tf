output "workload_boundary_arn" {
  description = "Permissions boundary for all workload roles."
  value       = module.workload_boundary.arn
}

output "plan_role_arns" {
  description = "Set as GitHub repository variable TF_PLAN_ROLE_ARN_<ENV>."
  value       = module.github_ci.plan_role_arns
}

output "apply_role_arns" {
  description = "Set as TF_APPLY_ROLE_ARN in each GitHub Environment."
  value       = module.github_ci.apply_role_arns
}
