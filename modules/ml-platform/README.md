# ml-platform

Self-service ML infrastructure. **Onboarding a team is one map entry.**

Per team: a prefix in the shared datasets and models buckets, a training role that
can only reach its own prefixes (with the permissions boundary attached),
an optional capped, scale-to-zero GPU node group, and an optional SageMaker endpoint.

```hcl
teams = {
  recommendations = {
    cost_center = "cc-1001-recsys"
    gpu         = { instance_type = "g5.2xlarge", max_nodes = 4 }
    serving     = { image = "123456789012.dkr.ecr.us-east-1.amazonaws.com/recsys:1.4.0" }
  }
  search = { cost_center = "cc-1002-search" }
}
```

Guardrails in the input validation: team name format, at most 8 GPU nodes per team, no p4/p5 families
without an exception. The policy pack enforces the same limits again on the plan (defense in depth).

GPU pools and endpoints need a real AWS account (EKS cluster, ECR image), so they sit behind
`enable_gpu_training` and `enable_serving`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.10.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_datasets"></a> [datasets](#module\_datasets) | ../s3-secure-bucket | n/a |
| <a name="module_models"></a> [models](#module\_models) | ../s3-secure-bucket | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_eks_node_group.gpu](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) | resource |
| [aws_iam_role.gpu_nodes](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.serving](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.training](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.serving](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.training](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.gpu_nodes](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_sagemaker_endpoint.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_endpoint) | resource |
| [aws_sagemaker_endpoint_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_endpoint_configuration) | resource |
| [aws_sagemaker_model.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/sagemaker_model) | resource |
| [aws_iam_policy_document.sagemaker_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.training](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_log_bucket"></a> [access\_log\_bucket](#input\_access\_log\_bucket) | Bucket that receives S3 access logs. null disables access logging. | `string` | `null` | no |
| <a name="input_account_id"></a> [account\_id](#input\_account\_id) | AWS account ID. Appended to bucket names for global uniqueness. | `string` | n/a | yes |
| <a name="input_dataset_archive_days"></a> [dataset\_archive\_days](#input\_dataset\_archive\_days) | Days before dataset objects move to Glacier Instant Retrieval. | `number` | `90` | no |
| <a name="input_eks_cluster_name"></a> [eks\_cluster\_name](#input\_eks\_cluster\_name) | Existing EKS cluster that hosts GPU node groups. | `string` | `""` | no |
| <a name="input_enable_gpu_training"></a> [enable\_gpu\_training](#input\_enable\_gpu\_training) | Create GPU node groups for teams that request one. Needs a real EKS cluster. | `bool` | `false` | no |
| <a name="input_enable_serving"></a> [enable\_serving](#input\_enable\_serving) | Create SageMaker endpoints for teams that request one. | `bool` | `false` | no |
| <a name="input_force_destroy"></a> [force\_destroy](#input\_force\_destroy) | Allow destroying non-empty buckets (ephemeral environments only). | `bool` | `false` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Platform KMS key for bucket and endpoint encryption. | `string` | n/a | yes |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Prefix for every resource name, e.g. mlp-dev. | `string` | n/a | yes |
| <a name="input_noncurrent_version_retention_days"></a> [noncurrent\_version\_retention\_days](#input\_noncurrent\_version\_retention\_days) | Days to keep old object versions (datasets and models). | `number` | `180` | no |
| <a name="input_permissions_boundary_arn"></a> [permissions\_boundary\_arn](#input\_permissions\_boundary\_arn) | Boundary attached to every role this module creates. | `string` | n/a | yes |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Private subnets for GPU node groups. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every resource (in addition to provider default\_tags). | `map(string)` | `{}` | no |
| <a name="input_teams"></a> [teams](#input\_teams) | ML teams to onboard. Map key = team name (also its S3 prefix).<br/>  cost\_center : billing tag<br/>  gpu         : optional GPU training pool (needs enable\_gpu\_training)<br/>  serving     : optional inference endpoint (needs enable\_serving) | <pre>map(object({<br/>    cost_center = string<br/>    gpu = optional(object({<br/>      instance_type = string<br/>      max_nodes     = number<br/>      spot          = optional(bool, true)<br/>    }))<br/>    serving = optional(object({<br/>      image          = string<br/>      model_path     = optional(string, "current/model.tar.gz")<br/>      instance_type  = optional(string, "ml.g5.xlarge")<br/>      instance_count = optional(number, 1)<br/>    }))<br/>  }))</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_datasets_bucket"></a> [datasets\_bucket](#output\_datasets\_bucket) | Shared datasets bucket name. |
| <a name="output_endpoints"></a> [endpoints](#output\_endpoints) | Inference endpoint name per team (empty unless enable\_serving). |
| <a name="output_gpu_node_groups"></a> [gpu\_node\_groups](#output\_gpu\_node\_groups) | GPU node group name per team (empty unless enable\_gpu\_training). |
| <a name="output_models_bucket"></a> [models\_bucket](#output\_models\_bucket) | Shared model-artifacts bucket name. |
| <a name="output_training_role_arns"></a> [training\_role\_arns](#output\_training\_role\_arns) | Training role ARN per team. |
<!-- END_TF_DOCS -->
