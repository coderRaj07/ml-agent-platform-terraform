# 0007 — Policy as code with OPA/Conftest on the plan JSON

**Status:** Accepted

## Context
Static scanners (trivy, tflint) read source code. They can't see what a plan will
actually *do*, such as destroying a production bucket or replacing a KMS key. Review
alone does not scale, and AI-authored changes raise the volume of PRs.

## Decision
Evaluate `terraform show -json tfplan` with OPA/Rego through Conftest, in CI on every plan and
again right before every apply. Rules cover storage exposure, encryption, the IAM boundary, wildcard
actions, tagging, GPU caps, log retention, and **any destroy or replace of a prod data store**.
Values that are unknown until apply are treated as "will be set", via `after_unknown`.
The pack has its own unit tests (`policy/terraform_test.rego`).

## Consequences
* \+ Rules apply to what will *happen*, and are the same for humans and agents.
* \+ Defense in depth: several rules duplicate module input validation on purpose.
* − Rego is another language to maintain. The unit tests make that safe.

## Alternatives
* **Sentinel:** HCP Terraform-only.
* **Static scanning only:** still used (trivy), but blind to plan-time behaviour.
