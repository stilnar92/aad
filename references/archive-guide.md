# /aad archive: keep what lasts, remove the rest

With the user, after acceptance. Order: `release` (if it is released) -> `close` (`hotfix`, `spike`) -> `learn` -> `archive`. Offer `learn` first if it was not done: it reads `report.md`. Not during a run of this task.

The aim: `tasks/` holds only work in progress, `KNOWLEDGE.md`, `SETUP.md` and one short summary per finished task in `tasks/done/`. How the system works is in the project's own docs.

1. **Places.** Read `aad:docs-map` in `tasks/SETUP.md`: the paths for `behaviour` (one file: how the system behaves now), `decisions` and `architecture`. Empty or missing: add the section from `templates/SETUP.md`, propose paths from the docs the project already has (their indexes say what each is for; do not start a second set) and ask. `decisions` and `architecture` may be `none`.
2. **Sort.** Copy `templates/archive.md` to `<task-dir>/archive.md`. Every file gets a row, a folder with one answer gets one row ending with `/`. A file may have several rows. Read a file before you drop it.

| Content | Default |
|---|---|
| Rules, examples, states, errors (`domain.md`, `behaviour.md`, `invariants.md`) | `behaviour` |
| Choices that are hard to reverse, with the rejected options (`decisions.md`, `design.md`, `research.md`) | `decisions` |
| C4, sequence, data flow and model diagrams that are still true | `architecture`; change an existing diagram before adding one |
| Postponed work and open questions (`report.md`) | a new task or a row in `KNOWLEDGE.md`: section `aad:postponed` |
| Facts, pitfalls, lessons | `KNOWLEDGE.md` |
| `stages`, `context`, `readiness`, `advice`, `approval.txt`, `run`, `security`, mockups, prototypes | drop |

   Most of a task is dropped. Move something only if a person or an agent will need it in a later task and neither the code nor a test shows it. Already in the docs (`aad:docs` of the run): say so in the row, do not add it again.
3. **Show and wait.** Show `archive.md`, the text you want to add to each document, and what will be deleted. Say that their OK covers the documents, the removal of the folder and two commits. Put their words and the date in `confirmed:`. No OK: change nothing outside the task folder.
4. **Move.** Rewrite, do not copy: current behaviour only, no history, no stage or criterion ids. Replace what the task changed, delete what no longer holds, check every statement against the code and link the test. Update the index of the folder you add to.
5. **Summary**: `tasks/done/<ID>.md` from `templates/done.md`, at most 20 lines. Leave `full:` empty.
6. **References**: `bash $AAD/check.sh archive <task-dir>` lists the files that still point to the folder. Point them to the new document or to the summary. It only warns about other task folders: leave them, they may be approved.
7. **Worktrees** named in `run.md` are gone (`release-guide.md`, step 9) or the user knows about them: the list goes away with the folder.
8. **Clean.**
   - Folder in git: commit 1 holds the documents, the summary and the full task folder; name the paths, do not take unrelated changes along. Then `bash $AAD/archive.sh <task-dir>`, then the commit it prints.
   - Folder ignored by git: `archive.sh` moves it to `~/.claude/aad-archive/<repo>/<ID>/`.
   - A refusal names the reason. Fix that; never remove the folder by hand.
9. Tell the user what is where now, in a few lines.

**A cancelled task** can be archived too: the user's words and the date in `cancelled:` of `archive.md`. Usually only the reason and the research are worth keeping.

**Several tasks**: one at a time, each with its own OK. Oldest first, so that the documents end with the latest behaviour.
