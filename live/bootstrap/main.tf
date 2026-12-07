# One-time, admin-run stack that creates what every other stack's backend
# needs: an encrypted, versioned S3 bucket for Terraform state.
#
# It starts with LOCAL state (chicken-and-egg). After the first apply you can
# migrate this stack's own state into the bucket — see
# docs/runbooks/bootstrap-new-account.md.

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project     = var.project
      environment = "shared"
      managed_by  = "terraform"
      stack       = "bootstrap"
      cost_center = "platform"
    }
  }
}

data "aws_caller_identity" "current" {}

module "state_key" {
  source = "../../modules/kms-key"

  alias                   = "${var.project}-tfstate"
  description             = "Encrypts Terraform state for ${var.project}"
  deletion_window_in_days = 30
}

module "state_bucket" {
  source = "../../modules/s3-secure-bucket"

  name        = "${var.project}-tfstate-${data.aws_caller_identity.current.account_id}"
  kms_key_arn = module.state_key.arn
  versioning  = true # recover from a corrupted or bad state write
  tags        = { purpose = "terraform-state" }

  # Never set force_destroy here: this bucket holds every environment's state.
  lifecycle_rules = [
    {
      id                         = "expire-old-state-versions"
      prefix                     = ""
      noncurrent_expiration_days = 365
    },
  ]
}
