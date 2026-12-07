variable "name_prefix" {
  description = "Prefix for every resource name, e.g. mlp-dev."
  type        = string
}

variable "account_id" {
  description = "AWS account ID."
  type        = string
}

variable "kms_key_arn" {
  description = "Platform KMS key for documents, secrets, logs and the agent."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Boundary attached to every agent role."
  type        = string
}

variable "agents" {
  description = "AI agents to provision. Map key = agent name (also its docs prefix)."
  type = map(object({
    cost_center              = string
    foundation_model         = string
    instruction              = string
    idle_session_ttl_seconds = optional(number, 600)
  }))

  validation {
    condition     = alltrue([for name in keys(var.agents) : can(regex("^[a-z][a-z0-9-]{1,30}$", name))])
    error_message = "Agent names must be 2-31 chars: lowercase letters, digits, hyphens, starting with a letter."
  }

  validation {
    condition     = alltrue([for a in values(var.agents) : length(a.instruction) >= 40])
    error_message = "Bedrock requires an agent instruction of at least 40 characters."
  }
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for agent logs."
  type        = number
  default     = 90

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a value CloudWatch Logs accepts."
  }
}

variable "secret_recovery_window_days" {
  description = "Days a deleted secret stays recoverable (0 = delete immediately; ephemeral envs only)."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow destroying the non-empty documents bucket (ephemeral environments only)."
  type        = bool
  default     = false
}

variable "access_log_bucket" {
  description = "Bucket that receives S3 access logs. null disables access logging."
  type        = string
  default     = null
}

variable "enable_bedrock" {
  description = "Create Bedrock agent definitions. Needs a real account with Bedrock model access."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to every resource (in addition to provider default_tags)."
  type        = map(string)
  default     = {}
}
