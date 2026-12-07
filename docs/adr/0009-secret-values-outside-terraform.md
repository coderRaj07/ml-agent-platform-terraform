# 0009 — Secret values are never managed by Terraform

**Status:** Accepted

## Context
Anything Terraform manages is written to state in plain text, including
`aws_secretsmanager_secret_version.secret_string` and resource passwords.

## Decision
Terraform creates the secret **container** (name, KMS key, IAM access). The **value** is set
out-of-band (`aws secretsmanager put-secret-value`, or a rotation Lambda) and is never in code,
tfvars or state.

## Consequences
* \+ State contains no secret values. The e2e suite asserts this.
* \+ Values can be rotated without a Terraform run.
* − Setting the first value is a manual or automated step outside Terraform ([runbook](../runbooks/onboard-team-or-agent.md)).
