variable "name" {
  description = "Globally unique bucket name."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.name))
    error_message = "Bucket name must be 3-63 chars of lowercase letters, digits, dots and hyphens."
  }
}

variable "kms_key_arn" {
  description = "Customer-managed KMS key used for default bucket encryption."
  type        = string

  validation {
    condition     = can(regex("^arn:aws[a-z-]*:kms:", var.kms_key_arn))
    error_message = "kms_key_arn must be a KMS key ARN."
  }
}

variable "versioning" {
  description = "Enable object versioning (recommended: reproducible ML datasets, accidental-delete recovery)."
  type        = bool
  default     = true
}

variable "force_destroy" {
  description = "Allow `terraform destroy` to delete a non-empty bucket. Only for ephemeral environments."
  type        = bool
  default     = false
}

variable "access_log_bucket" {
  description = "Name of a bucket that receives S3 server access logs. null disables access logging."
  type        = string
  default     = null
}

variable "lifecycle_rules" {
  description = "Cost-control rules: transition objects under a prefix to a colder storage class and expire old versions."
  type = list(object({
    id                         = string
    prefix                     = string
    transition_days            = optional(number)
    storage_class              = optional(string, "GLACIER_IR")
    noncurrent_expiration_days = optional(number)
  }))
  default = []
}

variable "tags" {
  description = "Extra tags for the bucket."
  type        = map(string)
  default     = {}
}
