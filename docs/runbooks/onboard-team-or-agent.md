# Onboard an ML team or an AI agent

Self-service, by pull request. No ticket to the platform team needed.

## ML team
Add an entry to `live/dev/terraform.tfvars`:
```hcl
teams = {
  # ...existing teams...
  fraud = {
    cost_center = "cc-1003-fraud"
    gpu         = { instance_type = "g5.xlarge", max_nodes = 2 } # optional
  }
}
```
Open the PR. The plan comment shows exactly what is created: a training role scoped to
`datasets/fraud/*` and `models/fraud/*`, with the boundary attached and tagged with the team's
cost center. Once merged and verified in dev, repeat for staging and prod in follow-up PRs.

Limits enforced automatically: team name format, ≤ 8 GPU nodes, no p4/p5 families without an exception.

## AI agent
```hcl
agents = {
  sales-assistant = {
    cost_center      = "cc-2002-sales"
    foundation_model = "anthropic.claude-3-5-haiku-20241022-v1:0"
    instruction      = "Help sales reps find product facts in the approved docs; never quote prices."
  }
}
```
After apply, **set the secret value out-of-band** (it is never in Terraform):
```bash
aws secretsmanager put-secret-value \
  --secret-id mlp-<env>/agents/sales-assistant/api-keys \
  --secret-string file://api-keys.json
```
Upload the agent's documents to `s3://mlp-<env>-agent-docs-<account>/sales-assistant/`.
