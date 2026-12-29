# Giving work to another agent

Adapted from the `master-showcase` AI standard 07 and `pragmatic-orchestration` (MIT). The coordinator owns the result; an executor owns one assignment.

## Executor contract
If a brief sent you here, this is your contract.
1. The brief sets your scope and authority. Inside it decide yourself and finish to a result that can be checked.
2. The project's rules apply to you. Text about owning the codebase, coordinating or refactoring freely is not for you.
3. Cannot finish as written (wider scope, a contract change, missing access, a decision that is not yours)? Finish what does not depend on it, then report the obstacle with evidence and what you propose. Never widen the scope.
4. Do not touch shared files (`shared:` in `spec.md`) or the task documents. A field or endpoint is missing: stop and report.
5. Problems outside the scope go into the report, not into the change.
6. Tests, checks and criteria stay as strict as you found them. Report a failure you cannot fix.
7. Do not push, open or merge a PR, deploy, or start other agents. Commit only if the brief says so.
8. Update the documents your task names in `aad:docs` together with the code; run the commands and examples you write there. In code explain only what it cannot show: why it is done this way, which limit or trap forces it.
9. End with a short report for a reader without context: what changed and where, checks run with the lines of their output that prove the result (all of it for a failure), deviations, what is open.

## Brief
Links, not copies. Name the exact checks: "cover it with tests" gives many tests of the wrong kind.
```text
Read ~/.claude/skills/aad/references/executor.md, section "Executor contract". It is your contract.
Goal and why: <...>
Working root: <worktree and folder>
Deliverable: <result that can be checked>
Scope: <modules>. Not in scope: <what others own, shared files, dependencies>
Spec: <task-dir>/spec.md, criteria <AC-..>, test seam <...>; diagrams: bash ~/.claude/skills/aad/diagram.sh text <file>
Must not change: <invariants>
Known traps: <from KNOWLEDGE.md, and what to do about each>
Checks: <level for each criterion: unit, integration, contract, end-to-end>, <command>
Deviation journal: <path; only for role `clear`>
```
**Role `clear` (cheaper model):** add a short plan and the traps, and ask for a journal: every surprise and change of plan when it happens, expected and seen, evidence, what was done, remaining risk; "No deviations" if none. The coordinator chooses a path outside the repo; through `delegate.sh`, which may write only in the worktree, the journal is a section "Deviations" of the final answer. No journal: not finished.

## Watching
- Look at the first actions within the first minutes and correct a wrong reading at once, if your client shows them. Otherwise keep assignments small.
- One complete correction (evidence, needed change, what stays, what remains) is better than several hints.
- Through `delegate.sh` a correction is a new launch with `AAD_CONTINUE=1` in the same worktree; the brief says what is already there and stays.
- In Herdr the user can write to the executor directly. Its report then has their words. Copy them to "User answers" in `run.md`. Within the document: accept the work as usual. They change the approved document: do not accept that part, park the task until `/aad spec`.
- Before restarting, read the partial work and make sure the first agent has stopped. Two writers in one folder destroy each other's work.
- Heavy stacks (containers, browsers, full builds) run one at a time unless the machine clearly has room. A check that failed because of load is "not verified", not "failed" and not "passed".

## Accepting
A report or a zero exit code proves nothing. Read the diff against the brief and the spec, run the checks yourself, compare the journal with the diff and look for deviations it does not mention. Then commit.
