# 0006 — SSE-KMS with a customer-managed key everywhere (one documented exception)

**Status:** Accepted

## Context
The datasets, models, agent documents, secrets and logs may contain customer data.
Encryption must be auditable (who decrypted what, via CloudTrail) and revocable
(disable the key).

## Decision
One customer-managed KMS key per environment (rotation on, 30-day deletion window in prod)
encrypts the S3 buckets (with S3 Bucket Keys for cost), Secrets Manager, CloudWatch Logs,
SageMaker endpoints and Bedrock agents. The policy pack denies any bucket that isn't SSE-KMS.

**Exception:** the S3 server-access-logs bucket uses SSE-S3, because S3 log delivery does not
support SSE-KMS on the target bucket. The policy rule exempts exactly that resource address.

## Consequences
* \+ Every decrypt is an auditable, IAM-controlled API call.
* \+ Bucket Keys cut KMS request volume (and cost) for S3 by up to ~99%.
* − KMS adds a small per-request cost and a dependency. Losing the key means losing the data, hence rotation and the deletion window.
