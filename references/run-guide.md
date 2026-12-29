# Stage 2: run

The user is away. The approved document speaks for them.

## Preflight (the user may still be here)
1. `bash $AAD/check.sh run <task-dir>` passes, and the words in `approval.txt` really are the user's approval (the script cannot judge that). Otherwise stop.
2. The session can edit files and run commands without prompts. In plan mode, ask the user to switch.
3. Compare the base commit in `approval.txt` with the branch now. If changed files touch the task, re-check the affected facts; if one is no longer true, stop and say so.
4. Read `SETUP.md` and `KNOWLEDGE.md`. Run the check commands from `SETUP.md`, `secret.sh has` for the secrets, and log in as each test role the task needs. Ask for anything missing now, in one list. Run `limits.sh --leader <you>`: who is `out` gets no work, write the reset time in `run.md`. Probe each listed reviewer: `AAD_REVIEW_TIMEOUT=120 review.sh` with the one-line prompt "Reply OK, then the required final line". Report what is unavailable. In Herdr ask the user to confirm the trust question of Claude and Codex for this repository, if they have not yet.
5. **Guard:** `bash $AAD/guard.sh on <task-dir>`, then run `true aad-guard-probe`. It must be refused. In Claude Code a refusal means the hook in `~/.claude/settings.json` works, for subagents too. If the command succeeds, the hook is missing: tell the user that bans are only text in this run. Subagents may take no external action at all, whatever `allow:` says. Other clients have no hook: approved files are read-only and delegates cannot push, the rest is on you. Repeat the probe after every resume. A refusal during the run is an answer, not an obstacle: park, do not rephrase the command.
6. Tell the user they can leave. If the run was started with nobody present, treat anything that needs them as a reason to stop or park, and log it.

## Work
- Create a git worktree and a feature branch. Path: `<repo-parent>/.worktrees/<repo>-<ID>-<what>`, where `<what>` is 2-4 plain words about the change, for example `shop-admin-sh-473-users-filters`; for a parallel agent add its part: `...-api`. The branch uses the same words. The name must tell the user what is inside: never a random or generated name (`herring`, `cusk`), and when a tool creates the worktree, pass it the name. If the project or its profile has its own rule for the location, follow that. Write every path in `run.md`. Leave the main working copy alone. The task directory at its original path is the only source of truth, tracked or not; write `run.md`, `report.md` and `security.md` there. Commit them only if the document says so, and after the reviews: a later commit that changes only files under `tasks/` needs no new review.
- Keep the state in `<task-dir>/run.md` (from `templates/run.md`). Update it after every change of state, including a pause. On resume repeat the preflight, compare the file with git, and continue from the first task that is not done or parked. A parked task becomes `pending` only after a new approval that answers its question. Exception: a task parked only because a service was temporarily down goes back to `pending` once a check shows the service works again; record the check in `run.md`. Missing access, rights or a decision still need the approval.
- **`hotfix`:** the branch starts at `base:` from `approval.txt` (production), not at the current branch. In preflight compare `base:` with what runs in production now; if it moved, stop. Smallest fix, no cleanup. Critical: breaking the code to test the tests may be put off; write "put off to postmortem.md" in `aad:mutation`.
- **`refactor`:** tests that capture current behaviour come first and pass on the **base** commit; then break the code once and see each one fail. They are the exception to "seen failing first". After that nobody edits them: a red one means the change is wrong. Prove every `I-..` on the base and on the final commit. A bug you find is reported, not fixed. A needed change of behaviour is parked.
- **`bugfix`:** the regression test fails for the cause named in `diagnosis.md`, not for another reason. If the evidence disproves that cause, park; do not look for another fix.
- **Baseline first.** In every new worktree run the setup command and then all checks **before** the first change. Red: fix the environment, or record what was already broken in `run.md`; do not build on an unknown state.
- **Order.** Baseline, contract, tracer slice, then parallel tasks. Give the tracer slice to one `hard` agent; Fast and `hotfix`: do it yourself. Shared files are changed only by you; when an executor lacks a field, you change the contract and tell the others.
- **External actions** (push, PR, merge, deploy, a write to another system; only those the document allows): write the row in `run.md` as "started" before the action, "done" with evidence only after checking the real state, "unclear" if the result is unknown. On resume check every "started" and "unclear" at the target first; never repeat the action blindly. Cannot check: leave the row "unclear" and park the task it belongs to; if it belongs to none (a final push), stop there and put it in `report.md` under "Postponed".
- **In Herdr** (`HC_TERMINAL_ID` is set) executors work in terminals the user can see and answer: `references/agents.md`, "Herdr". Write the terminal of each in "Agents" of `run.md`. The user may answer or correct an executor at any moment; that is help, not a reason to wait for them. An answer that changes the approved document parks the task until `/aad spec`. No answer: the task stays parked, the others go on.
- **After context compaction** re-read `SKILL.md`, this file, `run.md` and the spec parts of the current task before the next action. The summary is not the contract.
- Work through unblocked tasks. Give an implementer the goal, the relevant spec parts, its modules, the agreed test seam, the check and the reason; not a step list: use the brief from `references/executor.md`, and watch and accept the work as described there. Use parallel agents only for tasks that own different modules, each in its own worktree. For a small job do it yourself.
- **Keep your own context small.** Every call sends the whole session again, so a long coordinator session costs more than its agents. In Standard and Critical you keep the contract, shared files, acceptance and decisions; the code is written by executors.
  - Send long output (tests, builds, logs) to a file outside the repo and read the summary and the failing part. The full file stays as evidence.
  - A broad search goes to a `scout`, which returns facts with file and line. Open the source yourself for every fact a decision depends on. A few known files: read them yourself, an agent costs more.
  - An executor reports briefly; details stay in files. Still read its whole diff.
  - Independent slow checks may run at the same time if the machine has room; heavy stacks one at a time.
- **Fast** and **`hotfix`** have no task table, limits or (Fast) `design.md`: treat the whole document as one task T-01 that covers every criterion, 3 attempts, no parallel agents. Decisions and defaults are in `decisions.md` (`hotfix`: in `diagnosis.md`).
- Implementers use `mattpocock-skills:tdd`. The seams approved in `design.md` are the user confirmation that skill asks for. Without `design.md` the seams are the public entry points that the approved criteria exercise. Expected values come from the spec, not from the code. A new test must be seen failing first; a bug fix starts with a reproducing test. Acceptance and end-to-end tests are a contract: change the code, not the test.
- Write discoveries to `KNOWLEDGE.md` and `SETUP.md` as they happen (`references/learn-guide.md`), not at the end.
- Any provider in `executors:` may take a task or the whole run: `references/agents.md`. The role of each task (`clear`, `hard`) is in `executors:`; what a role means is in `references/agents.md`, "Roles". After the second failure of a `clear` task give it to `hard`. Reviews are `hard`.
- Run `limits.sh --leader <you>` again before each group of launches. If you yourself are `out` or close to it, stop starting work, commit what is done and hand over or pause (`references/agents.md`, "Switching").
- A task that failed twice: ask one adviser who did not write it (`references/advisers.md`) before the third attempt. If its answer does not settle the cause, `rescue` may be used once (`references/agents.md`).
- Tokens: `review.sh` and `delegate.sh` (with the task directory as its last argument) write them to `usage.tsv`; add each agent of your own client with `bash $AAD/usage.sh note`. Put `bash $AAD/usage.sh sum <task-dir>` into "Usage" of `run.md` when you pause or finish. Count the launches there too. At the limit from `spec.md` stop starting new work, finish the checks of what is done, and report.
- A task is done when its check passes with real output and the work is committed.
- **Suspiciously easy success** (a check passes at once, a command finishes instantly, zero tests ran) may be a silent no-op. Prove that something happened: the number of tests run, the changed output or data, the check failing without the change.

## When the document has no answer
| Situation | Action |
|---|---|
| Reversible and does not change agreed behaviour | Simplest option, log it |
| Irreversible, or changes agreed behaviour (including an irreversible action whose exact target is not defined) | Park the task and everything after it; continue independent ones |
| Unknown with a default | Use the default; if it is disproved, treat as above |
| Document is wrong | Do not edit it. Log the evidence, park what it affects |
| Same problem failed 3 times, or no progress | Park with what was tried |
| Missing access, paid service, forbidden action | Park; do not work around it |

## Verify, review, finish
Before step 1: `bash $AAD/time.sh event <task-dir> review`; it separates development from reviews in the time table.
1. Merge parallel work in the feature branch. Run every criterion and every quality gate from `SETUP.md` on the final commit. UI: a real browser at the widths in `ui.md`; put each built screen beside its mockup, list the differences, fix them or explain them in the report.
   **Critical: test the tests** on the changed code: the mutation tool agreed in `spec.md`, or by hand in a scratch worktree: for every rule about money, rights and limits break the code once (flip the condition, drop the check, change the boundary) and see a test fail. A surviving break is a missing test: add it. Result in `aad:mutation` of `report.md`.
   Check the documents in `aad:docs` against the final code: run their commands and examples. Result in `aad:docs` of `report.md`.
   Regression tests for defects found so far go in now. A test added after the reviews makes a new commit, which needs its own check and review of that diff.
2. Review the final commit with fresh context: Claude with `mattpocock-skills:code-review` (also ask it to check new names against `domain.md`, if there is one), the others with `review.sh` and the code prompt from `references/readiness.md`, with the base commit as the last argument; name the parked tasks in it. (`review.sh claude` is for when that skill or subagents are unavailable.) Reviewers in `review.sh` only read: running the tests stays your job, and the report says so. Then converge:
   - Give every finding one outcome: **fix** (confirmed), **verify** (possible; one targeted check), **accept** (a real limit the task can live with: reason, effect, when to return), **dismiss** (disproved, duplicate, taste), **user** (scope or an expensive decision). Severity and two reviewers agreeing are hints, not proof. "Too expensive to fix" does not make a blocker acceptable.
   - Reproduce a finding before fixing it; a traced code path with concrete input also counts. Fix the whole class of the problem, not one line. Close the rest with a reason. Do not fix nits: a fix costs another round. List them in the report.
   - Separate problems that existed before this change; report them, do not fix them.
   - After fixes re-run the criteria and review only the new diff, once. A review covers one commit: later commits need their own.
   - Unresolved disputes go to the report. If no independent review succeeded, say "not reviewed".
3. **Critical: security review**, not optional. On the final commit, a fresh agent with the security prompt from `references/readiness.md` (through `review.sh`, or replace `@DIFF@`, `@TASK@` and `@COMMIT@` yourself), plus `security-review` if available. Write `security.md` from the template; every `TH-..` gets a result. Fix confirmed problems, then repeat it on the new commit. What stays open is counted in `open:` and blocks release.
   Also run `bash $AAD/security-diff.sh <reviewer> <repo> <base> <commit> <dir outside the repo> <task-dir>` (Cloudflare's diff review) with a reviewer allowed by `external-code:`. Exit 1: blocking findings; 4: only part of the change was read; 3: not performed. Treat its findings like any other: reproduce, then fix.
4. **Before anything leaves the machine:** unless `secrets: none`, run `bash $AAD/secret.sh scan <project>/<env> <repo> <base> <commit>` for local, test and prod. A hit: do not push; remove it from the branch history and tell the user to replace the secret. Then go exactly to the finish line, not further. Critical: stop at the unmerged branch.
5. Write `report.md` from the template, including the lessons (`references/learn-guide.md`). Leave `accepted:` empty: only the user accepts.
6. `bash $AAD/check.sh finish <task-dir> <final commit>` passes, then set the state in `run.md` to "finished", run `bash $AAD/guard.sh off <task-dir>`, and send `PushNotification` with the outcome and the next step from `next.sh`. On a pause: state "paused", then the same command.

## Unparking
The run cannot change the document. The user answers through `/aad spec` on the same task directory: `guard.sh off` if it is still on, update the files, repeat stage 10, approve again. Then `/aad run` continues with the parked tasks.

## Never
- Weaken a criterion, test, lint rule or CI check to get a pass.
- Edit the approved files.
- Push, merge, deploy, delete data, use paid services or touch production unless the document names it.
- Call something verified that was not run.
- Add a fallback, degraded mode or silent workaround the document does not ask for. If the expected path is blocked, use the table above.
