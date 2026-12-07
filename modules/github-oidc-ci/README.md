# github-oidc-ci

Keyless CI for GitHub Actions through OIDC: no AWS access keys exist anywhere.

| Role | Who can assume it (`sub` claim) | Permissions |
|---|---|---|
| `<prefix>-<env>-tf-plan` | any pull request; scheduled runs on `main` (drift) | `ReadOnlyAccess`, plus state read and lock-file write |
| `<prefix>-<env>-tf-apply` | only the GitHub Environment `<env>` (required reviewers on staging/prod) | `PowerUserAccess`, plus IAM limited to creating roles **named `<prefix>-<env>-*` that carry the workload boundary** |

So an AI coding agent (or anyone) can open a PR and get a plan, but cannot apply
without a merge and an environment approval, and even the apply role cannot create
a role that escapes the permissions boundary.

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
| [aws_iam_openid_connect_provider.github](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_openid_connect_provider) | resource |
| [aws_iam_role.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.plan](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.apply_state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.plan_state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.apply_poweruser](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.plan_readonly](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.apply](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.apply_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.plan_trust](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_default_branch"></a> [default\_branch](#input\_default\_branch) | Branch whose scheduled workflows (drift detection) may assume the plan roles. | `string` | `"main"` | no |
| <a name="input_environments"></a> [environments](#input\_environments) | Environments that get a plan role and an apply role. | `list(string)` | n/a | yes |
| <a name="input_github_repo"></a> [github\_repo](#input\_github\_repo) | owner/name of the repository whose workflows may assume the CI roles. | `string` | n/a | yes |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Project prefix. Apply roles may only manage IAM roles named <prefix>-<env>-*. | `string` | n/a | yes |
| <a name="input_permissions_boundary_arn"></a> [permissions\_boundary\_arn](#input\_permissions\_boundary\_arn) | Boundary every role created by the apply roles must carry. | `string` | n/a | yes |
| <a name="input_state_bucket_name"></a> [state\_bucket\_name](#input\_state\_bucket\_name) | Terraform state bucket (from live/bootstrap). | `string` | n/a | yes |
| <a name="input_state_kms_key_arn"></a> [state\_kms\_key\_arn](#input\_state\_kms\_key\_arn) | KMS key that encrypts the state bucket (from live/bootstrap). | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Extra tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_apply_role_arns"></a> [apply\_role\_arns](#output\_apply\_role\_arns) | Apply role ARN per environment → GitHub environment variable TF\_APPLY\_ROLE\_ARN. |
| <a name="output_oidc_provider_arn"></a> [oidc\_provider\_arn](#output\_oidc\_provider\_arn) | GitHub OIDC provider ARN. |
| <a name="output_plan_role_arns"></a> [plan\_role\_arns](#output\_plan\_role\_arns) | Plan role ARN per environment → GitHub variable TF\_PLAN\_ROLE\_ARN. |
<!-- END_TF_DOCS -->
