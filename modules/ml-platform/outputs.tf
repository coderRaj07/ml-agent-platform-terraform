output "datasets_bucket" {
  description = "Shared datasets bucket name."
  value       = module.datasets.name
}

output "models_bucket" {
  description = "Shared model-artifacts bucket name."
  value       = module.models.name
}

output "training_role_arns" {
  description = "Training role ARN per team."
  value       = { for team, role in aws_iam_role.training : team => role.arn }
}

output "gpu_node_groups" {
  description = "GPU node group name per team (empty unless enable_gpu_training)."
  value       = { for team, ng in aws_eks_node_group.gpu : team => ng.node_group_name }
}

output "endpoints" {
  description = "Inference endpoint name per team (empty unless enable_serving)."
  value       = { for team, ep in aws_sagemaker_endpoint.this : team => ep.name }
}
