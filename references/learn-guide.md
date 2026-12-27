# Knowledge: learn once, reuse

`tasks/KNOWLEDGE.md` (from `templates/KNOWLEDGE.md`) is the project's shared memory for every agent and provider. Private memory of one tool does not count: other agents cannot see it.

## Always
- **Read first.** Before exploring or asking, read `KNOWLEDGE.md` and `SETUP.md`. Never ask something already answered there; say "as decided in K-007" instead.
- **Write at once**, not at the end, when:
  - the user answered something that will matter again;
  - something took more than one attempt, or behaved differently from the docs or the obvious guess;
  - you found a needed command, flag, limit, order of steps or a missing dependency (setup facts go to `SETUP.md`).
- **Friction** (a tool, command, access or document that slowed you down, even if you got through) goes to the table "Friction" at once: what happened, what would have prevented it, importance. Already there: raise the count. No such table: add it from the template.
- **Do not write** what the code shows at a glance, progress of the current task, guesses, or secrets.
- One row, one fact, with evidence and an id `K-001`. Only the user's real words go under their decisions.
- Before relying on an old row, check it cheaply. Wrong: fix or delete it. About 100 rows is the limit; merge or remove before adding more.
- Parallel agents report discoveries to the coordinator, who alone writes the file.

## The project configures itself, step by step
When the same manual sequence is needed a second time, turn it into a script, a seed or a test in the project, inside the approved scope, and list it in `SETUP.md`. Outside the scope: propose it in the report.

## At the end of a run
`aad:lessons` in `report.md`: every defect found by checks or reviewers, every parked task and every guess, why it was missed and what would prevent it. Regression tests for confirmed defects go into the branch when the defect is fixed, before the final review. `aad:knowledge`: ids added or changed, or "nothing new" and why.

## `/aad learn <task-dir>`, with the user
1. Ask what went wrong or surprised them that the report does not mention.
2. For each lesson choose the strongest option that fits: a **test** (seen failing on the defect), a **lint rule, type, hook or CI check**, a **line in `AGENTS.md`** for what every agent must know, a **change to `/aad`**, or **nothing** for a one-off.
3. Show the list and apply only what the user approves. Code goes on a branch. Record it under lessons.
4. **Replay** a changed rule of `/aad`, `AGENTS.md` or a prompt: give a fresh agent in a scratch worktree the situation that went wrong, without mentioning the lesson. Same mistake: the rule does not work, rewrite or remove it. A full rerun only if the user wants to pay for it. A lesson closed by a test needs no replay.
5. **Friction**: show rows by importance and count; propose a fix for `blocker`, `slow` and anything repeated.
6. Clean `KNOWLEDGE.md`: remove stale rows, merge duplicates. More rules are not better.
7. Write the date in `learned:` of `report.md`. If the result was accepted, offer `/aad archive`: it updates the project docs with the current behaviour and removes the task folder.
