output "state_bucket" {
  description = "Put this in live/backend.hcl as `bucket`."
  value       = module.state_bucket.name
}

output "state_kms_key_arn" {
  description = "KMS key encrypting the state bucket."
  value       = module.state_key.arn
}
