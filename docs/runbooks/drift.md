# Drift detected

The nightly `drift` workflow opened an issue: reality differs from the code in an environment.

1. **Read the plan in the issue.** Each `~`, `+` or `-` line is something changed outside Terraform.
2. **Find out who and why:** CloudTrail → Event history, filter by resource name. Most drift is a hotfix made in the console during an incident.
3. **Decide:**
   * *The console change was wrong or temporary* → re-apply the code: run `deploy` with `workflow_dispatch`, or merge any PR touching the stack. Terraform reverts the change.
   * *The console change was right* → codify it: open a PR that changes the `.tf`/`.tfvars` to match, until the plan is empty.
   * *Terraform shouldn't own that attribute* (e.g. an autoscaler-managed size) → add it to `lifecycle { ignore_changes = [...] }` with a comment, as done for GPU `desired_size`.
4. The issue closes itself on the next night with no drift.

**Prevent repeats:** console write access in staging and prod should be limited to a break-glass role.
