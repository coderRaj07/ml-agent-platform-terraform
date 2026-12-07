# shellcheck shell=bash
# Point Terraform, the AWS provider, the S3 backend and the AWS CLI at Floci.
# Usage:  source scripts/floci-env.sh
#
# Nothing in the Terraform code is emulator-specific: the same code runs
# against real AWS when these variables are not set.
export AWS_ENDPOINT_URL="${AWS_ENDPOINT_URL:-http://localhost:4566}"
export AWS_ACCESS_KEY_ID=test
export AWS_SECRET_ACCESS_KEY=test
export AWS_REGION=us-east-1
export AWS_DEFAULT_REGION=us-east-1
