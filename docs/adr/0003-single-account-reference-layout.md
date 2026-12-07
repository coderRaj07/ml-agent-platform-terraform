# 0003 — Single-account reference layout; multi-account is the production target

**Status:** Accepted (for the reference implementation)

## Context
AWS best practice is one account per environment under AWS Organizations, so the
account boundary isolates blast radius, quotas, billing and IAM. This project
must also be runnable by anyone, locally, for free.

## Decision
The reference layout deploys all environments into **one account**, separated by name prefix
(`mlp-<env>-*`), state key, KMS key and CI roles. Moving to multi-account is a configuration
change, not a redesign: each `live/<env>` gets a provider `assume_role` into its own account, and
`live/global` is applied once per account.

## Consequences
* \+ Runs end-to-end on an emulator and in a single sandbox account.
* − **Known gap:** an environment's apply role has `PowerUserAccess` (which includes `s3:*`), so it
  could technically write another environment's state object. IAM has no condition key to fence
  an S3 key prefix in a Deny statement. In the multi-account target this disappears, because each
  account has its own state bucket.
* − Service quotas (e.g. GPU instance limits) are shared between environments.

## Alternatives
* **Multi-account from day one:** correct for production, but requires AWS Organizations and cannot run locally.
