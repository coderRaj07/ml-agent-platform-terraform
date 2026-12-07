variable "project" {
  description = "Short project code used in every resource name."
  type        = string
  default     = "mlp"
}

variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging or prod."
  }
}

variable "account_id" {
  description = "AWS account ID (bucket-name suffix for global uniqueness)."
  type        = string
}

variable "permissions_boundary_arn" {
  description = "Workload permissions boundary (created by live/global)."
  type        = string
}

variable "teams" {
  description = "ML teams. See modules/ml-platform for the schema."
  type        = any
  default     = {}
}

variable "agents" {
  description = "AI agents. See modules/agent-platform for the schema."
  type        = any
  default     = {}
}

variable "kms_deletion_window_days" {
  description = "KMS key deletion waiting period."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow destroying non-empty buckets. true only for ephemeral environments."
  type        = bool
  default     = false
}

variable "enable_access_logs" {
  description = "Create an access-logs bucket and enable S3 server access logging on every data bucket."
  type        = bool
  default     = true
}

variable "access_log_retention_days" {
  description = "Days to keep S3 server access logs."
  type        = number
  default     = 365
}

variable "dataset_archive_days" {
  description = "Days before datasets move to Glacier Instant Retrieval."
  type        = number
  default     = 90
}

variable "noncurrent_version_retention_days" {
  description = "Days to keep old object versions."
  type        = number
  default     = 180
}

variable "log_retention_days" {
  description = "Agent log retention."
  type        = number
  default     = 90
}

variable "secret_recovery_window_days" {
  description = "Recovery window for deleted secrets."
  type        = number
  default     = 30
}

variable "enable_gpu_training" {
  description = "Create GPU node groups (real AWS with EKS only)."
  type        = bool
  default     = false
}

variable "eks_cluster_name" {
  description = "Existing EKS cluster for GPU node groups."
  type        = string
  default     = ""
}

variable "subnet_ids" {
  description = "Private subnets for GPU node groups."
  type        = list(string)
  default     = []
}

variable "enable_serving" {
  description = "Create SageMaker endpoints (real AWS only)."
  type        = bool
  default     = false
}

variable "enable_bedrock" {
  description = "Create Bedrock agents (real AWS with model access only)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}
