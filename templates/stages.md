# Stages: {{ID}}

mode: Standard
flow: {{new | existing | bugfix | refactor | hotfix | spike}}
profile: {{file name from profiles/ without .md, or none; profile.sh tells it}}
ui: {{yes | no}}
research: {{project | task | none: reason}}
advisers: {{codex, agy, opencode: who may see the code, without the leading agent; or none: reason}}
diagrams: excalidraw
confirmed: {{the user's words, date}}
question: {{spike: the question and the time limit; otherwise -}}
docs-due: {{hotfix: YYYY-MM-DD, at most one day away; otherwise -}}

Status: `pending`, `done` or `skipped`. `skipped` needs the user's words and a date YYYY-MM-DD.

| Stage | Status | File | Skipping approved by the user (their words, date) |
|---|---|---|---|
| 01 | pending | stages.md | |
| 02 | pending | context.md | |
| 03 | pending | event-storming.md | |
| 04 | pending | domain.md | |
| 05 | pending | decisions.md | |
| 06 | pending | behaviour.md | |
| 07 | pending | ui.md | |
| 08 | pending | design.md | |
| 09 | pending | spec.md | |
| 10 | pending | readiness.md | |
