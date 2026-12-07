# 0008 — End-to-end tests against a local AWS emulator (Floci)

**Status:** Accepted

## Context
Mocked unit tests (`terraform test` with `mock_provider`) prove module logic, but
not that the real provider, the real S3 backend and the real API sequence work
together. A dedicated AWS sandbox for every PR costs money and needs credentials in CI.

## Decision
`scripts/e2e.sh` deploys the **unchanged** stacks to [Floci](https://github.com/floci-io/floci), an
open-source AWS emulator, as a CI service container. It then asserts security properties through
the AWS APIs, checks idempotency, runs the policy pack on real plans, and proves that a prod-destroying
plan is rejected. Floci is selected purely through environment variables (`AWS_ENDPOINT_URL`, …),
so **no emulator-specific code exists in the Terraform**.

## Consequences
* \+ Every PR gets a full deploy test in minutes, free, with no cloud credentials.
* − An emulator is not AWS: IAM policies are stored but not enforced, and EKS GPU nodes, SageMaker
  endpoints and Bedrock agents are behind flags and covered by unit tests only.
* − Emulator quirks can appear, e.g. the AWS provider waits about 55s for S3 lifecycle configurations to settle.

## Alternatives
* **LocalStack:** the community edition now requires an auth token.
* **Terratest against a sandbox account:** highest fidelity; a good addition for nightly runs (roadmap).
