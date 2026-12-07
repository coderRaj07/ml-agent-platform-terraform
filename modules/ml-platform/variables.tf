variable "name_prefix" {
  description = "Prefix for every resource name, e.g. mlp-dev."
  type        = string
}

variable "account_id" {
  description = "AWS account ID. Appended to bucket names for global uniqueness."
  type        = string
}

variable "kms_key_arn" {
  description = "Platform KMS key for bucket and endpoint encryption."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Boundary attached to every role this module creates."
  type        = string
}

variable "teams" {
  description = <<-EOT
    ML teams to onboard. Map key = team name (also its S3 prefix).
      cost_center : billing tag
      gpu         : optional GPU training pool (needs enable_gpu_training)
      serving     : optional inference endpoint (needs enable_serving)
  EOT
  type = map(object({
    cost_center = string
    gpu = optional(object({
      instance_type = string
      max_nodes     = number
      spot          = optional(bool, true)
    }))
    serving = optional(object({
      image          = string
      model_path     = optional(string, "current/model.tar.gz")
      instance_type  = optional(string, "ml.g5.xlarge")
      instance_count = optional(number, 1)
    }))
  }))

  validation {
    condition     = alltrue([for name in keys(var.teams) : can(regex("^[a-z][a-z0-9-]{1,20}$", name))])
    error_message = "Team names must be 2-21 chars: lowercase letters, digits, hyphens, starting with a letter."
  }

  validation {
    condition     = alltrue([for t in values(var.teams) : t.gpu == null || try(t.gpu.max_nodes <= 8, false)])
    error_message = "A team may not have more than 8 GPU nodes without an approved exception."
  }

  validation {
    condition = alltrue([
      for t in values(var.teams) : t.gpu == null || !contains(["p4d", "p4de", "p5", "p5e", "p5en"], try(split(".", t.gpu.instance_type)[0], ""))
    ])
    error_message = "p4/p5 instance families need an approved exception."
  }
}

variable "dataset_archive_days" {
  description = "Days before dataset objects move to Glacier Instant Retrieval."
  type        = number
  default     = 90
}

variable "noncurrent_version_retention_days" {
  description = "Days to keep old object versions (datasets and models)."
  type        = number
  default     = 180
}

variable "force_destroy" {
  description = "Allow destroying non-empty buckets (ephemeral environments only)."
  type        = bool
  default     = false
}

variable "access_log_bucket" {
  description = "Bucket that receives S3 access logs. null disables access logging."
  type        = string
  default     = null
}

variable "enable_gpu_training" {
  description = "Create GPU node groups for teams that request one. Needs a real EKS cluster."
  type        = bool
  default     = false
}

variable "eks_cluster_name" {
  description = "Existing EKS cluster that hosts GPU node groups."
  type        = string
  default     = ""
}

variable "subnet_ids" {
  description = "Private subnets for GPU node groups."
  type        = list(string)
  default     = []
}

variable "enable_serving" {
  description = "Create SageMaker endpoints for teams that request one."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to every resource (in addition to provider default_tags)."
  type        = map(string)
  default     = {}
}
