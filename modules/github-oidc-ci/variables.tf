variable "github_repo" {
  description = "owner/name of the repository whose workflows may assume the CI roles."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repo))
    error_message = "github_repo must look like owner/name."
  }
}

variable "default_branch" {
  description = "Branch whose scheduled workflows (drift detection) may assume the plan roles."
  type        = string
  default     = "main"
}

variable "environments" {
  description = "Environments that get a plan role and an apply role."
  type        = list(string)
}

variable "name_prefix" {
  description = "Project prefix. Apply roles may only manage IAM roles named <prefix>-<env>-*."
  type        = string
}

variable "state_bucket_name" {
  description = "Terraform state bucket (from live/bootstrap)."
  type        = string
}

variable "state_kms_key_arn" {
  description = "KMS key that encrypts the state bucket (from live/bootstrap)."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Boundary every role created by the apply roles must carry."
  type        = string
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
