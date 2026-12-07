# Composition module: one environment of the platform.
# Every environment root (live/dev, live/staging, live/prod) calls only this
# module, so environments cannot drift apart structurally — they differ only
# in their inputs (terraform.tfvars).

locals {
  name_prefix = "${var.project}-${var.environment}"
}

module "kms" {
  source = "../kms-key"

  alias                   = local.name_prefix
  description             = "Platform data key for ${local.name_prefix}: buckets, secrets, logs, agents"
  deletion_window_in_days = var.kms_deletion_window_days
  allow_cloudwatch_logs   = true
  tags                    = var.tags
}

# ── S3 server access logs (optional) ────────────────────────────────────────
# S3 log delivery only supports SSE-S3 on the target bucket, so this one
# bucket is the documented exception to the "SSE-KMS everywhere" rule
# (see policy/terraform.rego and docs/adr/0006).

locals {
  access_log_bucket = "${local.name_prefix}-access-logs-${var.account_id}"
}

resource "aws_s3_bucket" "access_logs" {
  count = var.enable_access_logs ? 1 : 0

  bucket        = local.access_log_bucket
  force_destroy = var.force_destroy
  tags          = merge(var.tags, { purpose = "s3-access-logs" })
}

resource "aws_s3_bucket_ownership_controls" "access_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.access_logs[0].id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  count                   = var.enable_access_logs ? 1 : 0
  bucket                  = aws_s3_bucket.access_logs[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.access_logs[0].id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "access_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.access_logs[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "access_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.access_logs[0].id

  rule {
    id     = "expire-access-logs"
    status = "Enabled"
    filter {
      prefix = ""
    }
    expiration {
      days = var.access_log_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.access_logs]
}

data "aws_iam_policy_document" "access_logs" {
  count = var.enable_access_logs ? 1 : 0

  statement {
    sid       = "S3ServerAccessLogsDelivery"
    actions   = ["s3:PutObject"]
    resources = ["arn:aws:s3:::${local.access_log_bucket}/*"]
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [var.account_id]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::${local.access_log_bucket}", "arn:aws:s3:::${local.access_log_bucket}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "access_logs" {
  count  = var.enable_access_logs ? 1 : 0
  bucket = aws_s3_bucket.access_logs[0].id
  policy = data.aws_iam_policy_document.access_logs[0].json

  depends_on = [aws_s3_bucket_public_access_block.access_logs]
}

# ── Workloads ───────────────────────────────────────────────────────────────

module "ml" {
  source = "../ml-platform"

  name_prefix                       = local.name_prefix
  account_id                        = var.account_id
  kms_key_arn                       = module.kms.arn
  permissions_boundary_arn          = var.permissions_boundary_arn
  teams                             = var.teams
  dataset_archive_days              = var.dataset_archive_days
  noncurrent_version_retention_days = var.noncurrent_version_retention_days
  force_destroy                     = var.force_destroy
  access_log_bucket                 = var.enable_access_logs ? aws_s3_bucket.access_logs[0].bucket : null
  enable_gpu_training               = var.enable_gpu_training
  eks_cluster_name                  = var.eks_cluster_name
  subnet_ids                        = var.subnet_ids
  enable_serving                    = var.enable_serving
  tags                              = var.tags
}

module "agents" {
  source = "../agent-platform"

  name_prefix                 = local.name_prefix
  account_id                  = var.account_id
  kms_key_arn                 = module.kms.arn
  permissions_boundary_arn    = var.permissions_boundary_arn
  agents                      = var.agents
  log_retention_days          = var.log_retention_days
  secret_recovery_window_days = var.secret_recovery_window_days
  force_destroy               = var.force_destroy
  access_log_bucket           = var.enable_access_logs ? aws_s3_bucket.access_logs[0].bucket : null
  enable_bedrock              = var.enable_bedrock
  tags                        = var.tags
}
