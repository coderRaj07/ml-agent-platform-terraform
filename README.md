# Guardrailed ML & AI-Agent Platform on AWS (Terraform)

[![Interactive guide](https://img.shields.io/badge/%F0%9F%93%98_Learn_Terraform-interactive_guide-4f46e5?style=for-the-badge)](https://coderraj07.github.io/ml-agent-platform-terraform/)
[![CI](https://github.com/coderRaj07/ml-agent-platform-terraform/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/coderRaj07/ml-agent-platform-terraform/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Self-service infrastructure for ML teams and production AI agents. Teams onboard **by pull request**.
Every change passes **seven layers of automated guardrails**, so it is safe to accept infrastructure PRs
from anyone, including AI coding agents.

> **New to Terraform?** Start with the **[interactive guide](https://coderraj07.github.io/ml-agent-platform-terraform/)**. It teaches Terraform from zero using this project: 16 short chapters, playgrounds and a quiz.

```
make up && make e2e      # deploy the whole platform to a local AWS emulator and verify it — free, no AWS account
```

**Stack:** Terraform 1.17 · AWS (S3, KMS, IAM, Secrets Manager, CloudWatch Logs, EKS, SageMaker, Bedrock) ·
GitHub Actions + OIDC · OPA/Conftest · `terraform test` · tflint · trivy · Floci (AWS emulator)

---

## Contents
1. [Problem statement](#1-problem-statement)
2. [Requirements](#2-requirements)
3. [Solution overview](#3-solution-overview)
4. [Architecture](#4-architecture)
5. [How each requirement is met](#5-how-each-requirement-is-met)
6. [Quick start (local, free)](#6-quick-start-local-free)
7. [Self-service: onboarding a team or an agent](#7-self-service-onboarding-a-team-or-an-agent)
8. [Testing strategy](#8-testing-strategy)
9. [CI/CD](#9-cicd)
10. [Security model](#10-security-model)
11. [Cost controls](#11-cost-controls)
12. [Operations](#12-operations)
13. [Design decisions](#13-design-decisions)
14. [Limitations and roadmap](#14-limitations-and-roadmap)
15. [Repository layout](#15-repository-layout)

---

## 1. Problem statement

> *Scenario (fictional):* **Acme Media** is a digital media company. Its recommendation and search
> teams train and serve ML models on AWS, and the customer-experience team runs an LLM-based support
> agent in production. All of it was built by hand in the AWS console.

The symptoms:

| # | Pain point | Consequence |
|---|---|---|
| 1 | **Click-ops infrastructure**, no source of truth | Nobody knows who changed what; staging doesn't match prod; rebuilding an environment depends on one engineer's memory |
| 2 | **Onboarding a new ML team is a ticket**, worked by hand | Days of waiting. To move faster, teams share one over-permissioned role, so **any team can read any other team's data** |
| 3 | **Security findings keep recurring** | Unencrypted buckets, a near-miss public bucket, long-lived AWS access keys stored in CI secrets |
| 4 | **GPU spend is unbounded and unattributable** | A forgotten GPU cluster runs all weekend; resources carry no cost-center tags, so finance can't charge teams back |
| 5 | **AI agents went to production without platform support** | The support bot's third-party API keys sit in environment variables; its role can read far more than its own documents |
| 6 | **AI coding assistants now open infrastructure PRs** | PR volume is up. Safety can't depend on a reviewer spotting the one dangerous line in a 400-line diff |

**The ask:** a platform where teams get compliant ML and agent infrastructure in minutes, by PR. Its
guardrails must be enforced by machines, not by reviewer vigilance, so the platform team can safely
say yes to changes from anyone, human or AI.

## 2. Requirements

**Functional**
- F1. Three environments (dev, staging, prod) that are structurally identical and differ only in configuration.
- F2. Self-service onboarding of an ML team: isolated storage prefixes, a training role, optional GPU capacity, optional inference endpoint.
- F3. Self-service onboarding of an AI agent: document store, secret, logs, least-privilege role, optional Bedrock agent.
- F4. Every change is planned on a PR, reviewed, and applied only after merge, with human approval for staging and prod.

**Non-functional**
- N1. **Security:** encryption at rest with customer-managed keys; TLS-only; least privilege; no long-lived credentials; a team or agent can never escalate privileges.
- N2. **Governance:** organizational rules (encryption, tagging, GPU caps, "never destroy prod data") enforced automatically on every plan.
- N3. **Cost:** every resource attributable to a cost center; GPU capacity capped and scale-to-zero; storage lifecycle tiering.
- N4. **Reliability:** shared, locked, encrypted, versioned state; recoverable from a bad apply.
- N5. **Operability:** drift between code and reality detected daily; runbooks for common incidents.
- N6. **Testability:** the whole platform testable on every PR **without an AWS account or cloud cost**.

**Out of scope:** application and model code, the EKS cluster and VPC (assumed to exist), AWS Organizations setup.

## 3. Solution overview

- **Terraform modules** encode the secure patterns once: `s3-secure-bucket`, `kms-key`, `ml-platform`,
  `agent-platform`, `workload-boundary`, `github-oidc-ci`, composed per environment by `platform`.
- **Onboarding is data, not code.** A team or agent is one entry in a map in `terraform.tfvars`.
  `for_each` turns it into isolated, tagged, bounded resources.
- **Seven guardrail layers** catch problems as early and as cheaply as possible (below).
- **Keyless CI:** GitHub Actions uses OIDC. Plan roles are read-only; apply roles only work from an
  approved GitHub Environment, and can only create IAM roles that carry the permissions boundary.
- **Everything is testable locally:** offline unit tests with mocked providers, and a full end-to-end
  deploy to [Floci](https://github.com/floci-io/floci), an open-source AWS emulator, with **zero
  emulator-specific code** in the Terraform.

### Defense in depth: the seven guardrail layers

| # | Layer | Tool | Runs | Catches |
|---|---|---|---|---|
| 1 | Input validation | `variable` `validation` blocks | every plan | bad team names, >8 GPU nodes, p4/p5 GPUs, short agent instructions |
| 2 | Module unit tests | `terraform test` + `mock_provider` | PR (offline) | a module that stops encrypting, scoping or bounding |
| 3 | Static analysis | tflint (+AWS ruleset), trivy | PR (offline) | invalid instance types, misconfigurations, unused code |
| 4 | **Policy on the plan** | OPA / Conftest on plan JSON | every plan, again before apply | public or unencrypted storage, unbounded roles, wildcard IAM, missing tags, **destroying prod data** |
| 5 | Human review | PR plan comment + CODEOWNERS | PR | intent: does this change make sense? |
| 6 | Deployment approval | GitHub Environments + OIDC `sub` pinning | staging, prod | unapproved applies |
| 7 | Runtime ceiling | IAM permissions boundary | always, in AWS | privilege escalation, even through a role CI created |

## 4. Architecture

### Stacks and what they own

```mermaid
flowchart TB
  subgraph admin["Admin-applied (break-glass)"]
    boot["live/bootstrap<br/>state bucket + KMS key"]
    glob["live/global<br/>workload permissions boundary<br/>GitHub OIDC + plan/apply roles per env"]
  end

  subgraph ci["Applied by CI after merge + approval"]
    dev["live/dev"] --> plat
    stg["live/staging"] --> plat
    prd["live/prod"] --> plat
    plat["modules/platform<br/>(composition)"]
  end

  plat --> kms["kms-key<br/>CMK, rotation on"]
  plat --> logs["S3 access-logs bucket<br/>(staging/prod)"]
  plat --> ml["ml-platform"]
  plat --> ag["agent-platform"]

  ml --> ds[("datasets bucket<br/>one prefix per team")]
  ml --> mo[("models bucket<br/>one prefix per team")]
  ml --> tr["training role per team<br/>own prefixes only"]
  ml -.->|enable_gpu_training| gpu["GPU node group per team<br/>min 0, capped max, Spot"]
  ml -.->|enable_serving| ep["SageMaker endpoint per team"]

  ag --> docs[("agent-docs bucket<br/>one prefix per agent")]
  ag --> sec["secret per agent<br/>(value set out-of-band)"]
  ag --> lg["log group per agent<br/>KMS, retention"]
  ag --> ar["agent role<br/>one model, own docs/secret/logs"]
  ag -.->|enable_bedrock| br["Bedrock agent"]

  boot -.->|state for all stacks| ci
  glob -.->|boundary ARN, looked up by name| plat
```

Every role created under `ml-platform` and `agent-platform` carries the boundary from `live/global`.
Every bucket comes from `s3-secure-bucket` and is encrypted with the environment's KMS key.

### Delivery flow

```mermaid
flowchart LR
  pr["PR opened<br/>(human or AI agent)"] --> ci["ci.yml<br/>fmt · validate · tflint · trivy<br/>terraform test · policy tests<br/>e2e on Floci"]
  pr --> plan["deploy.yml: plan ×3 envs<br/>OIDC → tf-plan role (read-only)"]
  plan --> gate{"policy gate<br/>conftest on plan JSON"}
  gate -->|deny| blocked["❌ PR blocked"]
  gate -->|pass| comment["plan + policy posted<br/>as PR comment"]
  comment --> review["CODEOWNERS review"] --> merge["merge to main"]
  merge --> d["apply dev"] --> s["⏸ approval → apply staging"] --> p["⏸ approval → apply prod"]
  nightly["⏰ drift.yml nightly<br/>plan -detailed-exitcode"] --> issue["drift issue opened/closed"]
```

Each apply job re-plans and re-runs the policy gate on the merged code before applying.

## 5. How each requirement is met

| Req | How | Where |
|---|---|---|
| F1 | Each `live/<env>` calls only the `platform` composition module; envs differ in `terraform.tfvars` | [`modules/platform`](modules/platform), [ADR 0002](docs/adr/0002-directory-per-environment.md) |
| F2 | `teams` map → `for_each` → prefix-scoped training role, capped GPU pool, endpoint | [`modules/ml-platform`](modules/ml-platform) |
| F3 | `agents` map → docs prefix, KMS secret, KMS log group, single-model role, Bedrock agent | [`modules/agent-platform`](modules/agent-platform) |
| F4 | PR plan + policy gate + comment; sequential applies behind GitHub Environments | [`.github/workflows`](.github/workflows) |
| N1 | CMK per env (rotation on); TLS-only bucket policies; OIDC (no keys); permissions boundary; apply role can only create bounded roles | [`kms-key`](modules/kms-key), [`s3-secure-bucket`](modules/s3-secure-bucket), [`workload-boundary`](modules/workload-boundary), [`github-oidc-ci`](modules/github-oidc-ci) |
| N2 | 13 deny rules + 2 warnings (Rego) on every plan, with 23 unit tests | [`policy/`](policy) |
| N3 | `cost_center` required on every resource (default tags + per team/agent); GPU min 0, capped, Spot by default; Glacier IR tiering; multipart cleanup; log retention | [§11](#11-cost-controls) |
| N4 | S3 backend, native locking, SSE-KMS, versioned state; recovery runbook | [ADR 0001](docs/adr/0001-s3-backend-native-locking.md), [runbook](docs/runbooks/state-recovery.md) |
| N5 | Nightly drift workflow opens and closes issues; 6 runbooks | [`drift.yml`](.github/workflows/drift.yml), [`docs/runbooks`](docs/runbooks) |
| N6 | `terraform test` with mock providers (offline) + full e2e on Floci in CI | [§8](#8-testing-strategy) |

## 6. Quick start (local, free)

**Prerequisites:** Terraform ≥ 1.10, Docker, AWS CLI v2. No AWS account needed.

```bash
git clone https://github.com/coderRaj07/ml-agent-platform-terraform && cd ml-agent-platform-terraform

make check     # all offline gates: fmt, validate, tflint, trivy, terraform test, policy tests, docs
make up        # start Floci (AWS emulator) on localhost:4566
make e2e       # deploy bootstrap → global → dev → prod, assert, re-plan, policy, guardrail, teardown
make down
```

Explore by hand:

```bash
make up && source scripts/floci-env.sh       # points Terraform + AWS CLI at the emulator
make bootstrap                               # state bucket + KMS key
make init STACK=global && make plan STACK=global && make apply STACK=global
make init STACK=dev    && make policy STACK=dev && make apply STACK=dev

aws s3api get-bucket-encryption --bucket mlp-dev-datasets-000000000000
aws iam get-role --role-name mlp-dev-search-training --query Role.PermissionsBoundary
```

`make help` lists every target. **Against real AWS:** don't source `floci-env.sh`. Use your normal
credentials and put your account ID in `live/backend.hcl`. Setup steps are in the
[bootstrap runbook](docs/runbooks/bootstrap-new-account.md).

## 7. Self-service: onboarding a team or an agent

A new ML team is one PR changing one file:

```hcl
# live/dev/terraform.tfvars
teams = {
  recommendations = { cost_center = "cc-1001-recsys", gpu = { instance_type = "g5.2xlarge", max_nodes = 2 } }
  search          = { cost_center = "cc-1002-search" }
  fraud           = { cost_center = "cc-1003-fraud" }      # ← new
}
```

What the platform derives from that line:

- `mlp-dev-fraud-training` role: read `datasets/fraud/*`, read/write `models/fraud/*`, decrypt with the platform key. **Nothing else**, capped by the boundary.
- `team = fraud` and `cost_center = cc-1003-fraud` tags for chargeback.
- A GPU pool only if requested, within the caps.

The PR shows the plan and policy results for every environment. Agents work the same way through the
`agents` map ([runbook](docs/runbooks/onboard-team-or-agent.md)).

## 8. Testing strategy

| Layer | What | Count | Needs | Runtime (measured locally) |
|---|---|---|---|---|
| Static | `fmt`, `validate` (12 roots/modules), tflint, trivy, docs drift | — | nothing | included in `make check` |
| Unit: modules | `terraform test` with `mock_provider "aws"` | **29 tests** across 5 modules | nothing (offline) | included in `make check` |
| Unit: policy | Rego tests for every rule, pass and fail cases | **23 tests** | nothing | included in `make check` |
| **All offline gates** | `make check` | | Terraform + Docker | **58 s** |
| End-to-end | `make e2e` on Floci: deploy 4 stacks (104 resources), 12 API-level security assertions, idempotency, policy on real plans, prod-destroy guardrail, teardown | **21 checks** | Docker | **213 s** |

What the e2e proves, using the *unchanged* production stacks:
- **Security properties via AWS APIs:** SSE-KMS with Bucket Keys, all public-access blocks on, versioning, TLS-only policy, boundary attached, KMS-encrypted secrets, log retention, cost-center tags, prod access logging, prod apply role trusts only the prod Environment, and **a canary secret value never appears in the state file**.
- **Idempotency:** a second `plan -detailed-exitcode` of every stack is empty.
- **Policy on real plans:** all rules pass on global, dev and prod plans.
- **Guardrail:** a `plan -destroy` of prod is **rejected** by the policy pack.

The policy rules treat values Terraform can't know until apply (`after_unknown`) as "will be set",
so a secret encrypted with a KMS key created in the same plan isn't flagged. Each such rule has a test.

## 9. CI/CD

| Workflow | Trigger | Credentials | Does |
|---|---|---|---|
| [`ci.yml`](.github/workflows/ci.yml) | every PR, push to main | **none** | `make` fmt-check, validate, lint, sec, docs-check, test, policy-test, e2e (Floci service container) |
| [`deploy.yml`](.github/workflows/deploy.yml) | PR touching `live/`, `modules/`, `policy/` | OIDC → `tf-plan` (read-only) | plan dev/staging/prod → policy gate → plan + results upserted as a PR comment |
| [`deploy.yml`](.github/workflows/deploy.yml) → [`_apply.yml`](.github/workflows/_apply.yml) | push to main | OIDC → `tf-apply` (Environment-pinned) | dev → staging (approval) → prod (approval), each re-planning and re-checking policy first |
| [`drift.yml`](.github/workflows/drift.yml) | nightly 06:00 UTC | OIDC → `tf-plan` | `plan -detailed-exitcode`; opens, updates or closes one `drift` issue per environment |

CI calls the **same `make` targets** developers run, and every tool runs from a pinned container
image, so a red check reproduces locally with the same command. Dependabot keeps the provider,
actions and emulator image current. All workflows pass `actionlint`.

**One-time GitHub setup** (repository variables, Environments with required reviewers, branch
protection) is in step 4 of the [bootstrap runbook](docs/runbooks/bootstrap-new-account.md).

## 10. Security model

| Threat | Control |
|---|---|
| Leaked CI credentials | None exist. OIDC issues 1-hour credentials per job ([ADR 0004](docs/adr/0004-keyless-ci-oidc-plan-apply-split.md)) |
| A PR (or AI agent) applies to prod | Plan role is read-only. The apply role's trust policy pins the OIDC `sub` to `environment:prod`, which needs a reviewer's approval |
| CI escalates its own privileges | Apply role: `PowerUserAccess` (no IAM) plus `iam:CreateRole` **only with the boundary** and only for `mlp-<env>-*`; boundary deletion denied ([ADR 0005](docs/adr/0005-permissions-boundary.md)) |
| Over-broad team or agent policy slips through review | Boundary caps every workload role: no IAM, no state access, approved regions only. The policy pack denies wildcard actions |
| Team A reads team B's data | Training roles are scoped to `<bucket>/<team>/*` plus an `s3:prefix` condition. Unit-tested |
| Agent exfiltrates more than it needs | Agent role: one model ARN, its docs prefix, its secret, its log group |
| Data exposure | SSE-KMS with CMK everywhere, all public-access blocks, ACLs disabled, TLS ≥ 1.2 enforced by bucket policy |
| Secrets in code or state | Only secret containers are in Terraform; values are set out-of-band ([ADR 0009](docs/adr/0009-secret-values-outside-terraform.md)) |
| State tampering or loss | Dedicated KMS key, versioning, locking. The boundary denies workloads any access to the state bucket |
| Accidental destruction of prod data | Policy denies any plan that deletes or replaces a prod bucket, key or secret; `force_destroy = false`; 30-day KMS window ([break-glass](docs/runbooks/break-glass.md)) |
| Unnoticed console changes | Nightly drift detection |

## 11. Cost controls

- **Attribution:** provider `default_tags` (`project`, `environment`, `managed_by`, `cost_center`) on
  every resource, overridden per team or agent with their own `cost_center`. The policy pack denies untagged resources.
- **GPU:** node groups scale to **zero** when idle, `max_nodes` is capped (≤ 8, validated and policy-checked),
  Spot by default, and p4/p5 families need an exception. The autoscaler owns `desired_size` (`ignore_changes`).
- **Storage:** datasets move to Glacier Instant Retrieval after N days (still millisecond reads),
  old versions expire, incomplete multipart uploads are aborted after 7 days, S3 Bucket Keys cut KMS requests.
- **Logs:** retention is required on every log group (14 days in dev, 365 in prod).
- **Per-environment sizing:** dev skips access logs and uses short retention.

## 12. Operations

| Situation | Runbook |
|---|---|
| New account / first deploy | [bootstrap-new-account](docs/runbooks/bootstrap-new-account.md) |
| Onboard a team or agent | [onboard-team-or-agent](docs/runbooks/onboard-team-or-agent.md) |
| Drift issue fired | [drift](docs/runbooks/drift.md) |
| `Error acquiring the state lock` | [stuck-state-lock](docs/runbooks/stuck-state-lock.md) |
| Bad state / half-finished apply | [state-recovery](docs/runbooks/state-recovery.md) |
| Legitimately need to destroy prod data | [break-glass](docs/runbooks/break-glass.md) |

## 13. Design decisions

Recorded as [ADRs](docs/adr), each with alternatives and downsides:

| ADR | Decision |
|---|---|
| [0001](docs/adr/0001-s3-backend-native-locking.md) | S3 state with native S3 locking, no DynamoDB |
| [0002](docs/adr/0002-directory-per-environment.md) | Directory per environment + one composition module (not workspaces) |
| [0003](docs/adr/0003-single-account-reference-layout.md) | Single-account reference layout; multi-account is the production target |
| [0004](docs/adr/0004-keyless-ci-oidc-plan-apply-split.md) | Keyless CI via OIDC; separate plan and apply roles |
| [0005](docs/adr/0005-permissions-boundary.md) | Permissions boundary as the IAM ceiling |
| [0006](docs/adr/0006-sse-kms-everywhere.md) | SSE-KMS everywhere, one documented exception |
| [0007](docs/adr/0007-policy-as-code-on-plan-json.md) | OPA/Conftest on plan JSON, not just static scanning |
| [0008](docs/adr/0008-emulator-backed-e2e-tests.md) | E2E against a local AWS emulator |
| [0009](docs/adr/0009-secret-values-outside-terraform.md) | Secret values never in Terraform |

## 14. Limitations and roadmap

Known limitations:
- **Verified on an emulator, not yet on a real AWS account.** Floci stores IAM policies but does not
  *enforce* them, so the boundary and scoping are verified by unit tests and policy checks, not by denied API calls.
- **GPU node groups, SageMaker endpoints and Bedrock agents** need real AWS (an EKS cluster, ECR images,
  model access). They sit behind `enable_*` flags and are covered by unit tests only.
- **Single-account layout** ([ADR 0003](docs/adr/0003-single-account-reference-layout.md)): an apply
  role could technically write another environment's state object. Multi-account removes this.

Roadmap:
- [ ] Multi-account layout (AWS Organizations, one account per environment, SCPs)
- [ ] Nightly Terratest run against a real sandbox account to verify IAM *enforcement*
- [ ] Infracost cost estimate in the PR comment
- [ ] VPC endpoints for S3, KMS, Secrets Manager and Bedrock (no internet path for workloads)
- [ ] Bedrock knowledge base + OpenSearch Serverless vector store per agent

## 15. Repository layout

```
.
├── live/                         # root stacks (one state file each)
│   ├── backend.hcl               #   shared backend settings
│   ├── bootstrap/                #   state bucket + KMS (admin, local state first)
│   ├── global/                   #   boundary + GitHub OIDC CI roles (admin)
│   └── dev/ staging/ prod/       #   thin roots → modules/platform; differ only in terraform.tfvars
├── modules/                      # reusable modules, each with README + tests/*.tftest.hcl
│   ├── platform/                 #   composition: one environment
│   ├── ml-platform/              #   teams → buckets, roles, GPU pools, endpoints
│   ├── agent-platform/           #   agents → docs, secrets, logs, roles, Bedrock
│   ├── s3-secure-bucket/         #   the only way buckets are created
│   ├── kms-key/                  #   CMK with rotation
│   ├── workload-boundary/        #   IAM permissions boundary
│   └── github-oidc-ci/           #   keyless CI roles
├── policy/                       # OPA policy pack + unit tests
├── scripts/                      # e2e.sh, floci-env.sh
├── docs/adr/  docs/runbooks/     # decisions and operations
├── .github/                      # workflows, CODEOWNERS, PR template, dependabot
├── Makefile                      # single interface for developers and CI
└── docker-compose.yml            # Floci AWS emulator
```

## License

[MIT](LICENSE)
