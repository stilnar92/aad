# R Research -> research.md, prototypes/

Find out what is possible before deciding how. Not a numbered stage: `project` runs once, after 02; `task` can start at any point before approval, as soon as a choice or an unknown appears. Set `research:` in `stages.md`. Copy `templates/research.md`. Show the result and wait for the user's OK like any other stage. After the OK: `bash $AAD/time.sh event <task-dir> research`.

| | `project` | `task` |
|---|---|---|
| Chooses | Language, framework, database, hosting | A way to do one thing: HTML or canvas, library or own code, polling or a connection |
| Given | The product's needs, the user's experience, budget | The project's stack, conventions and code. A technology that changes the stack is a `project` decision |
| Matters most | Limits of the product, years of support, what the user can maintain | The hardest requirement of this task |
| Prototype | A thin path through all layers, for 1-2 finalists | The one hardest spot, for 2-3 ways |

**When.** `project`: a new project without a stack fixed by the user. `task`: several real ways exist and a wrong one is expensive, or nobody knows whether it can be done. Otherwise `none: <reason>`. Do not research what one page of documentation or one obvious option settles.

**As a `spike`** research is the whole task: the time limit from triage covers all of it, `outcome:`, `confirmed:` and `knowledge:` in the header are filled, and it ends with `/aad close` (`references/close-guide.md`). Wait for an OK on the plan of experiments before writing a prototype. The OK on the result is the decision for `confirmed:`; do not ask twice, go straight on to the steps of close. In other flows put `-` there.

1. **Questions** (`aad:questions`). What do we not know, and what breaks if we guess wrong? Most dangerous first. Ask the user for the numbers that decide: how many objects, users, records; which devices; offline; text, input, accessibility; budget.
2. **Limits** (`aad:limits`) of the task and of every candidate technology: quotas, sizes, speed, platform support, price, licence, maturity, what it cannot do at all. Each with a source, marked `run` (seen by running it) or `docs`. Use current documentation, not memory. A limit the choice depends on must be `run`, unless trying it is impossible or costs money: then say so.
   Now start all advisers (`references/advisers.md`), before you write options or a choice.
3. **Options** (`aad:options`). At least 2, including a combination (canvas for the scene, HTML for the text) and "do nothing new". Drop those that a limit rules out. One left: choose it, no prototype.
4. **Experiments** (`aad:experiments`), only for what is still open. Before writing code fix the question, the result at which an option is out, and the time limit. Show this to the user first.
   - Every option solves **the same** hardest piece with the same data. Give each to its own agent with the same brief (`references/executor.md`), its own folder `prototypes/X-01-<option>/`.
   - Build each the way its documentation recommends; a clumsy sample proves nothing. Measure all of them yourself: same machine, production build, several runs, conditions close to the target (slow phone, real amount of data). Heavy ones one after another.
   - Out of time is also a result: write how far it got.
   - Dependencies only inside the prototype's folder. Paid services and accounts: ask first.
5. **Choice** (`aad:choice`). Let the user open and try the samples; give the numbers and your recommendation. Record what was chosen, what was rejected and at which numbers, what we give up, what would make us choose again, and the user's words. "It cannot be done" and "the task must change" are valid results: go back to 01.

**To understand, not to choose.** If the question is what the user actually wants, make one quick clickable sample (`mattpocock-skills:prototype`), let them use it, write down what they learned. If the question is whether anybody needs it, the sample goes to real people and the stack does not matter.

**Afterwards.** Prototype code never becomes production code and is not a reference for the implementers; findings and numbers are. Keep it out of commits, and delete it after the choice if the user agrees. Carry the results on: limits into `domain.md` rules or `design.md`, the choice into `aad:alternatives`, the stack into `tasks/SETUP.md`, open questions into Unknowns of `spec.md`. Save choice, rejected options and numbers in `tasks/KNOWLEDGE.md`, so that nobody chooses again without a new reason.
