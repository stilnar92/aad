# Run: {{ID}}

- State: {{in progress | paused: why | finished}}
- Coordinator now: {{provider, session}}
- Branch, worktree: {{...}}
- Base and last checked commit: {{...}}
- Next step: {{...}}
- Usage: {{launches of agents and reviewers, time; the limit from spec.md; tokens: output of usage.sh sum}}

## Preparation
{{checks, environment, reviewers}}

## Agents
| Agent | Herdr terminal or - | Worktree or folder | Task | State (working / handed in / stopped) | Last check |
|---|---|---|---|---|---|

## Tasks
| ID | Status (pending / working / done / parked) | Who did it (agent, role, model) | Commit | Evidence or reason |
|---|---|---|---|---|

## Decisions without the user
| Decision | Why | What was rejected and why | How to undo |
|---|---|---|---|

## User answers
What the user wrote to an executor in its Herdr terminal.

| Task | Their words, time | Does it change the document (yes: the task is parked until /aad spec) |
|---|---|---|

## External actions
Push, PR, merge, deploy, a write to another system. The row appears **before** the action, the result is added after a check.

| Action and target | Status (started / done / unclear) | Evidence (sha, link, response) |
|---|---|---|

## Problems
{{...}}
