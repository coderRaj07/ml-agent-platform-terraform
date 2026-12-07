# kms-key

Customer-managed KMS key with **automatic rotation always on** and an alias.
The key policy delegates to IAM (account root), and can optionally allow
CloudWatch Logs to use the key, scoped to this account's log groups only.

```hcl
module "kms" {
  source                = "../../modules/kms-key"
  alias                 = "mlp-prod"
  description           = "Platform data key"
  allow_cloudwatch_logs = true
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_kms_alias.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.key](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_alias"></a> [alias](#input\_alias) | Key alias without the `alias/` prefix. | `string` | n/a | yes |
| <a name="input_allow_cloudwatch_logs"></a> [allow\_cloudwatch\_logs](#input\_allow\_cloudwatch\_logs) | Add a key-policy statement that lets CloudWatch Logs use the key for this account's log groups. | `bool` | `false` | no |
| <a name="input_deletion_window_in_days"></a> [deletion\_window\_in\_days](#input\_deletion\_window\_in\_days) | Waiting period before a scheduled key deletion completes (7-30). | `number` | `30` | no |
| <a name="input_description"></a> [description](#input\_description) | Human-readable purpose of the key. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Extra tags for the key. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_alias_name"></a> [alias\_name](#output\_alias\_name) | Full alias name (alias/...). |
| <a name="output_arn"></a> [arn](#output\_arn) | Key ARN. |
| <a name="output_key_id"></a> [key\_id](#output\_key\_id) | Key ID. |
<!-- END_TF_DOCS -->
