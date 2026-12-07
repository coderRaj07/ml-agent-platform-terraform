# Shared backend settings for every stack except bootstrap.
#   terraform init -backend-config=../backend.hcl
# Each stack's backend.tf sets only its own `key`.
#
# Forking this repo? Replace the account ID with yours (the bucket is created
# by live/bootstrap as <project>-tfstate-<account_id>).
bucket       = "mlp-tfstate-000000000000"
region       = "us-east-1"
encrypt      = true
use_lockfile = true # native S3 locking (Terraform >= 1.10) — no DynamoDB table
