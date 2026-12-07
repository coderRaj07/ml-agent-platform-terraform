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
  alias       = "mlp-test"
  description = "unit test key"
}

run "rotation_enabled" {
  command = plan

  assert {
    condition     = aws_kms_key.this.enable_key_rotation
    error_message = "Key rotation must always be enabled."
  }
}

run "logs_statement_only_when_requested" {
  command = plan

  assert {
    condition     = length(data.aws_iam_policy_document.key.statement) == 1
    error_message = "Only the account-admin statement by default."
  }
}

run "logs_statement_scoped_to_account_log_groups" {
  command = plan

  variables {
    allow_cloudwatch_logs = true
  }

  assert {
    condition = flatten([
      for s in data.aws_iam_policy_document.key.statement : [for c in s.condition : c.values] if s.sid == "CloudWatchLogs"
    ]) == ["arn:aws:logs:us-east-1:111122223333:log-group:*"]
    error_message = "Logs may use the key only for this account's log groups."
  }
}

run "rejects_aws_reserved_alias" {
  command = plan

  variables {
    alias = "aws/s3"
  }

  expect_failures = [var.alias]
}

run "rejects_short_deletion_window" {
  command = plan

  variables {
    deletion_window_in_days = 3
  }

  expect_failures = [var.deletion_window_in_days]
}
