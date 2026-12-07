# Mock AWS provider: no credentials, no network. Data sources get fixed values;
# resources get generated values for computed attributes.
mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}

variables {
  github_repo              = "acme/ml-platform"
  environments             = ["dev", "prod"]
  name_prefix              = "mlp"
  state_bucket_name        = "mlp-tfstate-111122223333"
  state_kms_key_arn        = "arn:aws:kms:us-east-1:111122223333:key/state"
  permissions_boundary_arn = "arn:aws:iam::111122223333:policy/mlp-workload-boundary"
}

run "plan_roles_trust_prs_and_main_only" {
  command = plan

  assert {
    condition = toset(flatten([
      for c in data.aws_iam_policy_document.plan_trust.statement[0].condition : c.values
      if c.variable == "token.actions.githubusercontent.com:sub"
    ])) == toset(["repo:acme/ml-platform:pull_request", "repo:acme/ml-platform:ref:refs/heads/main"])
    error_message = "Plan roles may only be assumed from PRs and the default branch."
  }
}

run "apply_role_trusts_only_its_github_environment" {
  command = plan

  assert {
    condition = flatten([
      for c in data.aws_iam_policy_document.apply_trust["prod"].statement[0].condition : c.values
      if c.variable == "token.actions.githubusercontent.com:sub"
    ]) == ["repo:acme/ml-platform:environment:prod"]
    error_message = "The prod apply role must only trust the prod GitHub Environment."
  }
}

run "ci_roles_live_under_ci_path" {
  command = plan

  assert {
    condition     = alltrue([for r in merge(aws_iam_role.plan, aws_iam_role.apply) : r.path == "/ci/"])
    error_message = "CI roles must live under /ci/."
  }
}

run "apply_roles_never_get_admin" {
  command = plan

  assert {
    condition     = alltrue([for a in aws_iam_role_policy_attachment.apply_poweruser : endswith(a.policy_arn, "/PowerUserAccess")])
    error_message = "Apply roles use PowerUserAccess plus scoped IAM, never AdministratorAccess."
  }
}

run "apply_roles_can_only_create_bounded_roles" {
  command = plan

  assert {
    condition = flatten([
      for s in data.aws_iam_policy_document.apply["dev"].statement : [
        for c in s.condition : c.values if c.variable == "iam:PermissionsBoundary"
      ] if s.sid == "CreateBoundedRolesOnly"
    ]) == [var.permissions_boundary_arn]
    error_message = "iam:CreateRole must require the workload boundary."
  }

  assert {
    condition = flatten([
      for s in data.aws_iam_policy_document.apply["dev"].statement : s.resources if s.sid == "CreateBoundedRolesOnly"
    ]) == ["arn:aws:iam::111122223333:role/mlp-dev-*"]
    error_message = "The dev apply role may only create roles in the dev namespace."
  }
}

run "rejects_malformed_repo" {
  command = plan

  variables {
    github_repo = "not-a-repo"
  }

  expect_failures = [var.github_repo]
}
