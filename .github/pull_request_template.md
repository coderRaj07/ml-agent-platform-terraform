## What & why
<!-- One or two sentences. Link the ticket. -->

## Plan review (read the plan comments below, not just the diff)
- [ ] I read the `terraform plan` for every affected environment
- [ ] No unexpected **replace** (`-/+`) or **destroy** actions
- [ ] Policy gate passes; any **WARN** (IAM changes, non-prod data-store deletes) is explained here
- [ ] Cost impact considered (new GPU capacity, endpoints, storage classes)

## Onboarding a team / agent?
- [ ] Added to `terraform.tfvars` in dev first; staging/prod in follow-up PRs
- [ ] `cost_center` set to a real cost center

## Authored with an AI coding agent?
- [ ] A human reviewed every line and the plan (the agent cannot apply — see README › Security model)
