variable "name" {
  description = "Name of the boundary policy. Environment stacks look it up by this name."
  type        = string
}

variable "allowed_regions" {
  description = "Regions workloads may call."
  type        = list(string)

  validation {
    condition     = length(var.allowed_regions) > 0
    error_message = "At least one region must be allowed."
  }
}

variable "protected_bucket_arns" {
  description = "Bucket ARNs no workload may touch, e.g. the Terraform state bucket."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags for the policy."
  type        = map(string)
  default     = {}
}
