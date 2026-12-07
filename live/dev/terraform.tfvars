# ── dev: cheap, disposable ──────────────────────────────────────────────────
environment                 = "dev"
force_destroy               = true # tear down freely
enable_access_logs          = false
kms_deletion_window_days    = 7
dataset_archive_days        = 30
log_retention_days          = 14
secret_recovery_window_days = 0

# Onboarding a team or an agent = adding an entry here and opening a PR.
teams = {
  recommendations = {
    cost_center = "cc-1001-recsys"
    gpu         = { instance_type = "g5.2xlarge", max_nodes = 2 }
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
