# Bootstrap a new AWS account

Done once per account by an administrator with an SSO admin session. Takes about 10 minutes.

1. **State backend**
   ```bash
   make bootstrap                      # creates mlp-tfstate-<account_id> + KMS key
   ```
   Put the `state_bucket` output into `live/backend.hcl` (`bucket = ...`).

2. **Move bootstrap's own state into the bucket** (so it isn't left on a laptop). Add to `live/bootstrap`:
   ```hcl
   terraform {
     backend "s3" {
       key = "bootstrap/terraform.tfstate"
     }
   }
   ```
   ```bash
   terraform -chdir=live/bootstrap init -migrate-state -backend-config=../backend.hcl
   rm live/bootstrap/terraform.tfstate*
   ```

3. **Guardrails and CI roles** (admin-applied, never by CI):
   ```bash
   make init STACK=global && make plan STACK=global && make apply STACK=global
   ```

4. **GitHub configuration** (repository → Settings):
   * Variables: `TF_PLAN_ROLE_ARN_dev`, `TF_PLAN_ROLE_ARN_staging`, `TF_PLAN_ROLE_ARN_prod` ← `plan_role_arns` output.
   * Variable `DEPLOY_ENABLED` = `true`. Until it is set, the `deploy` and `drift` workflows skip instead of failing,
     so forks and fresh clones stay green.
   * Environments `dev`, `staging`, `prod`, each with variable `TF_APPLY_ROLE_ARN` ← `apply_role_arns` output.
   * `staging` and `prod`: **required reviewers**, and deployment branches limited to `main`.
   * Branch protection on `main`: require the `ci` checks and one CODEOWNERS review.

5. Merge any PR touching `live/` and watch `deploy` apply dev → staging → prod.
