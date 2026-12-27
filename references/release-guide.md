# Stage 3: release

The user is present. Start only when they ask. An accepted branch is not permission to release.

0. `bash $AAD/guard.sh status <task-dir>` says `off`; otherwise the run was not finished: find out why first.
1. `bash $AAD/check.sh release <task-dir>` passes: the user accepted the result, security findings are closed, `spec.md` has a release plan. Fast has no plan in `spec.md` (a `hotfix` always has one): agree on where, how, the smoke check and the rollback command with the user now, and write them in `release.md` before releasing.
2. Release exactly the accepted commit. If the branch moved, go back to verification and acceptance.
3. Follow the plan in `spec.md` (`aad:release`). A profile may own these steps or forbid some: follow its "Release".
4. **Before:** record the version running now, check configuration and migrations, confirm a backup when data changes.
5. **Rehearse the rollback** outside production: deploy the new version, roll back, run the smoke check on the old one, deploy again. No such environment: tell the user the rollback is untested and let them decide. `hotfix`: the user may skip the rehearsal; write their words in `release.md`.
6. **Production:** say in one message what will change, where, and how to undo it. Wait for an explicit yes given now, not an earlier approval.
7. **After:** run the smoke check on the real address, look at logs and errors for the period named in the plan. A failed check means roll back first, investigate second.
8. Write `<task-dir>/release.md`: version before and after, time, commands, smoke check output, rollback rehearsal, decision. Never write secrets.
9. **Remove the run's worktrees**, only those listed in `run.md`, after the branch is merged and the smoke check passed. For each: stop the services it started, check that `git status --porcelain` is empty and its commits are in the merged branch, then `git worktree remove <path>`. Never `--force`: if there are uncommitted or unmerged changes, leave it and tell the user. Keep the branch unless the user asks to delete it.

Then go on with what `next.sh` names: `learn`, after a `hotfix` first `close` (name the date in `docs-due:`).
