# 0005 — Permissions boundary as the IAM ceiling for every workload role

**Status:** Accepted

## Context
Teams onboard themselves by PR, and their roles get inline policies. A reviewer
can miss an over-broad policy. More dangerously, a CI role that can create IAM
roles can escalate its own privileges: create a role with `AdministratorAccess`,
then assume it.

## Decision
`modules/workload-boundary` defines a permissions boundary. It allows only the services workloads
need and denies all IAM/Organizations/Account actions, any access to the state bucket, and
non-approved regions. Then:

1. Every workload role is created with the boundary (enforced by `terraform test` and by the policy pack).
2. The CI apply role may call `iam:CreateRole` **only** when `iam:PermissionsBoundary` equals this boundary, and only for role names in its own environment's namespace.
3. The apply role is denied `iam:DeleteRolePermissionsBoundary` and any change to policy versions.

## Consequences
* \+ Privilege escalation through CI is closed: every role CI creates is capped by the boundary.
* \+ A mistaken `s3:*` on `*` in a team policy still can't touch the state or IAM.
* − A new AWS service for workloads needs a boundary change in `live/global` (admin-applied). That friction is intended.
