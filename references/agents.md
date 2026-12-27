# Any agent, any provider

Nothing in a task may depend on one provider. All state is in files: `spec.md`, `run.md`, `SETUP.md`, `KNOWLEDGE.md`, git. Any agent that can read files and run commands can continue from them.

## Project instructions
`AGENTS.md` is the only source: Codex and OpenCode read it, agy too when told. For Claude Code keep `CLAUDE.md` with the single line `@AGENTS.md`. If the project already has separate files, propose merging; do not overwrite. With the user's approval add:

> Before work read `tasks/SETUP.md` and `tasks/KNOWLEDGE.md`. Record there what the next agent would otherwise have to rediscover. Never write secret values.

## Words used in this skill
| Here | Meaning | If your client has no such feature |
|---|---|---|
| Fresh agent | Clean context, sees only what it is given | `review.sh <cli>` to read, `delegate.sh <cli>` to write |
| `mattpocock-skills:<name>` | A method description | Read `~/.claude/plugins/cache/mattpocock/mattpocock-skills/*/skills/*/<name>/SKILL.md`; otherwise the short rules in the stage file |
| `/find-solution`, `design-task`, `impeccable` | Local skills | Read `~/.claude/skills/<name>/SKILL.md` and follow it alone |
| Plan mode | The client's read-only mode | Its own name for it |
| `PushNotification` | Tell the user it is finished | `osascript -e 'display notification "..." with title "aad"'` |
| Ask the user | One question, then wait | Plain text |

## Roles
Every launch has a role. `bash $AAD/models.sh` shows the model and effort of each; names of models are changed only there.

| Role | For |
|---|---|
| `scout` | Search, logs, collecting facts. Never decisions |
| `clear` | A clear task with a strong check |
| `advice` | One adviser on a stage draft |
| `hard` | A difficult task, design, diagnosis, final and security review. The default: a forgotten role never weakens the work |
| `rescue` | Only the two cases below |

- **Not sure between `clear` and `hard`: `hard`.** A failed cheap attempt costs more than it saves. Money, rights, migrations, concurrency and the tracer slice are always `hard`.
- **Through the scripts:** `AAD_ROLE=<role>` before `review.sh` or `delegate.sh`.
- **Inside Claude Code:** the Agent tool with the `model` and `effort` of that role. This skill asks for them, the more expensive `rescue` model included. Use an agent only for work worth it: the smallest launch cost about 45,000 tokens (2026-12-27). Then `bash $AAD/usage.sh note <task-dir> <step> <role> claude <model> <tokens from its notification> <result>`.
- **`rescue`** costs more than the leader. At most once for a task that failed twice, before the third attempt, and at most once in a Critical task, for the design or the final review. Write the reason in `run.md`; in stage 08 in `advice.md`. If an earlier launch was refused or failed for a limit, it does not count.
- **agy**: no choice of model, about 18,000 tokens for the smallest prompt, runs no commands. One large read (R, 08, 10, final review), not many small ones.
- **The leader of a run is Opus** when Claude leads.
- A project that forbids subagents or other providers keeps that rule: the roles then change nothing.

## Guard
`guard.sh` has three layers. Read-only approved files work for everyone. `delegate.sh` blocks `git push` for everyone it starts. The hook in `~/.claude/settings.json` refuses push, PR, merge and deploy commands, reading `.env`, and, for subagents, every external action and edits of `shared:` files. It works only in Claude Code and does nothing in repositories without an active run. It recognises commands by their text, so a script that deploys inside is not seen.

## Switching
**Whole run** (limit reached, another model wanted): the current agent sets "Состояние: пауза" in `run.md` and commits the code in its worktree, never in the main working copy; task files only if the document allows it. In the project folder start another client and say: *"Read ~/.claude/skills/aad/SKILL.md and do /aad run tasks/<ID>"*. It repeats the preflight and continues with the first task not done. Two coordinators must never work at once: the state line names the current one.

**One task:** `delegate.sh <cli> <worktree> <prompt-file> <output-file> <tasks-dir> <task-dir>`. The coordinator checks the result, runs the checks and commits; the delegate does not commit. Role: `AAD_ROLE`; one model by name: `AAD_CLAUDE_MODEL`, `AAD_CODEX_MODEL`, `AAD_OPENCODE_MODEL`.

- Use only providers listed in `executors:` in `spec.md`; each one receives the project's code. Look at `limits.sh` first: who is `low` gets no long task.
- The reviewer should come from a different provider than the author when possible.
- Do not switch because of a disagreement; settle it with a check.
- `agy` advises and reviews when `advisers:` or `reviewers:` names it, and writes code only when `executors:` does; it runs through `agy-acp.sh`, slowly (a review of 20-30 files took about 6 minutes). It can read and edit but its commands are refused, so the coordinator runs the checks. On a location or eligibility error record it and stop, no workaround.
- Record in `run.md` which provider, role and model did which task.
