provider "aws" {
  region = var.region

  # Applied to every taggable resource. Required by policy/terraform.rego.
  default_tags {
    tags = {
      project     = var.project
      environment = var.environment
      managed_by  = "terraform"
      repository  = var.repository
      cost_center = "platform" # teams/agents override with their own
    }
  }
}
