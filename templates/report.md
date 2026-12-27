# Report: {{ID}}

**Result:** {{done | partly done | stopped}}
**Version:** {{branch, commit}} · **Stopped at:** {{finish from spec.md}}
**Needed from you:** {{one action or "nothing"}}

accepted:
<!-- Filled in after acceptance: commit, the user's words, date -->
released:
<!-- Empty if release.md exists. Otherwise: "not needed", the user's words, date -->
learned:
<!-- After /aad learn: date; or "not needed", the user's words, date -->

## What changed for the user
{{...}}

## Criteria
| ID | Result | Evidence (command, output, screenshot) |
|---|---|---|

## Decisions made without you
| Decision | Why | How to undo |
|---|---|---|

## Postponed
| What | Why | What is needed to continue |
|---|---|---|

## Review
| Who | Commit | Result | Confirmed / disproved / disputed |
|---|---|---|---|

## Comparison with the mockups
{{screen | difference | fixed or why it stays; or "no screens"}}

## Security
{{Critical: outcome from security.md, open findings; otherwise "not required"}}

## Testing the tests
<!-- aad:mutation -->
{{Critical: how the code was broken, how many breaks were caught, which survived and why; otherwise "not required"}}

## Lessons
<!-- aad:lessons -->
| What was missed | Why | How to close it: test, rule, /aad, nothing | Done or proposed |
|---|---|---|---|
| {{... or "nothing was missed"}} | {{...}} | {{...}} | {{...}} |

## New knowledge
<!-- aad:knowledge -->
{{K-012, K-013 added to KNOWLEDGE.md; or "nothing new: reason"}}

## Documentation
<!-- aad:docs -->
{{which documents were updated and how they were checked; or "none: reason"}}

## If this is a mistake
Undo: {{easy, a rollback is enough | hard: data, external actions, a published contract}}. What may break: {{...}}

## Not checked, and risks
{{...}}

## How to accept
{{3-5 steps: run it, look at it, where the main logic is, how to roll back}}
