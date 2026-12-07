# Architecture Decision Records

Each record captures one significant decision: the context, what was decided,
the alternatives, and the consequences, including the downsides.

| # | Decision | Status |
|---|---|---|
| [0001](0001-s3-backend-native-locking.md) | S3 remote state with native S3 locking (no DynamoDB) | Accepted |
| [0002](0002-directory-per-environment.md) | Directory per environment over one composition module | Accepted |
| [0003](0003-single-account-reference-layout.md) | Single-account reference layout; multi-account is the production target | Accepted |
| [0004](0004-keyless-ci-oidc-plan-apply-split.md) | Keyless CI via GitHub OIDC with separate plan and apply roles | Accepted |
| [0005](0005-permissions-boundary.md) | Permissions boundary as the IAM ceiling for every workload role | Accepted |
| [0006](0006-sse-kms-everywhere.md) | SSE-KMS with a customer-managed key everywhere (one documented exception) | Accepted |
| [0007](0007-policy-as-code-on-plan-json.md) | Policy as code with OPA/Conftest on the plan JSON | Accepted |
| [0008](0008-emulator-backed-e2e-tests.md) | End-to-end tests against a local AWS emulator (Floci) | Accepted |
| [0009](0009-secret-values-outside-terraform.md) | Secret values are never managed by Terraform | Accepted |
