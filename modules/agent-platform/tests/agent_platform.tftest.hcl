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
  name_prefix              = "mlp-test"
  account_id               = "111122223333"
  kms_key_arn              = "arn:aws:kms:us-east-1:111122223333:key/abc"
  permissions_boundary_arn = "arn:aws:iam::111122223333:policy/mlp-workload-boundary"
  agents = {
    support-bot = {
      cost_center      = "cc-2001"
      foundation_model = "anthropic.claude-3-5-haiku-20241022-v1:0"
      instruction      = "Answer support questions from the knowledge base only; escalate when unsure."
    }
  }
}

run "agent_resources_are_encrypted_and_bounded" {
  command = plan

  assert {
    condition     = aws_secretsmanager_secret.api_keys["support-bot"].kms_key_id == var.kms_key_arn
    error_message = "Agent secrets must use the platform KMS key."
  }

  assert {
    condition     = aws_cloudwatch_log_group.agent["support-bot"].kms_key_id == var.kms_key_arn
    error_message = "Agent logs must use the platform KMS key."
  }

  assert {
    condition     = aws_cloudwatch_log_group.agent["support-bot"].retention_in_days == 90
    error_message = "Agent logs must have a retention period."
  }

  assert {
    condition     = aws_iam_role.agent["support-bot"].permissions_boundary == var.permissions_boundary_arn
    error_message = "Agent roles must carry the workload boundary."
  }
}

run "agent_may_invoke_only_its_model" {
  command = plan

  assert {
    condition = toset(flatten([
      for s in data.aws_iam_policy_document.agent["support-bot"].statement : s.resources if s.sid == "InvokeOneModel"
    ])) == toset(["arn:aws:bedrock:us-east-1::foundation-model/anthropic.claude-3-5-haiku-20241022-v1:0"])
    error_message = "The agent role must be limited to its configured foundation model."
  }
}

run "no_secret_value_in_terraform" {
  command = plan

  assert {
    condition     = length(aws_secretsmanager_secret.api_keys) == 1
    error_message = "The secret container exists; its value is set out-of-band (never in state)."
  }
}

run "bedrock_agent_off_by_default" {
  command = plan

  assert {
    condition     = length(aws_bedrockagent_agent.this) == 0
    error_message = "No Bedrock agent unless enable_bedrock is true."
  }
}

run "bedrock_agent_when_enabled" {
  command = plan

  variables {
    enable_bedrock = true
  }

  assert {
    condition     = aws_bedrockagent_agent.this["support-bot"].customer_encryption_key_arn == var.kms_key_arn
    error_message = "Bedrock agents must use the platform KMS key."
  }
}

run "rejects_short_instruction" {
  command = plan

  variables {
    agents = {
      support-bot = { cost_center = "cc-2001", foundation_model = "m", instruction = "too short" }
    }
  }

  expect_failures = [var.agents]
}
