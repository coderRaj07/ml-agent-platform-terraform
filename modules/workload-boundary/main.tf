# A permissions boundary is the MAXIMUM a role can ever do, whatever policies
# are attached to it. Every workload role this platform creates (training jobs,
# endpoints, agents) must carry this boundary, and the CI apply role may only
# create roles that carry it (see modules/github-oidc-ci). So even a badly
# written, or AI-written, inline policy cannot escalate privileges.

data "aws_iam_policy_document" "boundary" {
  # Ceiling for what workloads legitimately need.
  statement {
    sid    = "AllowWorkloadServices"
    effect = "Allow"
    actions = [
      "s3:*",
      "kms:Decrypt",
      "kms:Encrypt",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
      "bedrock:InvokeModel",
      "bedrock:InvokeModelWithResponseStream",
      "bedrock:Retrieve",
      "sagemaker:*",
      "ecr:GetAuthorizationToken",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "cloudwatch:PutMetricData",
    ]
    resources = ["*"]
  }

  # No identity or account administration from a workload, ever.
  statement {
    sid    = "DenyIdentityAndAccountAdmin"
    effect = "Deny"
    actions = [
      "iam:*",
      "organizations:*",
      "account:*",
      "sts:AssumeRole",
    ]
    resources = ["*"]
  }

  # Workloads can never read or write Terraform state.
  statement {
    sid       = "DenyTerraformState"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = flatten([for b in var.protected_bucket_arns : [b, "${b}/*"]])
  }

  # Data residency: stay in approved regions.
  statement {
    sid         = "DenyOutsideApprovedRegions"
    effect      = "Deny"
    not_actions = ["cloudfront:*", "route53:*", "support:*"]
    resources   = ["*"]
    condition {
      test     = "StringNotEquals"
      variable = "aws:RequestedRegion"
      values   = var.allowed_regions
    }
  }
}

resource "aws_iam_policy" "this" {
  name        = var.name
  description = "Permissions boundary for every ML-platform workload role."
  policy      = data.aws_iam_policy_document.boundary.json
  tags        = var.tags
}
