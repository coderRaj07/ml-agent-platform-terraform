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
  name        = "unit-test-bucket"
  kms_key_arn = "arn:aws:kms:us-east-1:111122223333:key/abc"
}

run "secure_by_default" {
  command = plan

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.this.block_public_acls,
      aws_s3_bucket_public_access_block.this.block_public_policy,
      aws_s3_bucket_public_access_block.this.ignore_public_acls,
      aws_s3_bucket_public_access_block.this.restrict_public_buckets,
    ])
    error_message = "All four public-access-block flags must be true."
  }

  assert {
    condition     = one(one(aws_s3_bucket_server_side_encryption_configuration.this.rule).apply_server_side_encryption_by_default).sse_algorithm == "aws:kms"
    error_message = "Default encryption must be SSE-KMS."
  }

  assert {
    condition     = one(aws_s3_bucket_server_side_encryption_configuration.this.rule).bucket_key_enabled
    error_message = "S3 Bucket Keys must be enabled to cut KMS request cost."
  }

  assert {
    condition     = one(aws_s3_bucket_versioning.this.versioning_configuration).status == "Enabled"
    error_message = "Versioning must be on by default."
  }

  assert {
    condition     = one(aws_s3_bucket_ownership_controls.this.rule).object_ownership == "BucketOwnerEnforced"
    error_message = "ACLs must be disabled (BucketOwnerEnforced)."
  }

  assert {
    condition     = aws_s3_bucket.this.force_destroy == false
    error_message = "force_destroy must default to false."
  }

  assert {
    condition     = output.arn == "arn:aws:s3:::unit-test-bucket"
    error_message = "ARN output must be known at plan time and correctly formed."
  }

  assert {
    condition     = length(aws_s3_bucket_logging.this) == 0
    error_message = "Access logging is off unless a target bucket is given."
  }
}

run "abort_multipart_rule_always_present" {
  command = plan

  variables {
    lifecycle_rules = [{ id = "archive", prefix = "raw/", transition_days = 30 }]
  }

  assert {
    condition     = length(aws_s3_bucket_lifecycle_configuration.this.rule) == 2
    error_message = "Expected the built-in multipart rule plus one caller rule."
  }

  assert {
    condition     = contains([for r in aws_s3_bucket_lifecycle_configuration.this.rule : r.id], "abort-incomplete-multipart-uploads")
    error_message = "The abort-incomplete-multipart-uploads rule must always exist."
  }
}

run "access_logging_when_target_given" {
  command = plan

  variables {
    access_log_bucket = "central-access-logs"
  }

  assert {
    condition     = aws_s3_bucket_logging.this[0].target_prefix == "unit-test-bucket/"
    error_message = "Logs must be written under the bucket's own prefix."
  }
}

run "rejects_invalid_bucket_name" {
  command = plan

  variables {
    name = "Invalid_Bucket"
  }

  expect_failures = [var.name]
}

run "rejects_non_kms_key" {
  command = plan

  variables {
    kms_key_arn = "alias/aws/s3"
  }

  expect_failures = [var.kms_key_arn]
}
