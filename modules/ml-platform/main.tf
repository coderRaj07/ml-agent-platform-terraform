# Self-service ML infrastructure. Onboarding a team = one entry in var.teams.
#
#   datasets bucket  s3://<prefix>-datasets-<acct>/<team>/...   (raw/ archived)
#   models bucket    s3://<prefix>-models-<acct>/<team>/...
#   per team         training role   (own prefixes only, boundary attached)
#                    GPU node group  (optional, capped, scale-to-zero)
#                    inference endpoint (optional)

locals {
  gpu_teams     = { for name, t in var.teams : name => t if var.enable_gpu_training && t.gpu != null }
  serving_teams = { for name, t in var.teams : name => t if var.enable_serving && t.serving != null }

  team_tags = { for name, t in var.teams : name => merge(var.tags, { team = name, cost_center = t.cost_center }) }
}

# ── Data layer ──────────────────────────────────────────────────────────────

module "datasets" {
  source = "../s3-secure-bucket"

  name              = "${var.name_prefix}-datasets-${var.account_id}"
  kms_key_arn       = var.kms_key_arn
  force_destroy     = var.force_destroy
  access_log_bucket = var.access_log_bucket
  tags              = merge(var.tags, { data_classification = "internal" })

  lifecycle_rules = [
    {
      # Glacier Instant Retrieval: ~68% cheaper than Standard, still
      # millisecond reads, so old datasets stay usable for retraining.
      id                         = "archive-old-datasets"
      prefix                     = ""
      transition_days            = var.dataset_archive_days
      noncurrent_expiration_days = var.noncurrent_version_retention_days
    },
  ]
}

module "models" {
  source = "../s3-secure-bucket"

  name              = "${var.name_prefix}-models-${var.account_id}"
  kms_key_arn       = var.kms_key_arn
  force_destroy     = var.force_destroy
  access_log_bucket = var.access_log_bucket
  tags              = merge(var.tags, { data_classification = "internal" })

  lifecycle_rules = [
    {
      id                         = "expire-old-model-versions"
      prefix                     = ""
      noncurrent_expiration_days = var.noncurrent_version_retention_days
    },
  ]
}

# ── Identity: one least-privilege training role per team ───────────────────

data "aws_iam_policy_document" "sagemaker_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["sagemaker.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [var.account_id]
    }
  }
}

resource "aws_iam_role" "training" {
  for_each = var.teams

  name                 = "${var.name_prefix}-${each.key}-training"
  assume_role_policy   = data.aws_iam_policy_document.sagemaker_trust.json
  permissions_boundary = var.permissions_boundary_arn
  max_session_duration = 3600
  tags                 = local.team_tags[each.key]
}

data "aws_iam_policy_document" "training" {
  for_each = var.teams

  statement {
    sid       = "ListOwnPrefixes"
    actions   = ["s3:ListBucket"]
    resources = [module.datasets.arn, module.models.arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = [each.key, "${each.key}/*"]
    }
  }

  statement {
    sid       = "ReadOwnDatasets"
    actions   = ["s3:GetObject", "s3:GetObjectVersion"]
    resources = ["${module.datasets.arn}/${each.key}/*"]
  }

  statement {
    sid       = "ReadWriteOwnModels"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${module.models.arn}/${each.key}/*"]
  }

  statement {
    sid       = "UsePlatformKey"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [var.kms_key_arn]
  }
}

resource "aws_iam_role_policy" "training" {
  for_each = var.teams

  name   = "least-privilege"
  role   = aws_iam_role.training[each.key].id
  policy = data.aws_iam_policy_document.training[each.key].json
}

# ── Training compute: GPU node groups (real AWS + existing EKS cluster) ─────

resource "aws_iam_role" "gpu_nodes" {
  count = length(local.gpu_teams) > 0 ? 1 : 0

  name                 = "${var.name_prefix}-gpu-nodes"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "gpu_nodes" {
  for_each = length(local.gpu_teams) > 0 ? toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEKS_CNI_Policy",
    "AmazonEC2ContainerRegistryReadOnly",
  ]) : toset([])

  role       = aws_iam_role.gpu_nodes[0].name
  policy_arn = "arn:aws:iam::aws:policy/${each.value}"
}

resource "aws_eks_node_group" "gpu" {
  for_each = local.gpu_teams

  cluster_name    = var.eks_cluster_name
  node_group_name = "${var.name_prefix}-${each.key}-gpu"
  node_role_arn   = aws_iam_role.gpu_nodes[0].arn
  subnet_ids      = var.subnet_ids
  instance_types  = [each.value.gpu.instance_type]
  ami_type        = "AL2023_x86_64_NVIDIA"
  capacity_type   = each.value.gpu.spot ? "SPOT" : "ON_DEMAND"

  scaling_config {
    min_size     = 0 # scale to zero when idle
    desired_size = 0
    max_size     = each.value.gpu.max_nodes # hard spend cap per team
  }

  labels = { team = each.key }

  taint {
    key    = "nvidia.com/gpu"
    value  = "true"
    effect = "NO_SCHEDULE"
  }

  lifecycle {
    # The cluster autoscaler owns desired_size at runtime.
    ignore_changes = [scaling_config[0].desired_size]
  }

  tags = local.team_tags[each.key]
}

# ── Serving: per-team inference endpoint (real AWS) ─────────────────────────

resource "aws_iam_role" "serving" {
  for_each = local.serving_teams

  name                 = "${var.name_prefix}-${each.key}-serving"
  assume_role_policy   = data.aws_iam_policy_document.sagemaker_trust.json
  permissions_boundary = var.permissions_boundary_arn
  tags                 = local.team_tags[each.key]
}

resource "aws_iam_role_policy" "serving" {
  for_each = local.serving_teams

  name = "read-own-models"
  role = aws_iam_role.serving[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadOwnModels"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = "${module.models.arn}/${each.key}/*"
      },
      {
        Sid      = "UsePlatformKey"
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = var.kms_key_arn
      },
    ]
  })
}

resource "aws_sagemaker_model" "this" {
  for_each = local.serving_teams

  name               = "${var.name_prefix}-${each.key}"
  execution_role_arn = aws_iam_role.serving[each.key].arn

  primary_container {
    image          = each.value.serving.image
    model_data_url = "s3://${module.models.name}/${each.key}/${each.value.serving.model_path}"
  }

  tags = local.team_tags[each.key]
}

resource "aws_sagemaker_endpoint_configuration" "this" {
  for_each = local.serving_teams

  name        = "${var.name_prefix}-${each.key}"
  kms_key_arn = var.kms_key_arn

  production_variants {
    variant_name           = "primary"
    model_name             = aws_sagemaker_model.this[each.key].name
    instance_type          = each.value.serving.instance_type
    initial_instance_count = each.value.serving.instance_count
  }

  tags = local.team_tags[each.key]
}

resource "aws_sagemaker_endpoint" "this" {
  for_each = local.serving_teams

  name                 = "${var.name_prefix}-${each.key}"
  endpoint_config_name = aws_sagemaker_endpoint_configuration.this[each.key].name
  tags                 = local.team_tags[each.key]
}
