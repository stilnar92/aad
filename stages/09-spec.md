# 09 Specification -> spec.md

Fill `templates/spec.md` from the previous files. This is the contract; link to the other files instead of repeating them. Keep the table columns and ids: `check.sh` reads them. Fast and `hotfix` keep only the sections marked `[Fast]`.

**Flows** (where the template links to a file the flow does not have, link `diagnosis.md` or `invariants.md`)
- `bugfix`: one criterion is the regression test (fails before the fix, passes after), one is the original reproduction from `diagnosis.md`; for an unstable bug with the number of runs. Same mistake elsewhere: in the scope or explicitly out of it.
- `refactor`: every `I-..` appears in a criterion. The first task writes the missing tests and changes no production code; the others depend on it.
- `hotfix`: also keep `aad:release` with the exact rollback command (if the release cannot be rolled back, for example after a migration: how to undo the hotfix itself, what state that leaves, and what to do then), and set `base:` to the commit running in production (ask or look it up, do not assume it is the main branch). The smallest fix only.

- **Behaviour, not procedure.** Say what must be true and why. Leave the how to the implementer unless the choice was decided.
- **Criteria** need an exact check (command or scenario) and an expected result that could fail. "Works correctly" is not a criterion. A good check runs in one step without manual login, clearly passes or fails, says what was expected and what came out, gives the same answer every time, and is fast enough to repeat.
- **Give inputs and outputs at the boundaries**, not only the rule: "$100 order costs $100, $101 order costs $90.90". Otherwise the agent writes the same misreading into the code and the test.
- **Critical user journeys** get an end-to-end criterion; the user confirms the list. For money, permissions, parsing and dates add at least two properties that must always hold (never negative, twice equals once, save then load).
- If a check cannot be run by an agent alone, make it possible in the first task or list it as "not verifiable in the run".
- **Screens** (`ui: yes`): every `S-..` from `ui.md` appears in a criterion that compares the built screen with its mockup, states and widths included.
- **Quality of the built UI** (`ui: yes`): one criterion with exact checks, on the built screens: WCAG 2.2 AA (automatic scan with no violations, plus keyboard only and visible focus), no blocking of the main thread over 50 ms in the main interaction on a slowed-down CPU, `prefers-reduced-motion` respected, supported browsers from `ui.md`. Drop a part only with a reason the user accepts.
- **`allow:`** lists the external actions of the finish line in English words (`none`, `push`, `pr`, `merge`, `deploy`, `force-push`). `guard.sh` refuses the rest during the run. Critical: at most `push, pr`.
- **`reviewers:`** contains every name from `advisers:` in `stages.md` (Fast and `hotfix`: at least one); `external-code:` repeats the permission.
- **Models and spending.** In `executors:` name the providers and give every task a role (`references/agents.md`, "Roles"), for example `claude, codex; hard: T-01, T-02; clear: the rest`. A task is `clear` only if its check would fail on a wrong result. In limits set the total number of agent and reviewer launches and the time; money if anything is paid. Without experience take 3 times what a normal run should need.
- **Critical: tests are tested.** Agree how: a mutation tool (JS/TS: StrykerJS, `--mutate` on the changed files), installed now with the user's OK, or breaking the code by hand.
- **Release plan**: where, how, the smoke check, the rollback command, how long to watch. Or "not released" and why. It is a plan, not a permission.
- **Tasks are vertical slices**: each cuts through all layers, can be verified on its own and fits one fresh agent context. Refactoring that makes the change easier goes first; a preparatory task that covers no criterion has `-` in that column. A wide mechanical change goes as expand -> migrate -> contract.
- **Order: baseline, contract, thin path, then parallel.** (1) If a fresh worktree does not reach a checked working state with one command, the first task builds that command (`references/setup-guide.md`, "One command to a green baseline"). (2) The contract between layers (API, schema, events) is fixed and generated before code on either side. (3) A change in more than one layer starts with a tracer slice: the thinnest path through data, API, screen and one end-to-end test. Only after it do tasks run in parallel.
- **`shared:`** in the header: files that several tasks rely on (API contract, migrations, glossary, lock file). Only the coordinator changes them; the guard refuses subagents.
- **Modules owned**: directories or modules, comma-separated. Tasks that can run in parallel must not share any.
- **Environment and setup**: finish `tasks/SETUP.md` with `references/setup-guide.md`: tools, commands, services, access, test users, secrets. Run each command now. In `spec.md` list only the commands this task depends on. Give the user the list of `secret.sh set` commands to run.
- **`aad:docs`**: which documents this change makes wrong or incomplete, and what each must say after it: README, API description, user or support instructions, project diagrams, `AGENTS.md`. Look for them in the repo. Each belongs to a task that changes the behaviour, not to a last task "write docs". Or "none: <reason>". Do not order documents nobody will read. Fast: one line in the scope, if any.
- **Unknowns**: each has a default and says what would disprove it. Irreversible ones cannot stay unknown unless the affected task may be parked.

Slicing and brief rules adapted from Matt Pocock's `to-spec`, `to-tickets` and `triage`.
Check and test rules adapted from Addy Osmani, "Testing for coding agents".
