# Infrastructure for production AI agents. Onboarding an agent = one entry in
# var.agents. Each agent gets its own:
#   - prefix in the shared, encrypted documents bucket (retrieval corpus)
#   - Secrets Manager secret for third-party API keys (value set out-of-band,
#     so it never appears in code or Terraform state)
#   - encrypted log group with retention
#   - IAM role: invoke ONE model, read ITS docs, read ITS secret, write ITS logs
#   - Bedrock agent definition (optional; needs real Bedrock access)

data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  partition = data.aws_partition.current.partition
  region    = data.aws_region.current.region

  agent_tags = { for name, a in var.agents : name => merge(var.tags, { agent = name, cost_center = a.cost_center }) }

  # Built from names so they are known at plan time (reviewable in the plan).
  secret_name    = { for name, _ in var.agents : name => "${var.name_prefix}/agents/${name}/api-keys" }
  log_group_name = { for name, _ in var.agents : name => "/${var.name_prefix}/agents/${name}" }
}

module "docs" {
  source = "../s3-secure-bucket"

  name              = "${var.name_prefix}-agent-docs-${var.account_id}"
  kms_key_arn       = var.kms_key_arn
  force_destroy     = var.force_destroy
  access_log_bucket = var.access_log_bucket
  tags              = merge(var.tags, { data_classification = "internal" })
}

resource "aws_secretsmanager_secret" "api_keys" {
  for_each = var.agents

  name                    = local.secret_name[each.key]
  description             = "Third-party API keys for agent ${each.key}. Value is managed outside Terraform."
  kms_key_id              = var.kms_key_arn
  recovery_window_in_days = var.secret_recovery_window_days
  tags                    = local.agent_tags[each.key]
}

resource "aws_cloudwatch_log_group" "agent" {
  for_each = var.agents

  name              = local.log_group_name[each.key]
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn
  tags              = local.agent_tags[each.key]
}

data "aws_iam_policy_document" "bedrock_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [var.account_id]
    }
  }
}

resource "aws_iam_role" "agent" {
  for_each = var.agents

  name                 = "${var.name_prefix}-${each.key}-agent"
  assume_role_policy   = data.aws_iam_policy_document.bedrock_trust.json
  permissions_boundary = var.permissions_boundary_arn
  max_session_duration = 3600
  tags                 = local.agent_tags[each.key]
}

data "aws_iam_policy_document" "agent" {
  for_each = var.agents

  statement {
    sid       = "InvokeOneModel"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["arn:${local.partition}:bedrock:${local.region}::foundation-model/${each.value.foundation_model}"]
  }

  statement {
    sid       = "ListOwnDocs"
    actions   = ["s3:ListBucket"]
    resources = [module.docs.arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = [each.key, "${each.key}/*"]
    }
  }

  statement {
    sid       = "ReadOwnDocs"
    actions   = ["s3:GetObject"]
    resources = ["${module.docs.arn}/${each.key}/*"]
  }

  statement {
    sid       = "ReadOwnSecret"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [aws_secretsmanager_secret.api_keys[each.key].arn]
  }

  statement {
    sid       = "WriteOwnLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:${local.partition}:logs:${local.region}:${var.account_id}:log-group:${local.log_group_name[each.key]}:*"]
  }

  statement {
    sid       = "UsePlatformKey"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "agent" {
  for_each = var.agents

  name   = "least-privilege"
  role   = aws_iam_role.agent[each.key].id
  policy = data.aws_iam_policy_document.agent[each.key].json
}

resource "aws_bedrockagent_agent" "this" {
  for_each = var.enable_bedrock ? var.agents : {}

  agent_name                  = "${var.name_prefix}-${each.key}"
  agent_resource_role_arn     = aws_iam_role.agent[each.key].arn
  foundation_model            = each.value.foundation_model
  instruction                 = each.value.instruction
  idle_session_ttl_in_seconds = each.value.idle_session_ttl_seconds
  customer_encryption_key_arn = var.kms_key_arn
  tags                        = local.agent_tags[each.key]
}
