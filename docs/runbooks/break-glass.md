# Break glass

The policy pack blocks any plan that destroys or replaces a production data store
(S3 bucket, KMS key, secret). Sometimes that is exactly what you need, e.g. retiring a team.

1. **Write it down first:** an issue stating what will be destroyed, why, the data owner's
   approval, and confirmation that the data was exported or is no longer needed.
2. **Two people:** an administrator plus a second reviewer, on a call.
3. **Run it outside CI** with an admin SSO session. CI roles can't bypass the policy gate, by design:
   ```bash
   make init STACK=prod
   terraform -chdir=live/prod plan -out=tfplan      # review together
   terraform -chdir=live/prod apply tfplan
   ```
   Buckets in prod have `force_destroy = false`: empty them deliberately first. KMS keys enter a
   30-day pending-deletion window and can be cancelled with `aws kms cancel-key-deletion`.
4. **Merge the code change** that removed the resource, so code and reality match again.
5. Link the CloudTrail events in the issue and close it.
