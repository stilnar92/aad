# {{ID}}: {{title}}

mode: {{Fast | Standard | Critical}}
flow: {{as in stages.md}}
base: {{hotfix: the commit now in production; otherwise -}}
finish: {{where the agents stop; what is allowed: push, PR, merge, deploy}}
allow: {{none, or separated by commas: push, pr, merge, deploy, force-push; guard.sh reads this}}
shared: {{shared files that only the coordinator changes: API contract, migrations, glossary, lock file; or none}}
reviewers: {{claude, codex, opencode, agy; everyone from advisers: in stages.md}}
executors: {{who may write code: claude, codex, opencode, agy; the role of each task, for example "hard: T-01, T-02; clear: the rest"}}
external-code: {{who may receive the code and who allowed it, or "not allowed"}}

## Problem, goal, users [Fast]
<!-- aad:problem -->
{{...}}

## Scope: what we do, do not do, do not touch [Fast]
<!-- aad:scope -->
{{...}}

## Context
<!-- aad:context -->
{{the main facts; links to context.md, event-storming.md, domain.md}}

## Behaviour
<!-- aad:behaviour -->
{{rules, states, errors, examples with data; link to behaviour.md}}

## Acceptance criteria [Fast]
<!-- aad:criteria -->
| ID | Behaviour | Exact check | Expected result |
|---|---|---|---|
| AC-01 | {{...}} | {{command or scenario}} | {{...}} |

## Design
<!-- aad:design -->
{{contracts, data, decisions and reasons; link to design.md}}

## Decision rights [Fast]
<!-- aad:rights -->
- Decide alone: {{...}}
- Decide and log: {{...}}
- Forbidden: {{...}}

## Unknowns
<!-- aad:unknowns -->
| ID | Question | Default | What would disprove it | Reversible? |
|---|---|---|---|---|
| U-01 | {{...}} | {{...}} | {{...}} | {{yes / no}} |

## Tasks
<!-- aad:tasks -->
| ID | Result | Modules | After | Criteria | Where the test goes | Check |
|---|---|---|---|---|---|---|
| T-01 | {{...}} | {{api/orders}} | - | AC-01 | {{...}} | {{...}} |

## Environment [Fast]
<!-- aad:environment -->
| ID | Command | Actual result |
|---|---|---|
| E-01 | {{...}} | {{...}} |

Tools, access, test users and names of secrets: `tasks/SETUP.md`

## Documentation
<!-- aad:docs -->
| Document | What must change | Task |
|---|---|---|
| {{README.md; or instead of the table "none: reason"}} | {{...}} | {{T-01}} |

## Release [hotfix: required, with the rollback command]
<!-- aad:release -->
{{where and how we release; command; check after the release (address, expected response); rollback command; how long we watch; or "not released: reason"}}

## Limits and stopping
<!-- aad:limits -->
{{attempts: 3; parallel agents; time; total launches of agents and reviewers; money, if there are paid services; when to stop}}

## Rollback and definition of done
<!-- aad:done -->
{{...}}
