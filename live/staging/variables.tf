variable "project" {
  description = "Short project code."
  type        = string
  default     = "mlp"
}

variable "environment" {
  description = "Environment name."
  type        = string
}

variable "region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "repository" {
  description = "Source repository (tag on every resource)."
  type        = string
  default     = "github.com/coderRaj07/ml-agent-platform-terraform"
}

variable "teams" {
  description = "ML teams to onboard (schema: modules/ml-platform)."
  type        = any
  default     = {}
}

variable "agents" {
  description = "AI agents to provision (schema: modules/agent-platform)."
  type        = any
  default     = {}
}

variable "kms_deletion_window_days" {
  description = "KMS key deletion waiting period."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow destroying non-empty buckets."
  type        = bool
  default     = false
}

variable "enable_access_logs" {
  description = "S3 server access logging."
  type        = bool
  default     = true
}

variable "dataset_archive_days" {
  description = "Days before datasets move to Glacier IR."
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
  description = "GPU node groups (real AWS + EKS)."
  type        = bool
  default     = false
}

variable "eks_cluster_name" {
  description = "EKS cluster for GPU node groups."
  type        = string
  default     = ""
}

variable "subnet_ids" {
  description = "Subnets for GPU node groups."
  type        = list(string)
  default     = []
}

variable "enable_serving" {
  description = "SageMaker endpoints (real AWS)."
  type        = bool
  default     = false
}

variable "enable_bedrock" {
  description = "Bedrock agents (real AWS with model access)."
  type        = bool
  default     = false
}
