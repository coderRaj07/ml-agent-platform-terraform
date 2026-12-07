# Keyless CI: GitHub Actions exchanges a short-lived OIDC token for AWS
# credentials. No access keys exist anywhere.
#
# Per environment there are two roles, and the OIDC `sub` claim — WHERE the
# workflow runs — decides which one a job can assume:
#
#   <prefix>-<env>-tf-plan   pull requests + scheduled drift checks on main
#                            ReadOnlyAccess + state read + lock file write
#   <prefix>-<env>-tf-apply  only the GitHub Environment "<env>"
#                            (staging/prod have required reviewers)
#                            PowerUserAccess + IAM limited to roles that carry
#                            the workload permissions boundary
#
# Anyone — human or AI agent — can open a PR and get a plan. Nobody can apply
# without merging and passing the environment's approval gate, and even the
# apply role cannot create an IAM role that escapes the boundary.

data "aws_partition" "current" {}
data "aws_caller_identity" "current" {}

locals {
  partition  = data.aws_partition.current.partition
  account_id = data.aws_caller_identity.current.account_id
  oidc_host  = "token.actions.githubusercontent.com"
  state_arn  = "arn:${local.partition}:s3:::${var.state_bucket_name}"
  envs       = toset(var.environments)
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://${local.oidc_host}"
  client_id_list = ["sts.amazonaws.com"]
  tags           = var.tags
}

# ── Trust policies ──────────────────────────────────────────────────────────

data "aws_iam_policy_document" "plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values = [
        "repo:${var.github_repo}:pull_request",                         # PR plans
        "repo:${var.github_repo}:ref:refs/heads/${var.default_branch}", # drift detection
      ]
    }
  }
}

data "aws_iam_policy_document" "apply_trust" {
  for_each = local.envs

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["repo:${var.github_repo}:environment:${each.key}"]
    }
  }
}

# ── State access (shared by plan and apply) ─────────────────────────────────

data "aws_iam_policy_document" "state" {
  for_each = local.envs

  statement {
    sid       = "ListOwnStatePrefix"
    actions   = ["s3:ListBucket"]
    resources = [local.state_arn]
    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${each.key}/*"]
    }
  }

  statement {
    sid       = "ReadOwnState"
    actions   = ["s3:GetObject"]
    resources = ["${local.state_arn}/${each.key}/*"]
  }

  # Even `plan` takes the lock, so it must be able to write the lock file.
  statement {
    sid       = "WriteLockFile"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${local.state_arn}/${each.key}/*.tflock"]
  }

  statement {
    sid       = "UseStateKey"
    actions   = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
    resources = [var.state_kms_key_arn]
  }
}

# ── PLAN roles ──────────────────────────────────────────────────────────────

resource "aws_iam_role" "plan" {
  for_each = local.envs

  name                 = "${var.name_prefix}-${each.key}-tf-plan"
  path                 = "/ci/"
  assume_role_policy   = data.aws_iam_policy_document.plan_trust.json
  max_session_duration = 3600
  tags                 = merge(var.tags, { environment = each.key })
}

resource "aws_iam_role_policy_attachment" "plan_readonly" {
  for_each = local.envs

  role       = aws_iam_role.plan[each.key].name
  policy_arn = "arn:${local.partition}:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy" "plan_state" {
  for_each = local.envs

  name   = "terraform-state"
  role   = aws_iam_role.plan[each.key].id
  policy = data.aws_iam_policy_document.state[each.key].json
}

# ── APPLY roles ─────────────────────────────────────────────────────────────

resource "aws_iam_role" "apply" {
  for_each = local.envs

  name                 = "${var.name_prefix}-${each.key}-tf-apply"
  path                 = "/ci/"
  assume_role_policy   = data.aws_iam_policy_document.apply_trust[each.key].json
  max_session_duration = 3600
  tags                 = merge(var.tags, { environment = each.key })
}

# Everything except IAM / Organizations / Account management.
resource "aws_iam_role_policy_attachment" "apply_poweruser" {
  for_each = local.envs

  role       = aws_iam_role.apply[each.key].name
  policy_arn = "arn:${local.partition}:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "apply" {
  for_each = local.envs

  # Can create roles only in its own environment's namespace, and only with
  # the workload boundary attached.
  statement {
    sid       = "CreateBoundedRolesOnly"
    actions   = ["iam:CreateRole", "iam:PutRolePermissionsBoundary"]
    resources = ["arn:${local.partition}:iam::${local.account_id}:role/${var.name_prefix}-${each.key}-*"]
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [var.permissions_boundary_arn]
    }
  }

  statement {
    sid = "ManageOwnEnvironmentRoles"
    actions = [
      "iam:GetRole",
      "iam:DeleteRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:UpdateRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:PutRolePolicy",
      "iam:GetRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:ListRolePolicies",
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListInstanceProfilesForRole",
      "iam:PassRole",
    ]
    resources = ["arn:${local.partition}:iam::${local.account_id}:role/${var.name_prefix}-${each.key}-*"]
  }

  statement {
    sid       = "ReadIam"
    actions   = ["iam:Get*", "iam:List*"]
    resources = ["*"]
  }

  statement {
    sid    = "ProtectBoundary"
    effect = "Deny"
    actions = [
      "iam:DeleteRolePermissionsBoundary",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicy",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
    ]
    resources = ["*"]
  }

  # NOTE: PowerUserAccess includes s3:*, so in this single-account layout an
  # apply role could technically write another environment's state object.
  # The production answer is one AWS account per environment (ADR 0003);
  # IAM has no condition key to fence an S3 key prefix inside a Deny here.
}

resource "aws_iam_role_policy" "apply" {
  for_each = local.envs

  name   = "scoped-iam-and-state"
  role   = aws_iam_role.apply[each.key].id
  policy = data.aws_iam_policy_document.apply[each.key].json
}

resource "aws_iam_role_policy" "apply_state" {
  for_each = local.envs

  name   = "terraform-state"
  role   = aws_iam_role.apply[each.key].id
  policy = data.aws_iam_policy_document.state[each.key].json
}
