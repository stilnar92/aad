# Project setup: {{name}}

Everything an agent of any provider needs to start. **No secret values here**, only names.
Status in the last column: `ok` (checked with a command) or `missing: T-03` (the task that waits for it).

secrets: {{project name in the Keychain, for example shop; or none}}

## Tools and libraries
<!-- aad:tools -->
| What | Version | How to install | Check command | Status |
|---|---|---|---|---|
| {{node}} | {{22}} | {{...}} | {{node -v}} | {{ok}} |

## Project commands
<!-- aad:commands -->
| Action | Command | Status |
|---|---|---|
| {{install, start, tests, linter, build, test data}} | {{...}} | {{ok}} |

## Services, domains, addresses
<!-- aad:services -->
| What | Environment (local / test / prod) | Address | How to check | Status |
|---|---|---|---|---|
| {{...}} | {{...}} | {{...}} | {{...}} | {{ok}} |

## Servers and access
<!-- aad:access -->
| Where | Environment | How to connect (ssh alias, CLI; no keys) | What the agent may do | Status |
|---|---|---|---|---|
| {{...}} | {{...}} | {{...}} | {{read logs only}} | {{ok}} |

## Test users
<!-- aad:accounts -->
| Role | Environment | Login | Name of the password secret | What they can do | Status |
|---|---|---|---|---|---|
| {{admin}} | {{test}} | {{...}} | {{ADMIN_PASSWORD}} | {{...}} | {{ok}} |

## Secrets
<!-- aad:secrets -->
| Name | Environment | What for | Where to get it | Status |
|---|---|---|---|---|
| {{ADMIN_PASSWORD}} | {{test}} | {{...}} | {{...}} | {{ok}} |

## Where documents go
Filled in at the first `/aad archive`. Paths from the repo root. `behaviour`: one file, how the system works now. `decisions` and `architecture`: a file, a folder or `none`.
<!-- aad:docs-map -->
| What | Where |
|---|---|
| behaviour | - |
| decisions | - |
| architecture | - |
