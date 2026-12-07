variable "project" {
  description = "Short project code."
  type        = string
  default     = "mlp"
}

variable "region" {
  description = "Home region."
  type        = string
  default     = "us-east-1"
}

variable "allowed_regions" {
  description = "Regions workloads may call (data residency)."
  type        = list(string)
  default     = ["us-east-1"]
}

variable "github_repo" {
  description = "owner/name of this repository on GitHub."
  type        = string
}

variable "environments" {
  description = "Environments that get CI roles."
  type        = list(string)
  default     = ["dev", "staging", "prod"]
}
