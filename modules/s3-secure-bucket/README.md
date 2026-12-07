# s3-secure-bucket

The one way this platform creates S3 buckets. Secure by default; nothing to opt into:

| Control | Setting |
|---|---|
| Encryption | SSE-KMS with a customer-managed key + S3 Bucket Keys (lower KMS cost) |
| Public access | All four public-access-block flags on |
| ACLs | Disabled (`BucketOwnerEnforced`) |
| Transport | Bucket policy denies non-TLS and TLS < 1.2 |
| Versioning | On by default |
| Cost hygiene | Incomplete multipart uploads aborted after 7 days, plus caller lifecycle rules |
| Access logs | Opt-in via `access_log_bucket` (staging/prod turn it on) |

The `arn` output is built from the name, so IAM policies that reference it are
fully known at plan time and visible to reviewers and the policy pack.

```hcl
module "datasets" {
  source      = "../../modules/s3-secure-bucket"
  name        = "mlp-prod-datasets-123456789012"
  kms_key_arn = module.kms.arn
  lifecycle_rules = [
    { id = "archive", prefix = "", transition_days = 90, noncurrent_expiration_days = 365 },
  ]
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
| [aws_s3_bucket.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_logging.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_logging) | resource |
| [aws_s3_bucket_ownership_controls.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_ownership_controls) | resource |
| [aws_s3_bucket_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_policy) | resource |
| [aws_s3_bucket_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |
| [aws_iam_policy_document.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_access_log_bucket"></a> [access\_log\_bucket](#input\_access\_log\_bucket) | Name of a bucket that receives S3 server access logs. null disables access logging. | `string` | `null` | no |
| <a name="input_force_destroy"></a> [force\_destroy](#input\_force\_destroy) | Allow `terraform destroy` to delete a non-empty bucket. Only for ephemeral environments. | `bool` | `false` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Customer-managed KMS key used for default bucket encryption. | `string` | n/a | yes |
| <a name="input_lifecycle_rules"></a> [lifecycle\_rules](#input\_lifecycle\_rules) | Cost-control rules: transition objects under a prefix to a colder storage class and expire old versions. | <pre>list(object({<br/>    id                         = string<br/>    prefix                     = string<br/>    transition_days            = optional(number)<br/>    storage_class              = optional(string, "GLACIER_IR")<br/>    noncurrent_expiration_days = optional(number)<br/>  }))</pre> | `[]` | no |
| <a name="input_name"></a> [name](#input\_name) | Globally unique bucket name. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Extra tags for the bucket. | `map(string)` | `{}` | no |
| <a name="input_versioning"></a> [versioning](#input\_versioning) | Enable object versioning (recommended: reproducible ML datasets, accidental-delete recovery). | `bool` | `true` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | Bucket ARN (known at plan time). |
| <a name="output_name"></a> [name](#output\_name) | Bucket name. |
<!-- END_TF_DOCS -->
