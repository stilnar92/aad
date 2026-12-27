# 02 Explore -> context.md

Read-only. Look at code, docs, tests, dependencies, previous decisions and existing solutions to reuse. First read `tasks/KNOWLEDGE.md` and `tasks/SETUP.md` and, if it exists, the document on current behaviour (`bash $AAD/docs-map.sh tasks behaviour`; nothing printed: `tasks/SYSTEM.md`). `tasks/done/` holds short summaries of finished tasks. Create the first two from the templates if missing and start filling `SETUP.md` (`references/setup-guide.md`). Use `mattpocock-skills:research` for external facts (primary sources).

- `<!-- aad:facts -->`: table `fact | source`. Source is a file and symbol, command output or URL. Put guesses in a separate "Assumptions" list.
- `<!-- aad:c4 -->` (not Fast, not `bugfix`): C4-style context/container diagram, AS-IS. New project: the surrounding users and systems.

Also record conventions, the commands that build and test the project, and what you could not access.

`bugfix`: only the affected part and its recent history; the search for the cause is stage 03. `refactor`: also every caller and consumer.

If `research: project`, do `stages/research.md` next, before 03. If exploring shows several real ways or a dangerous unknown, propose `research: task`.
