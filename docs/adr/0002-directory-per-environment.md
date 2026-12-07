# 0002 — Directory per environment over one composition module

**Status:** Accepted

## Context
dev, staging and prod must stay structurally identical (so staging actually
tests prod), but differ in sizing, retention and safety settings. Each needs its
own state, and it must be hard to apply to prod by accident.

## Decision
`live/<env>/` is a thin root (backend key, provider, tfvars) that calls a single
**composition module**, `modules/platform`. Differences between environments live
only in `terraform.tfvars`.

## Consequences
* \+ Structure cannot drift: adding a resource to the platform adds it everywhere.
* \+ Explicit isolation: separate state key, separate CI roles, separate GitHub Environment, separate directory.
* \+ A reviewer sees exactly which environment a PR touches from the paths changed.
* − About 100 lines of near-identical boilerplate per environment root. That's accepted; it is boring on purpose.

## Alternatives
* **Workspaces:** same code with a state per workspace, but the active workspace is invisible state on a laptop. That's a classic way to apply to prod by accident, and it can't give each environment different credentials.
* **One root plus `-var-file` per environment:** less duplication, but the environment choice becomes a command-line flag. A wrong flag means a wrong environment.
* **Terragrunt:** DRY and powerful, but another tool to learn. Plain Terraform keeps the project approachable.
