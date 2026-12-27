# Archive: {{ID}}

confirmed: {{the user's words, date YYYY-MM-DD}}
cancelled: {{if the task was cancelled: the user's words, date; otherwise -}}

## Where each file goes
Decision: `move -> <path from the repo root>` (several separated by commas) or `drop: <reason>`. A whole folder: its name with `/` at the end.
<!-- aad:moves -->
| File or folder | Decision | What is moved or what is lost |
|---|---|---|
| {{behaviour.md}} | {{move -> docs/...}} | {{...}} |
| {{mockups/}} | {{drop: the screens are in the code}} | {{...}} |

## Postponed
<!-- aad:postponed -->
{{what report.md left undone and where it is now: a new task, K-..; or "nothing"}}
