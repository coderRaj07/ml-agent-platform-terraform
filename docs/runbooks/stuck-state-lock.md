# Stuck state lock

```
Error: Error acquiring the state lock
  Lock Info:
    ID:        3f1c...
    Path:      mlp-tfstate-<acct>/prod/terraform.tfstate
    Operation: OperationTypeApply
    Who:       runner@fv-az123
    Created:   2026-12-07 09:12:44 UTC
```

1. **Is someone actually running?** Check Actions for an in-progress `deploy` or `drift` job on that
   stack, and ask in the team channel. A lock held by a running job is working as intended. Wait.
2. **Is the holder dead?** A CI job that was cancelled or crashed mid-apply can leave the
   `.tflock` object behind. Confirm the job in `Who`/`Created` is finished.
3. **Release it** (only after steps 1 and 2):
   ```bash
   make init STACK=prod
   terraform -chdir=live/prod force-unlock <ID>
   ```
4. **Run a plan right away.** An apply that died halfway may have created resources it didn't
   record. If so, see [state-recovery.md](state-recovery.md) (`terraform import`).

Never delete the `.tflock` object by hand while a job may still be running: two concurrent
applies corrupt state.
