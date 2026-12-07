# Policy pack evaluated against every `terraform show -json` plan, in CI and
# locally (`make policy ENV=dev`). A `deny` fails the pipeline, whoever — or
# whatever — wrote the change. Unit tests: policy/terraform_test.rego.
#
# Values Terraform cannot know until apply (e.g. a KMS key ARN for a key
# created in the same plan) appear in `after_unknown`, not `after`. Rules
# treat "unknown" as "will be set" instead of failing on it.
package main

# ── Helpers ─────────────────────────────────────────────────────────────────

# Resources that will exist after this plan.
resources contains rc if {
	some rc in input.resource_changes
	rc.mode == "managed"
	rc.change.after != null
}

# Resources this plan creates or updates.
changes contains rc if {
	some rc in resources
	some action in rc.change.actions
	action in {"create", "update"}
}

deleting(rc) if "delete" in rc.change.actions

set_or_unknown(rc, attr) if rc.change.after[attr] != null

set_or_unknown(rc, attr) if rc.change.after_unknown[attr] == true

required_tags := {"project", "environment", "managed_by", "cost_center"}

big_gpu_families := {"p4d", "p4de", "p5", "p5e", "p5en"}

as_array(x) := x if is_array(x)

as_array(x) := [x] if not is_array(x)

# ── 1. Storage ──────────────────────────────────────────────────────────────

deny contains msg if {
	some rc in resources
	rc.type == "aws_s3_bucket_public_access_block"
	some flag in ["block_public_acls", "block_public_policy", "ignore_public_acls", "restrict_public_buckets"]
	rc.change.after[flag] != true
	msg := sprintf("%s: %s must be true — no public buckets", [rc.address, flag])
}

# SSE-KMS everywhere, except the S3 access-logs bucket (log delivery only
# supports SSE-S3 — ADR 0006).
deny contains msg if {
	some rc in resources
	rc.type == "aws_s3_bucket_server_side_encryption_configuration"
	not contains(rc.address, "access_logs")
	some rule in rc.change.after.rule
	some enc in rule.apply_server_side_encryption_by_default
	enc.sse_algorithm != "aws:kms"
	msg := sprintf("%s: buckets must use SSE-KMS with the platform key (got %s)", [rc.address, enc.sse_algorithm])
}

# ── 2. Encryption & retention ───────────────────────────────────────────────

deny contains msg if {
	some rc in resources
	rc.type == "aws_kms_key"
	rc.change.after.enable_key_rotation != true
	msg := sprintf("%s: KMS keys must have automatic rotation enabled", [rc.address])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_secretsmanager_secret"
	not set_or_unknown(rc, "kms_key_id")
	msg := sprintf("%s: secrets must be encrypted with the platform KMS key", [rc.address])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_cloudwatch_log_group"
	not rc.change.after.retention_in_days > 0
	msg := sprintf("%s: log groups must set retention_in_days (never-expire logs are unbounded cost)", [rc.address])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_cloudwatch_log_group"
	not set_or_unknown(rc, "kms_key_id")
	msg := sprintf("%s: log groups must be encrypted with the platform KMS key", [rc.address])
}

# ── 3. Identity ─────────────────────────────────────────────────────────────

# Every workload role carries the boundary. CI roles live under /ci/ and are
# governed by live/global instead.
deny contains msg if {
	some rc in resources
	rc.type == "aws_iam_role"
	rc.change.after.path != "/ci/"
	not set_or_unknown(rc, "permissions_boundary")
	msg := sprintf("%s: workload roles must have the permissions boundary attached", [rc.address])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_iam_role_policy_attachment"
	endswith(rc.change.after.policy_arn, "/AdministratorAccess")
	msg := sprintf("%s: AdministratorAccess may not be attached by Terraform", [rc.address])
}

# Wildcard actions in inline role policies (checked when the document is
# known at plan time).
deny contains msg if {
	some rc in resources
	rc.type == "aws_iam_role_policy"
	is_string(rc.change.after.policy)
	doc := json.unmarshal(rc.change.after.policy)
	some stmt in as_array(doc.Statement)
	stmt.Effect == "Allow"
	some action in as_array(stmt.Action)
	action in {"*", "*:*", "iam:*", "s3:*", "kms:*"}
	msg := sprintf("%s: inline policy grants wildcard action %q", [rc.address, action])
}

# ── 4. Cost ─────────────────────────────────────────────────────────────────

deny contains msg if {
	some rc in resources
	is_object(rc.change.after.tags_all)
	some tag in required_tags
	not rc.change.after.tags_all[tag]
	msg := sprintf("%s: missing required tag %q", [rc.address, tag])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_eks_node_group"
	some cfg in rc.change.after.scaling_config
	cfg.max_size > 8
	msg := sprintf("%s: max_size %d exceeds the 8-node GPU cap", [rc.address, cfg.max_size])
}

deny contains msg if {
	some rc in resources
	rc.type == "aws_eks_node_group"
	some itype in rc.change.after.instance_types
	split(itype, ".")[0] in big_gpu_families
	msg := sprintf("%s: %s needs an approved exception", [rc.address, itype])
}

# ── 5. Blast radius ─────────────────────────────────────────────────────────

stateful_types := {"aws_s3_bucket", "aws_kms_key", "aws_secretsmanager_secret"}

# A plan may never destroy (or replace) a production data store. That needs
# the break-glass runbook, not a merged PR.
deny contains msg if {
	some rc in input.resource_changes
	rc.type in stateful_types
	deleting(rc)
	rc.change.before.tags_all.environment == "prod"
	msg := sprintf("%s: plan destroys a production data store — use docs/runbooks/break-glass.md", [rc.address])
}

# ── Warnings: shown in the PR, do not fail the build ────────────────────────

iam_types := {"aws_iam_role", "aws_iam_role_policy", "aws_iam_role_policy_attachment", "aws_iam_policy", "aws_iam_openid_connect_provider"}

warn contains msg if {
	some rc in changes
	rc.type in iam_types
	msg := sprintf("%s: IAM change — reviewer, read this one carefully", [rc.address])
}

warn contains msg if {
	some rc in input.resource_changes
	rc.type in stateful_types
	deleting(rc)
	not rc.change.before.tags_all.environment == "prod"
	msg := sprintf("%s: plan destroys a data store (non-prod)", [rc.address])
}
