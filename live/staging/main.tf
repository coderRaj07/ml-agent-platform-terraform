data "aws_caller_identity" "current" {}

# Created by live/global; looked up by name so stacks stay decoupled.
data "aws_iam_policy" "workload_boundary" {
  name = "${var.project}-workload-boundary"
}

module "platform" {
  source = "../../modules/platform"

  project                  = var.project
  environment              = var.environment
  account_id               = data.aws_caller_identity.current.account_id
  permissions_boundary_arn = data.aws_iam_policy.workload_boundary.arn

  teams  = var.teams
  agents = var.agents

  kms_deletion_window_days          = var.kms_deletion_window_days
  force_destroy                     = var.force_destroy
  enable_access_logs                = var.enable_access_logs
  dataset_archive_days              = var.dataset_archive_days
  noncurrent_version_retention_days = var.noncurrent_version_retention_days
  log_retention_days                = var.log_retention_days
  secret_recovery_window_days       = var.secret_recovery_window_days

  enable_gpu_training = var.enable_gpu_training
  eks_cluster_name    = var.eks_cluster_name
  subnet_ids          = var.subnet_ids
  enable_serving      = var.enable_serving
  enable_bedrock      = var.enable_bedrock
}
