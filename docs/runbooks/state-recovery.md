# State recovery

The state bucket is versioned, so every write is recoverable.

## Roll back to a previous state version
```bash
B=mlp-tfstate-<account_id>; K=prod/terraform.tfstate
aws s3api list-object-versions --bucket $B --prefix $K \
  --query 'Versions[].[VersionId,LastModified,Size]' --output table
aws s3api get-object --bucket $B --key $K --version-id <good-version> good.tfstate
terraform -chdir=live/prod state push ../../good.tfstate   # refuses if lineage/serial mismatch
terraform -chdir=live/prod plan                            # must show the expected diff only
```
Take the lock first (announce in the channel and pause `deploy`) so nothing writes in between.

## A resource exists but isn't in state (apply died midway)
Prefer an `import` block in code, reviewed in a PR:
```hcl
import {
  to = module.platform.module.ml.aws_iam_role.training["fraud"]
  id = "mlp-prod-fraud-training"
}
```

## A resource is in state but was deleted in AWS
`terraform plan` shows it as to-be-created. Apply recreates it. For data stores, restore the data
first (S3 versioning, or Secrets Manager's recovery window).
