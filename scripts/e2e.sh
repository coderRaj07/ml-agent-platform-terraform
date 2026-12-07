#!/usr/bin/env bash
# End-to-end test of the whole platform against the Floci AWS emulator.
#
#   1. deploy   bootstrap → global → dev → prod   (the real stacks, unchanged)
#   2. smoke    assert security properties through the AWS APIs
#   3. idempotency: a second plan of every stack must be empty
#   4. policy   the policy pack passes on every real plan
#   5. guardrail: a plan that destroys prod must be REJECTED by policy
#   6. teardown: `terraform destroy` dev, then discard the emulator
#
# Usage: make up && make e2e        KEEP=1 skips step 6.
set -euo pipefail

cd "$(dirname "$0")/.."
# shellcheck source=scripts/floci-env.sh
source scripts/floci-env.sh

export TF_IN_AUTOMATION=1 TF_INPUT=0 NO_COLOR=1
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$HOME/.terraform.d/plugin-cache}"
mkdir -p "$TF_PLUGIN_CACHE_DIR"

CONFTEST=(docker run --rm -v "$PWD:/src" -w /src openpolicyagent/conftest:v0.71.1)
ACCOUNT=000000000000
FAILED=0
START=$(date +%s)

step() { printf '\n\033[1m▶ %s\033[0m\n' "$*"; }
pass() { printf '  \033[32m✓\033[0m %s\n' "$*"; }
fail() { printf '  \033[31m✗\033[0m %s\n' "$*"; FAILED=1; }
expect() { # expect <description> <expected> <actual>
  if [[ "$3" == "$2" ]]; then pass "$1"; else fail "$1 (expected '$2', got '$3')"; fi
}
tf() { terraform -chdir="live/$1" "${@:2}" -no-color; }

step "Waiting for Floci at $AWS_ENDPOINT_URL"
for _ in $(seq 1 60); do curl -s -o /dev/null "$AWS_ENDPOINT_URL" && break; sleep 1; done
curl -s -o /dev/null "$AWS_ENDPOINT_URL" || { echo "Floci is not reachable — run: make up"; exit 1; }
pass "emulator reachable"

# ── 1. Deploy ───────────────────────────────────────────────────────────────
step "Deploy: bootstrap"
terraform -chdir=live/bootstrap init -input=false >/dev/null
terraform -chdir=live/bootstrap apply -auto-approve -no-color | grep -E '^Apply complete'

for stack in global dev prod; do
  step "Deploy: $stack"
  tf "$stack" init -input=false -reconfigure -backend-config=../backend.hcl >/dev/null
  tf "$stack" apply -auto-approve | grep -E '^Apply complete'
done

# ── 2. Smoke assertions ─────────────────────────────────────────────────────
step "Smoke: security properties via AWS APIs"
B="mlp-dev-datasets-$ACCOUNT"
expect "datasets bucket encrypted with SSE-KMS" "aws:kms" \
  "$(aws s3api get-bucket-encryption --bucket "$B" --query 'ServerSideEncryptionConfiguration.Rules[0].ApplyServerSideEncryptionByDefault.SSEAlgorithm' --output text)"
expect "S3 bucket keys enabled" "True" \
  "$(aws s3api get-bucket-encryption --bucket "$B" --query 'ServerSideEncryptionConfiguration.Rules[0].BucketKeyEnabled' --output text)"
expect "public access fully blocked" "True True True True" \
  "$(aws s3api get-public-access-block --bucket "$B" --query 'PublicAccessBlockConfiguration.[BlockPublicAcls,BlockPublicPolicy,IgnorePublicAcls,RestrictPublicBuckets]' --output text | tr '\t' ' ')"
expect "versioning enabled" "Enabled" \
  "$(aws s3api get-bucket-versioning --bucket "$B" --query Status --output text)"
expect "bucket policy denies non-TLS access" "true" \
  "$(aws s3api get-bucket-policy --bucket "$B" --query Policy --output text | grep -q '"aws:SecureTransport":"false"' && echo true || echo false)"
expect "training role carries the permissions boundary" "arn:aws:iam::$ACCOUNT:policy/mlp-workload-boundary" \
  "$(aws iam get-role --role-name mlp-dev-search-training --query 'Role.PermissionsBoundary.PermissionsBoundaryArn' --output text)"
expect "agent secret encrypted with the platform key" "true" \
  "$(aws secretsmanager describe-secret --secret-id mlp-dev/agents/support-bot/api-keys --query KmsKeyId --output text | grep -q '^arn:aws:kms:' && echo true || echo false)"
expect "agent log group has retention" "14" \
  "$(aws logs describe-log-groups --log-group-name-prefix /mlp-dev/agents/support-bot --query 'logGroups[0].retentionInDays' --output text)"
expect "team cost center tag on training role" "cc-1002-search" \
  "$(aws iam list-role-tags --role-name mlp-dev-search-training --query "Tags[?Key=='cost_center'].Value" --output text)"
expect "prod buckets ship access logs" "mlp-prod-access-logs-$ACCOUNT" \
  "$(aws s3api get-bucket-logging --bucket "mlp-prod-models-$ACCOUNT" --query 'LoggingEnabled.TargetBucket' --output text)"
expect "prod apply role trusts only the prod GitHub Environment" "true" \
  "$(aws iam get-role --role-name mlp-prod-tf-apply --query 'Role.AssumeRolePolicyDocument' --output json | grep -q 'environment:prod' && echo true || echo false)"

# ADR 0009: secret values are set out-of-band and must never reach state.
CANARY="e2e-canary-$RANDOM$RANDOM"
aws secretsmanager put-secret-value --secret-id mlp-dev/agents/support-bot/api-keys --secret-string "$CANARY" >/dev/null
tf dev apply -auto-approve -refresh-only >/dev/null
expect "secret value never written to Terraform state" "0" \
  "$(aws s3 cp "s3://mlp-tfstate-$ACCOUNT/dev/terraform.tfstate" - | grep -c "$CANARY" || true)"

# ── 3 + 4. Idempotency and policy on real plans ─────────────────────────────
for stack in global dev prod; do
  step "Idempotency + policy: $stack"
  set +e
  tf "$stack" plan -detailed-exitcode -out=tfplan >/dev/null
  code=$?
  set -e
  expect "second plan has no changes" "0" "$code"
  tf "$stack" show -json tfplan >"live/$stack/plan.json"
  if "${CONFTEST[@]}" test "live/$stack/plan.json" --policy policy --no-color >/dev/null; then
    pass "policy pack passes"
  else
    fail "policy pack failed"
  fi
done

# ── 5. Guardrail: destroying prod must be rejected ──────────────────────────
step "Guardrail: a plan that destroys prod is rejected"
tf prod plan -destroy -out=tfplan >/dev/null
tf prod show -json tfplan >live/prod/plan.json
if "${CONFTEST[@]}" test live/prod/plan.json --policy policy --no-color >/dev/null; then
  fail "policy allowed a plan that destroys prod data stores"
else
  pass "policy rejected it: $("${CONFTEST[@]}" test live/prod/plan.json --policy policy --no-color | grep -c '^FAIL') prod data stores protected"
fi
rm -f live/*/tfplan live/*/plan.json

# ── 6. Teardown ─────────────────────────────────────────────────────────────
if [[ "${KEEP:-0}" != "1" ]]; then
  step "Teardown: terraform destroy dev"
  tf dev destroy -auto-approve | grep -E '^Destroy complete'
  pass "dev destroyed cleanly (emulator state is discarded with: make down)"
fi

printf '\n%s in %ss\n' "$([[ $FAILED == 0 ]] && echo 'E2E PASSED' || echo 'E2E FAILED')" "$(($(date +%s) - START))"
exit "$FAILED"
