# Diagnosis: {{ID}}

reproduced: {{yes | no; no is allowed only in hotfix}}
cause: {{proven | unknown; unknown is allowed only in hotfix}}

## Symptom
<!-- aad:symptom -->
{{what the user sees; what should happen; since when or which version; who is affected and how many; the exact error text}}

## Reproduction
<!-- aad:reproduction -->
{{command or steps, commit, data, actual output; for an unstable error the rate: "7 of 100 runs"; if not reproduced: what was tried and what evidence the logs give}}

## Hypotheses
<!-- aad:hypotheses -->
| ID | Possible cause | What would disprove it | How it was checked and what came out | Outcome (proven / disproved / open) |
|---|---|---|---|---|
| HY-01 | {{...}} | {{...}} | {{...}} | {{...}} |

## Cause
<!-- aad:cause -->
{{the chain from cause to symptom with files and lines; the proof: cause removed, symptom gone, cause restored, symptom back; where else the code has the same mistake}}

## Fix
<!-- aad:fix -->
| Option | What it removes | What we risk | How to undo |
|---|---|---|---|
| {{...}} | {{the cause or only the symptom}} | {{...}} | {{...}} |

Chosen: {{the option and why; at which level the regression test goes}}
