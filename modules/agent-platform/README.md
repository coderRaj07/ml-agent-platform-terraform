# agent-platform

Infrastructure for production AI agents. **Onboarding an agent is one map entry.**

Per agent: a prefix in the shared encrypted documents bucket, a KMS-encrypted Secrets Manager
secret for third-party API keys, a KMS-encrypted log group with retention, a least-privilege role
(invoke **one** model, read **its** docs and **its** secret, write **its** logs, boundary attached),
and optionally the Bedrock agent itself (`enable_bedrock`).

Secret **values** are never managed by Terraform: they are set out-of-band, so they never appear
in code or in state.

```hcl
agents = {
  support-bot = {
    cost_center      = "cc-2001-cx"
    foundation_model = "anthropic.claude-3-5-haiku-20241022-v1:0"
    instruction      = "Answer support questions from the knowledge base only; escalate when unsure."
  }
}
```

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
| <a name="module_docs"></a> [docs](#module\_docs) | ../s3-secure-bucket | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bedrockagent_agent.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bedrockagent_agent) | resource |
| [aws_cloudwatch_log_group.agent](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_iam_role.agent](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.agent](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_secretsmanager_secret.api_keys](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/secretsmanager_secret) | resource |
| [aws_iam_policy_document.agent](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.bedrock_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_log_bucket"></a> [access\_log\_bucket](#input\_access\_log\_bucket) | Bucket that receives S3 access logs. null disables access logging. | `string` | `null` | no |
| <a name="input_account_id"></a> [account\_id](#input\_account\_id) | AWS account ID. | `string` | n/a | yes |
| <a name="input_agents"></a> [agents](#input\_agents) | AI agents to provision. Map key = agent name (also its docs prefix). | <pre>map(object({<br/>    cost_center              = string<br/>    foundation_model         = string<br/>    instruction              = string<br/>    idle_session_ttl_seconds = optional(number, 600)<br/>  }))</pre> | n/a | yes |
| <a name="input_enable_bedrock"></a> [enable\_bedrock](#input\_enable\_bedrock) | Create Bedrock agent definitions. Needs a real account with Bedrock model access. | `bool` | `false` | no |
| <a name="input_force_destroy"></a> [force\_destroy](#input\_force\_destroy) | Allow destroying the non-empty documents bucket (ephemeral environments only). | `bool` | `false` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Platform KMS key for documents, secrets, logs and the agent. | `string` | n/a | yes |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | CloudWatch Logs retention for agent logs. | `number` | `90` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Prefix for every resource name, e.g. mlp-dev. | `string` | n/a | yes |
| <a name="input_permissions_boundary_arn"></a> [permissions\_boundary\_arn](#input\_permissions\_boundary\_arn) | Boundary attached to every agent role. | `string` | n/a | yes |
| <a name="input_secret_recovery_window_days"></a> [secret\_recovery\_window\_days](#input\_secret\_recovery\_window\_days) | Days a deleted secret stays recoverable (0 = delete immediately; ephemeral envs only). | `number` | `30` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every resource (in addition to provider default\_tags). | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_agent_role_arns"></a> [agent\_role\_arns](#output\_agent\_role\_arns) | IAM role ARN per agent. |
| <a name="output_docs_bucket"></a> [docs\_bucket](#output\_docs\_bucket) | Shared agent documents bucket name. |
| <a name="output_log_groups"></a> [log\_groups](#output\_log\_groups) | Log group name per agent. |
| <a name="output_secret_names"></a> [secret\_names](#output\_secret\_names) | Secrets Manager secret name per agent. |
<!-- END_TF_DOCS -->
