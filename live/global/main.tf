# Account-level, admin-applied stack (break-glass, not deployed by CI):
#   - the workload permissions boundary every environment's roles must carry
#   - GitHub OIDC provider + plan/apply roles per environment
#
# Changing this stack changes what CI itself is allowed to do, so CI never
# touches it: an administrator plans and applies it after PR review
# (docs/runbooks/bootstrap-new-account.md).

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = var.project
      environment = "shared"
      managed_by  = "terraform"
      stack       = "global"
      cost_center = "platform"
      repository  = var.github_repo
    }
  }
}

data "aws_caller_identity" "current" {}

# Looked up by their deterministic names instead of copy-pasting bootstrap
# outputs into tfvars.
data "aws_s3_bucket" "state" {
  bucket = "${var.project}-tfstate-${data.aws_caller_identity.current.account_id}"
}

data "aws_kms_alias" "state" {
  name = "alias/${var.project}-tfstate"
}

module "workload_boundary" {
  source = "../../modules/workload-boundary"

  name                  = "${var.project}-workload-boundary"
  allowed_regions       = var.allowed_regions
  protected_bucket_arns = [data.aws_s3_bucket.state.arn]
}

module "github_ci" {
  source = "../../modules/github-oidc-ci"

  github_repo              = var.github_repo
  environments             = var.environments
  name_prefix              = var.project
  state_bucket_name        = data.aws_s3_bucket.state.bucket
  state_kms_key_arn        = data.aws_kms_alias.state.target_key_arn
  permissions_boundary_arn = module.workload_boundary.arn
}
