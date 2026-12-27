# 10 Readiness gate -> readiness.md, approval.txt

1. `bash $AAD/check.sh stage <task-dir> 09` passes.
2. **Fresh executor.** Start a new `general-purpose` agent with only the repo path, the task directory and the prompt from `references/readiness.md`. Do not tell it your opinion.
3. **Reviewers** listed in `spec.md`, in parallel, same version: `review.sh` with the document prompt. They include every name from `advisers:`. Fast and `hotfix`: the fresh executor and one adviser, or "not performed" and why.
4. Merge findings by root cause and check each against the source. Agreement between agents is not proof. Facts: fix them. Decisions: back to the user, one at a time.
5. Repeat at most once in full. Then show what is still open.
6. Write `readiness.md`: `aad:executor` (questions and answers), `aad:reviews` (every reviewer from `spec.md` by name, result or "not performed" and why, findings and outcome), `aad:verdict` with the line `blocking: <number>`.
   `hotfix`: one round with the fresh executor, no repeat. Critical: also one reviewer, or "not performed" and why.
7. With `blocking: 0`, show the user one page: what will be built, what agents may decide alone, finish line, what leaves the machine, remaining risks. `hotfix`: this page is the second and last OK, so it also says what is proven and what is not, the fix, where the regression test goes, the production commit and the rollback command.
8. After their explicit approval mark stage 10 `done` in `stages.md`, then `bash $AAD/check.sh approve <task-dir> "<their words>"`. It stores hashes of all files and the base commit. Any later edit cancels the approval.

Then tell them how to start: a **new session** (the spec carries the context; in Claude Code `claude --model opus --autocompact 200k`, so that a long run compacts early and stays cheap) **not in plan mode** with permissions that will not stop for prompts, `/aad run <task-dir>` or just "continue", and stay until preflight is finished. A small task may start right here: ask, and begin when they say so.
