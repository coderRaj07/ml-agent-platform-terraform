# 0004 — Keyless CI via GitHub OIDC with separate plan and apply roles

**Status:** Accepted

## Context
Long-lived AWS access keys in CI secrets are the most common way cloud accounts
get compromised. CI also needs two very different powers: anyone's PR must be
plannable, but only reviewed, merged code may change infrastructure. AI coding
agents now open infrastructure PRs too.

## Decision
GitHub Actions authenticates with OIDC (one-hour credentials, no stored keys). Per environment:

* `<prefix>-<env>-tf-plan`: trusted for `pull_request` and the default branch (drift detection). `ReadOnlyAccess`, plus state read and lock-file write.
* `<prefix>-<env>-tf-apply`: trusted **only** for the GitHub Environment `<env>`, which has required reviewers on staging and prod. `PowerUserAccess`, plus IAM limited to bounded roles in its own namespace (ADR 0005).

## Consequences
* \+ Nothing to rotate or leak; credentials die with the job.
* \+ A PR from anyone (or any agent) gets a plan, never an apply.
* \+ The approval gate is enforced by AWS IAM (the `sub` claim) together with the GitHub Environment's rules (required reviewers, deployments only from `main`). So a PR that edits the workflow to add an apply job still cannot get apply credentials without a reviewer approving that deployment.
* − `live/global` (which defines these roles) must be applied by an administrator. That's by design: CI must not grant itself power.

## Alternatives
* **Static keys in GitHub Secrets:** rejected.
* **One role for plan and apply:** simpler, but a PR could then apply.
