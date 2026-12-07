output "kms_key_arn" {
  description = "Platform KMS key ARN."
  value       = module.kms.arn
}

output "access_log_bucket" {
  description = "S3 access-logs bucket (null when disabled)."
  value       = one(aws_s3_bucket.access_logs[*].bucket)
}

output "datasets_bucket" {
  description = "Datasets bucket."
  value       = module.ml.datasets_bucket
}

output "models_bucket" {
  description = "Model-artifacts bucket."
  value       = module.ml.models_bucket
}

output "training_role_arns" {
  description = "Training role per team."
  value       = module.ml.training_role_arns
}

output "agent_docs_bucket" {
  description = "Agent documents bucket."
  value       = module.agents.docs_bucket
}

output "agent_secret_names" {
  description = "Secret name per agent."
  value       = module.agents.secret_names
}

output "agent_role_arns" {
  description = "IAM role per agent."
  value       = module.agents.agent_role_arns
}
