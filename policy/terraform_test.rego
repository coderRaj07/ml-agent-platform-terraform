# Unit tests for the policy pack:  conftest verify --policy policy
package main

# ── Fixture helpers ─────────────────────────────────────────────────────────

good_tags := {"project": "mlp", "environment": "dev", "managed_by": "terraform", "cost_center": "platform"}

plan(rcs) := {"resource_changes": rcs}

rc(type, address, after) := {
	"type": type,
	"address": address,
	"mode": "managed",
	"change": {"actions": ["create"], "before": null, "after": after, "after_unknown": {}},
}

rc_unknown(type, address, after, unknown) := {
	"type": type,
	"address": address,
	"mode": "managed",
	"change": {"actions": ["create"], "before": null, "after": after, "after_unknown": unknown},
}

rc_delete(type, address, before) := {
	"type": type,
	"address": address,
	"mode": "managed",
	"change": {"actions": ["delete"], "before": before, "after": null, "after_unknown": {}},
}

# ── 1. Storage ──────────────────────────────────────────────────────────────

pab(v) := {"block_public_acls": v, "block_public_policy": true, "ignore_public_acls": true, "restrict_public_buckets": true}

test_public_access_block_ok if {
	count(deny) == 0 with input as plan([rc("aws_s3_bucket_public_access_block", "b", pab(true))])
}

test_public_access_block_denied if {
	count(deny) == 1 with input as plan([rc("aws_s3_bucket_public_access_block", "b", pab(false))])
}

sse(alg) := {"rule": [{"apply_server_side_encryption_by_default": [{"sse_algorithm": alg}]}]}

test_sse_kms_ok if {
	count(deny) == 0 with input as plan([rc("aws_s3_bucket_server_side_encryption_configuration", "module.x.this", sse("aws:kms"))])
}

test_sse_s3_denied if {
	count(deny) == 1 with input as plan([rc("aws_s3_bucket_server_side_encryption_configuration", "module.x.this", sse("AES256"))])
}

test_sse_s3_allowed_for_access_logs if {
	count(deny) == 0 with input as plan([rc("aws_s3_bucket_server_side_encryption_configuration", "module.platform.aws_s3_bucket_server_side_encryption_configuration.access_logs[0]", sse("AES256"))])
}

# ── 2. Encryption & retention ───────────────────────────────────────────────

test_kms_rotation_required if {
	count(deny) == 1 with input as plan([rc("aws_kms_key", "k", {"enable_key_rotation": false})])
}

test_secret_with_unknown_key_is_ok if {
	count(deny) == 0 with input as plan([rc_unknown("aws_secretsmanager_secret", "s", {"kms_key_id": null}, {"kms_key_id": true})])
}

test_secret_without_key_denied if {
	count(deny) == 1 with input as plan([rc("aws_secretsmanager_secret", "s", {"kms_key_id": null})])
}

test_log_group_without_retention_denied if {
	count(deny) == 1 with input as plan([rc("aws_cloudwatch_log_group", "l", {"retention_in_days": 0, "kms_key_id": "arn:aws:kms:us-east-1:1:key/x"})])
}

test_log_group_ok if {
	count(deny) == 0 with input as plan([rc("aws_cloudwatch_log_group", "l", {"retention_in_days": 30, "kms_key_id": "arn:aws:kms:us-east-1:1:key/x"})])
}

# ── 3. Identity ─────────────────────────────────────────────────────────────

test_role_without_boundary_denied if {
	count(deny) == 1 with input as plan([rc("aws_iam_role", "r", {"path": "/", "permissions_boundary": null})])
}

test_role_with_boundary_ok if {
	count(deny) == 0 with input as plan([rc("aws_iam_role", "r", {"path": "/", "permissions_boundary": "arn:aws:iam::1:policy/b"})])
}

test_ci_role_exempt_from_boundary if {
	count(deny) == 0 with input as plan([rc("aws_iam_role", "r", {"path": "/ci/", "permissions_boundary": null})])
}

test_admin_attachment_denied if {
	count(deny) == 1 with input as plan([rc("aws_iam_role_policy_attachment", "a", {"policy_arn": "arn:aws:iam::aws:policy/AdministratorAccess"})])
}

wildcard_policy := json.marshal({"Statement": [{"Effect": "Allow", "Action": "s3:*", "Resource": "*"}]})

scoped_policy := json.marshal({"Statement": [{"Effect": "Allow", "Action": ["s3:GetObject"], "Resource": "arn:aws:s3:::b/team/*"}]})

test_wildcard_inline_policy_denied if {
	count(deny) == 1 with input as plan([rc("aws_iam_role_policy", "p", {"policy": wildcard_policy})])
}

test_scoped_inline_policy_ok if {
	count(deny) == 0 with input as plan([rc("aws_iam_role_policy", "p", {"policy": scoped_policy})])
}

test_iam_change_warns if {
	count(warn) == 1 with input as plan([rc("aws_iam_role_policy", "p", {"policy": scoped_policy})])
}

# ── 4. Cost ─────────────────────────────────────────────────────────────────

test_missing_cost_center_denied if {
	tags := object.remove(good_tags, ["cost_center"])
	count(deny) == 1 with input as plan([rc("aws_s3_bucket", "b", {"tags_all": tags})])
}

test_required_tags_ok if {
	count(deny) == 0 with input as plan([rc("aws_s3_bucket", "b", {"tags_all": good_tags})])
}

test_gpu_cap_denied if {
	count(deny) == 1 with input as plan([rc("aws_eks_node_group", "g", {"scaling_config": [{"max_size": 20}], "instance_types": ["g5.2xlarge"]})])
}

test_big_gpu_family_denied if {
	count(deny) == 1 with input as plan([rc("aws_eks_node_group", "g", {"scaling_config": [{"max_size": 2}], "instance_types": ["p5.48xlarge"]})])
}

# ── 5. Blast radius ─────────────────────────────────────────────────────────

test_destroying_prod_bucket_denied if {
	count(deny) == 1 with input as plan([rc_delete("aws_s3_bucket", "b", {"tags_all": {"environment": "prod"}})])
}

test_destroying_dev_bucket_only_warns if {
	count(deny) == 0 with input as plan([rc_delete("aws_s3_bucket", "b", {"tags_all": {"environment": "dev"}})])
	count(warn) == 1 with input as plan([rc_delete("aws_s3_bucket", "b", {"tags_all": {"environment": "dev"}})])
}
