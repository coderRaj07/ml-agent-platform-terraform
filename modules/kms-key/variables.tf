variable "alias" {
  description = "Key alias without the `alias/` prefix."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9/_-]{1,250}$", var.alias)) && !startswith(var.alias, "aws/")
    error_message = "Alias must be 1-250 chars of [a-zA-Z0-9/_-] and must not start with aws/."
  }
}

variable "description" {
  description = "Human-readable purpose of the key."
  type        = string
}

variable "deletion_window_in_days" {
  description = "Waiting period before a scheduled key deletion completes (7-30)."
  type        = number
  default     = 30

  validation {
    condition     = var.deletion_window_in_days >= 7 && var.deletion_window_in_days <= 30
    error_message = "deletion_window_in_days must be between 7 and 30."
  }
}

variable "allow_cloudwatch_logs" {
  description = "Add a key-policy statement that lets CloudWatch Logs use the key for this account's log groups."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags for the key."
  type        = map(string)
  default     = {}
}
