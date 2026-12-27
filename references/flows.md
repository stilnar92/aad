# Flows

There is no default finish line. Ask, then write it in `spec.md` with every external action it allows.

Screens: HTML mockups for `new`, the medium of the existing design otherwise. A profile (`profile.sh`) may set the task source, the medium, the finish line and more; it goes before this table. Release to production always goes through `release-guide.md` with the user present.

| Flow | Extra in stage 1 | Usual finish line |
|---|---|---|
| `new` | Research in mode `project`, stack chosen by the user after it, repo skeleton, test and run commands, CI | Working local project, commits on a branch |
| `existing` | Repo conventions, regressions, compatibility, migrations, base branch | Verified branch, or a PR |
| `bugfix` | Proven cause before approval | Verified branch, or a PR |
| `refactor` | What must stay the same, and how it is observed | Verified branch, or a PR |
| `hotfix` | Production commit, rollback, `docs-due:` | Verified branch or a PR; released at once with the user |
| `spike` | A question and a time limit | A decision, no code |

## Which flow
Take the first line that fits:
1. Users are hurt right now and it cannot wait for the normal path: `hotfix`. First ask whether rolling back the last release fixes it. Yes: do that with the user now, then open a `bugfix`.
2. Something works differently from what was agreed: `bugfix`. The expected behaviour was never agreed: `existing`.
3. The result is an answer, not a change ("can we", "is it worth it", "which one"): `spike`. An unknown inside a task you will do anyway is only `research: task`.
4. Behaviour stays the same (cleanup, upgrade, migration to another library or stack): `refactor`.
5. Otherwise `existing`, or `new` for a new project.

The mode is chosen separately: a payment bug is `bugfix` and Critical. Urgent is not a mode: a hotfix that touches money, auth or data is Critical, stops at an unmerged branch and gets the security review.

**Switching** (with the user, in stage 01: change `flow:`, add or delete rows, repeat what the new flow needs): a bug that cannot be reproduced -> `spike`; a bug that turns out to be a missing decision -> `existing`; a refactoring that needs different behaviour -> split it; a spike with the answer "do it" -> the real flow. A hotfix that grows beyond the smallest fix is no longer a hotfix.

- **The repo has its own agent process** (standards, hooks, setup and check commands, approval marks, spec folder): use its commands and folders instead of adding a second set, and keep its approval marks, which only the user writes. Where the rules differ, the stricter one wins; tell the user in stage 01 what maps to what.
- **Critical** always stops at an unmerged branch, in every flow.
- In a repo shared with a team, ask whether `tasks/<ID>/` may be committed. If not, keep it untracked and never add it to a commit.
- **External reviewers.** Codex sends code to OpenAI, agy to Google, OpenCode to its configured provider. They also get the task documents, `SETUP.md` (addresses, account names, no secret values) and `KNOWLEDGE.md`. Ask once per project, in stage 01, whether that is allowed; write the answer in `KNOWLEDGE.md`, `advisers:` and `external-code:`. Without permission only `claude` reviews.
