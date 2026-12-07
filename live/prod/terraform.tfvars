# ── prod: durable, audited ──────────────────────────────────────────────────
environment                       = "prod"
force_destroy                     = false
enable_access_logs                = true
kms_deletion_window_days          = 30
dataset_archive_days              = 90
noncurrent_version_retention_days = 365
log_retention_days                = 365
secret_recovery_window_days       = 30

# Real-AWS-only layers. Flip on once the EKS cluster / SageMaker images /
# Bedrock model access exist in the account.
enable_gpu_training = false
enable_serving      = false
enable_bedrock      = false

teams = {
  recommendations = {
    cost_center = "cc-1001-recsys"
    gpu         = { instance_type = "g5.2xlarge", max_nodes = 4, spot = false }
  }
  search = {
    cost_center = "cc-1002-search"
  }
}

agents = {
  support-bot = {
    cost_center      = "cc-2001-cx"
    foundation_model = "anthropic.claude-3-5-haiku-20241022-v1:0"
    instruction      = "You answer customer support questions using only the documents in your knowledge base. If unsure, say so and escalate to a human."
  }
}
