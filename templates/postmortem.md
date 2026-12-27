# Postmortem: {{ID}}

cause: {{proven}}
merged: {{commit -> main branch; or none: reason}}
closed: {{the user's words, date YYYY-MM-DD}}

## Timeline
<!-- aad:timeline -->
{{started, noticed, fixed, checked; who was affected and how many}}

## Cause
<!-- aad:cause -->
{{the proven cause with files and lines; if diagnosis.md had another one or none, what changed}}

## Why it was missed
<!-- aad:missed -->
{{which check should have caught it; why it did not; why it was noticed when it was}}

## Regression test
<!-- aad:test -->
{{test file; output: fails without the fix, passes with it}}

## Permanent fix
<!-- aad:fix -->
{{the quick fix stays as it is: why that is enough; or the task for the full fix: ID}}

## Testing the tests
<!-- aad:mutation -->
{{Critical: how the code was broken and what the tests caught, if report.md put it off; otherwise "not required"}}
