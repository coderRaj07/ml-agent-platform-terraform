# 0001 — S3 remote state with native S3 locking

**Status:** Accepted

## Context
State must be shared by engineers and CI, encrypted (it can contain sensitive
attributes), recoverable after a bad write, and locked so two applies never run
at once. Historically the S3 backend needed a DynamoDB table for locking.

## Decision
Store all state in one S3 bucket created by `live/bootstrap`: SSE-KMS with a dedicated key,
versioning on, public access blocked, TLS-only bucket policy. Each stack uses its own key
(`<stack>/terraform.tfstate`). Lock with `use_lockfile = true` (Terraform ≥ 1.10), which writes a
`.tflock` object using S3 conditional writes.

## Consequences
* \+ One fewer resource and service to secure, pay for and grant IAM on (no DynamoDB table).
* \+ Lock files sit next to state, so IAM can scope "may lock env X" to `env/*.tflock` (see `modules/github-oidc-ci`).
* \+ Versioning gives point-in-time state recovery ([runbook](../runbooks/state-recovery.md)).
* − Requires Terraform ≥ 1.10 everywhere (pinned in `.terraform-version` and `required_version`).
* − Bootstrap state starts local (chicken-and-egg); it is migrated into the bucket afterwards.

## Alternatives
* **S3 + DynamoDB locking:** works, but DynamoDB locking is deprecated in the S3 backend and adds a resource.
* **HCP Terraform:** managed state, runs and policy, but adds a vendor and cost, and hides the mechanics this project demonstrates.
