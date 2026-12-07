# workload-boundary

The IAM permissions boundary every workload role carries: the **ceiling** on what
training jobs, endpoints and agents can ever do, whatever policies are attached.

* Allows only the services workloads need (S3, KMS data operations, Secrets Manager reads, Logs, Bedrock invoke, SageMaker, ECR pulls).
* Denies all IAM, Organizations and Account administration, plus `sts:AssumeRole`.
* Denies any access to the Terraform state bucket.
* Denies calls outside the approved regions (data residency).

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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_policy_document.boundary](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_allowed_regions"></a> [allowed\_regions](#input\_allowed\_regions) | Regions workloads may call. | `list(string)` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the boundary policy. Environment stacks look it up by this name. | `string` | n/a | yes |
| <a name="input_protected_bucket_arns"></a> [protected\_bucket\_arns](#input\_protected\_bucket\_arns) | Bucket ARNs no workload may touch, e.g. the Terraform state bucket. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Extra tags for the policy. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | Boundary policy ARN. |
| <a name="output_name"></a> [name](#output\_name) | Boundary policy name. |
<!-- END_TF_DOCS -->
