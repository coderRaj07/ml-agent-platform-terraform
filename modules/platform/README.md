# platform

Composition module: one complete environment (KMS key, optional access-logs bucket,
ML platform, agent platform). Every `live/<env>` root calls only this module, so
environments can differ in their **inputs** but never in their **structure**.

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
| <a name="module_agents"></a> [agents](#module\_agents) | ../agent-platform | n/a |
| <a name="module_kms"></a> [kms](#module\_kms) | ../kms-key | n/a |
| <a name="module_ml"></a> [ml](#module\_ml) | ../ml-platform | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_s3_bucket.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_ownership_controls.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_iam_policy_document.access_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_log_retention_days"></a> [access\_log\_retention\_days](#input\_access\_log\_retention\_days) | Days to keep S3 server access logs. | `number` | `365` | no |
| <a name="input_account_id"></a> [account\_id](#input\_account\_id) | AWS account ID (bucket-name suffix for global uniqueness). | `string` | n/a | yes |
| <a name="input_agents"></a> [agents](#input\_agents) | AI agents. See modules/agent-platform for the schema. | `any` | `{}` | no |
| <a name="input_dataset_archive_days"></a> [dataset\_archive\_days](#input\_dataset\_archive\_days) | Days before datasets move to Glacier Instant Retrieval. | `number` | `90` | no |
| <a name="input_eks_cluster_name"></a> [eks\_cluster\_name](#input\_eks\_cluster\_name) | Existing EKS cluster for GPU node groups. | `string` | `""` | no |
| <a name="input_enable_access_logs"></a> [enable\_access\_logs](#input\_enable\_access\_logs) | Create an access-logs bucket and enable S3 server access logging on every data bucket. | `bool` | `true` | no |
| <a name="input_enable_bedrock"></a> [enable\_bedrock](#input\_enable\_bedrock) | Create Bedrock agents (real AWS with model access only). | `bool` | `false` | no |
| <a name="input_enable_gpu_training"></a> [enable\_gpu\_training](#input\_enable\_gpu\_training) | Create GPU node groups (real AWS with EKS only). | `bool` | `false` | no |
| <a name="input_enable_serving"></a> [enable\_serving](#input\_enable\_serving) | Create SageMaker endpoints (real AWS only). | `bool` | `false` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | Environment name. | `string` | n/a | yes |
| <a name="input_force_destroy"></a> [force\_destroy](#input\_force\_destroy) | Allow destroying non-empty buckets. true only for ephemeral environments. | `bool` | `false` | no |
| <a name="input_kms_deletion_window_days"></a> [kms\_deletion\_window\_days](#input\_kms\_deletion\_window\_days) | KMS key deletion waiting period. | `number` | `30` | no |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Agent log retention. | `number` | `90` | no |
| <a name="input_noncurrent_version_retention_days"></a> [noncurrent\_version\_retention\_days](#input\_noncurrent\_version\_retention\_days) | Days to keep old object versions. | `number` | `180` | no |
| <a name="input_permissions_boundary_arn"></a> [permissions\_boundary\_arn](#input\_permissions\_boundary\_arn) | Workload permissions boundary (created by live/global). | `string` | n/a | yes |
| <a name="input_project"></a> [project](#input\_project) | Short project code used in every resource name. | `string` | `"mlp"` | no |
| <a name="input_secret_recovery_window_days"></a> [secret\_recovery\_window\_days](#input\_secret\_recovery\_window\_days) | Recovery window for deleted secrets. | `number` | `30` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Private subnets for GPU node groups. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Extra tags for every resource. | `map(string)` | `{}` | no |
| <a name="input_teams"></a> [teams](#input\_teams) | ML teams. See modules/ml-platform for the schema. | `any` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_access_log_bucket"></a> [access\_log\_bucket](#output\_access\_log\_bucket) | S3 access-logs bucket (null when disabled). |
| <a name="output_agent_docs_bucket"></a> [agent\_docs\_bucket](#output\_agent\_docs\_bucket) | Agent documents bucket. |
| <a name="output_agent_role_arns"></a> [agent\_role\_arns](#output\_agent\_role\_arns) | IAM role per agent. |
| <a name="output_agent_secret_names"></a> [agent\_secret\_names](#output\_agent\_secret\_names) | Secret name per agent. |
| <a name="output_datasets_bucket"></a> [datasets\_bucket](#output\_datasets\_bucket) | Datasets bucket. |
| <a name="output_kms_key_arn"></a> [kms\_key\_arn](#output\_kms\_key\_arn) | Platform KMS key ARN. |
| <a name="output_models_bucket"></a> [models\_bucket](#output\_models\_bucket) | Model-artifacts bucket. |
| <a name="output_training_role_arns"></a> [training\_role\_arns](#output\_training\_role\_arns) | Training role per team. |
<!-- END_TF_DOCS -->
