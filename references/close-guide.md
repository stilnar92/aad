# /aad close: spike and hotfix

With the user. Other flows end with `release`, `learn` and `archive`.

## Spike
1. Finish `research.md`. Fill its header: `outcome:` `do`, `dont` or `change` (the task must change); `confirmed:` the user's words about the decision and the date.
2. Save the decision, the rejected options and the numbers as a row in `tasks/KNOWLEDGE.md`, and put its id in `knowledge:`.
3. `bash $AAD/check.sh close <task-dir>` passes.
4. `dont` is a full result: say so and stop; offer `/aad archive`. For `do` or `change` offer to go on in the same directory: repeat stage 01 with the real flow and mode, add the rows of `templates/stages.md`, keep `research.md` and `context.md`. Prototype code is not carried over.

## Hotfix
Due by `docs-due:` in `stages.md`, after the release. Until then `check.sh` shows a warning in every task beside it.
1. Copy `templates/postmortem.md`. The approved files stay as they were: what turned out differently goes here.
2. **Prove the cause** if `diagnosis.md` says `unknown`, with the rules of `stages/03-diagnosis.md`.
3. **Regression test**: seen failing without the fix and passing with it. Critical: also break the code by hand, if `report.md` says this was put off.
4. **Merge back**: the hotfix started from production, so check that the main branch has it. `merged: <commit> -> <branch>`; ask before merging or pushing. `none: <reason>` only if the main branch does not need it.
5. **Permanent fix**: is the quick fix enough? If not, propose a `bugfix` task; do not start it unasked.
6. Show the user the result. After their OK write `closed:` with their words and the date; `bash $AAD/check.sh close <task-dir>` passes.
7. Go on with `learn`, then offer `archive` (`next.sh`).
