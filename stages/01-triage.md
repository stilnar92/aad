# 01 Triage

1. Restate the problem, the user of the result and the expected outcome in 3-5 lines.
2. Pick the flow with `references/flows.md` ("Which flow"): `new`, `existing`, `bugfix`, `refactor`, `hotfix` or `spike`, with a reason. Set `profile:` to the name of the file that `profile.sh` printed (`shop.md` -> `shop`), or `none`. For a new project write down the user's wishes and experience about the stack, but do not choose it yet: the limits are not known. It is chosen in Research (`stages/research.md`, 2-3 options and a recommendation), unless the user has already fixed it. Create the repo with an initial commit without a framework.
3. Propose the mode with a reason:
   - **Fast**: local, reversible, behaviour obvious.
   - **Standard**: new feature, integration, refactoring; a bug in shared code or with a wide effect.
   - **Critical**: money, auth, security, migrations, irreversible changes. Diff size is not risk. A wrong amount that is only displayed or exported is not Critical by itself; if the cause turns out to be in code that charges or stores money, raise the mode.
4. Ask whether the result has screens: `ui: yes` or `ui: no`. `yes` means a new screen or a changed layout, and needs at least Standard; a text or colour fix is `no`.
   Then propose `research:` with a reason: `project`, `task` or `none: <reason>` (`stages/research.md`, "When"). It can change from `none` to `task` later.
   Then propose `advisers:` (`references/advisers.md`): show the limits table; if `KNOWLEDGE.md` has no answer for this project, ask whether its code may go to those providers. Propose every installed one, `codex, agy, opencode`, also those out of limit now: the order is the order of asking, and one that fails is replaced by the next. Names without yourself, or `none: <reason>`.
5. Copy `templates/stages.md` to the task directory. Set mode, flow, profile, ui, research and advisers. Flows `new` and `existing`: for Fast delete rows 03, 04, 06, 07, 08; for `ui: no` delete row 07. For `bugfix`, `refactor`, `hotfix` and `spike` keep only the rows from the table in `SKILL.md` and put `diagnosis.md` or `invariants.md` in row 03.
   - `hotfix`: `docs-due:` is at most one day after today, `research: none: hotfix`. Tell the user that the skipped documents are owed by then.
   - `spike`: write the question and the time limit in `question:`; `research:` is `task` or `project`, never `none`. Mode is always Fast.
   - A `WARN` from `check.sh` (an old hotfix, tasks not archived): tell the user once, then go on.
6. Show the user the mode, the profile, `ui`, the advisers and the stage list. Continue after they confirm; put their words in `confirmed:`.

If risk grows later, raise the mode and add the rows. Lowering it needs the user.
