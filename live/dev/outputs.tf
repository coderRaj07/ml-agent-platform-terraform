output "kms_key_arn" {
  description = "Platform KMS key."
  value       = module.platform.kms_key_arn
}

output "datasets_bucket" {
  description = "Datasets bucket."
  value       = module.platform.datasets_bucket
}

output "models_bucket" {
  description = "Model-artifacts bucket."
  value       = module.platform.models_bucket
}

output "training_role_arns" {
  description = "Training role per team."
  value       = module.platform.training_role_arns
}

output "agent_docs_bucket" {
  description = "Agent documents bucket."
  value       = module.platform.agent_docs_bucket
}

output "agent_secret_names" {
  description = "Secret per agent (set values out-of-band)."
  value       = module.platform.agent_secret_names
}

output "agent_role_arns" {
  description = "IAM role per agent."
  value       = module.platform.agent_role_arns
}
