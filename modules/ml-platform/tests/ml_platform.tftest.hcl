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
  teams = {
    recs = {
      cost_center = "cc-1001"
      gpu         = { instance_type = "g5.2xlarge", max_nodes = 2 }
    }
    search = {
      cost_center = "cc-1002"
    }
  }
}

run "one_bounded_role_per_team" {
  command = plan

  assert {
    condition     = length(aws_iam_role.training) == 2
    error_message = "Expected one training role per team."
  }

  assert {
    condition     = alltrue([for r in aws_iam_role.training : r.permissions_boundary == var.permissions_boundary_arn])
    error_message = "Every training role must carry the workload boundary."
  }

  assert {
    condition     = aws_iam_role.training["recs"].tags["cost_center"] == "cc-1001"
    error_message = "Team roles must carry the team's cost center."
  }
}

run "team_access_scoped_to_own_prefix" {
  command = plan

  assert {
    condition = contains(
      flatten([for s in data.aws_iam_policy_document.training["search"].statement : s.resources]),
      "arn:aws:s3:::mlp-test-datasets-111122223333/search/*",
    )
    error_message = "search must be able to read its own datasets prefix."
  }

  assert {
    condition = !anytrue([
      for r in flatten([for s in data.aws_iam_policy_document.training["search"].statement : s.resources]) : strcontains(r, "/recs/")
    ])
    error_message = "search must not get access to another team's prefix."
  }
}

run "gpu_pools_off_by_default" {
  command = plan

  assert {
    condition     = length(aws_eks_node_group.gpu) == 0 && length(aws_iam_role.gpu_nodes) == 0
    error_message = "No GPU resources unless enable_gpu_training is true."
  }
}

run "gpu_pool_scales_to_zero_and_is_capped" {
  command = plan

  variables {
    enable_gpu_training = true
    eks_cluster_name    = "ml"
    subnet_ids          = ["subnet-1", "subnet-2"]
  }

  assert {
    condition     = keys(aws_eks_node_group.gpu) == ["recs"]
    error_message = "Only teams that request a GPU pool get one."
  }

  assert {
    condition = (
      aws_eks_node_group.gpu["recs"].scaling_config[0].min_size == 0 &&
      aws_eks_node_group.gpu["recs"].scaling_config[0].max_size == 2
    )
    error_message = "GPU pools must scale to zero and respect the team cap."
  }

  assert {
    condition     = aws_eks_node_group.gpu["recs"].capacity_type == "SPOT"
    error_message = "GPU pools default to Spot capacity."
  }
}

run "rejects_oversized_gpu_pool" {
  command = plan

  variables {
    teams = {
      recs = { cost_center = "cc-1001", gpu = { instance_type = "g5.2xlarge", max_nodes = 20 } }
    }
  }

  expect_failures = [var.teams]
}

run "rejects_p5_without_exception" {
  command = plan

  variables {
    teams = {
      recs = { cost_center = "cc-1001", gpu = { instance_type = "p5.48xlarge", max_nodes = 1 } }
    }
  }

  expect_failures = [var.teams]
}

run "rejects_invalid_team_name" {
  command = plan

  variables {
    teams = {
      Bad_Team = { cost_center = "cc-1" }
    }
  }

  expect_failures = [var.teams]
}
