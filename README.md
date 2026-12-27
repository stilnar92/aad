# aad

A Claude Code skill for work with AI agents where a misunderstanding costs more than the preparation: **the document first, then an unattended run.** The name stands for Adaptive Agentic Development.

An agent fills in whatever the task leaves out. So you and the agent first prepare a document, stage by stage. Then agents carry it out without you, inside the limits you approved.

1. **Spec, with you.** Each stage leaves a file, a script checks it, and only you can drop a stage. No production code, only throwaway prototypes.
2. **Run, without you.** A coordinator works from the approved document, parks what the document does not answer, and leaves a report. Only you accept the result.

The ideas behind it: [How I work with AI agents](https://ilnar.xyz/en/articles/ai-agents-process) ([in Russian](https://ilnar.xyz/articles/ai-agents-process)).

## Commands

| Command | What it does |
|---|---|
| `/aad` or "continue" | Finds the unfinished task and does what comes next |
| `/aad spec <idea, path or ticket>` | Prepares the document with you |
| `/aad run <task-dir>` | Carries out the approved document without you |
| `/aad release <task-dir>` | Releases an accepted result, with you |
| `/aad close <task-dir>` | Ends a spike (decision) or a hotfix (postmortem) |
| `/aad learn <task-dir>` | Turns what was missed into tests and rules |
| `/aad archive <task-dir>` | Moves lasting knowledge to the project docs and removes the task folder |
| `/aad status <task-dir>` | Goal, stage, what changed |

You don't have to remember the order: every step ends by naming the next one.

## Mode and flow

The **mode** is the risk: `Fast`, `Standard` or `Critical` (money, sign-in, security, migrations). The **flow** is the kind of work, and it sets the stages:

| Flow | For | What is special |
|---|---|---|
| `new`, `existing` | A new project, a feature | Up to ten stages: triage, exploring, Event Storming, domain, interview, behaviour, screens, design, spec, readiness |
| `bugfix` | Something works differently from what was agreed | The cause is proven before the fix is approved |
| `refactor` | Behaviour stays the same | What must not change is listed and tested first |
| `hotfix` | Users are hurt right now | Two approvals; the postmortem is owed by the next day |
| `spike` | A question, not a change | Ends with a decision, no code |

## Install

```bash
git clone https://github.com/stilnar92/aad.git ~/.claude/skills/aad
```

Use exactly this folder: the hooks and some instructions refer to it. That is also why it is not packaged as a plugin.

Then add two hooks to `~/.claude/settings.json`, next to the ones you already have. The first refuses forbidden actions during a run; without it, those bans are only text. The second reminds you about unfinished tasks when a session starts.

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Edit|Write|MultiEdit|NotebookEdit",
        "hooks": [
          { "type": "command", "command": "bash \"$HOME/.claude/skills/aad/guard.sh\" hook", "timeout": 20 }
        ]
      }
    ],
    "SessionStart": [
      {
        "matcher": "startup|resume|clear",
        "hooks": [
          { "type": "command", "command": "bash \"$HOME/.claude/skills/aad/next.sh\" session", "timeout": 10 }
        ]
      }
    ]
  }
}
```

Start a new session and run `/aad spec <your idea>`.

### Requirements

- macOS is where it is used and tested. `secret.sh` needs the macOS Keychain, and `show.sh` opens files with `open`.
- `bash`, `git`, `jq`, `perl`.
- Optional: `pandoc` (documents open as pages in the browser), Node.js 18+ (security review of a diff), the ExcalidrawZ app (diagrams).
- Optional: the `codex`, `opencode` and `agy` command-line tools, as advisers, reviewers or executors.
- Optional skills it can call: [find-solution](https://github.com/stilnar92/find-solution) and Matt Pocock's `mattpocock-skills`. If one is missing, short rules in the stage files replace it.

## Make it yours

- **Language.** Task documents are in Russian by default, and so are the templates. To change that, edit "Write documents in Russian" in `SKILL.md`. Keep the `<!-- aad:... -->` markers, field names and run states: the scripts read them.
- **Models.** Every launch has a role (`scout`, `clear`, `advice`, `hard`, `rescue`). `models.sh` is the only place with model names; change them to what your plans include.
- **Profiles.** Rules shared by a group of repos (task source, branches, finish line) go into `profiles/<name>.md`, copied from `profiles/_template.md`. Git ignores them, so they stay on your computer.

## Know before you use it

- **The guard is not a sandbox.** It recognises commands by their text and works in full only in Claude Code.
- **Your code may go to other companies.** Codex, OpenCode and agy send it to their providers. The skill asks once per project and uses only those you allowed.
- **The script checks form, not quality.** A section can be filled in and still be bad.
- **It uses a lot of tokens.** Ask for small, safe changes in one sentence instead.

## Tests

```bash
for t in tests/*.sh; do bash "$t"; done
```

## Credits

- `vendor/security-audit` is part of Cloudflare's [security-audit-skill](https://github.com/cloudflare/security-audit-skill), MIT, with its own license file.
- Event Storming by Alberto Brandolini, Domain-Driven Design by Eric Evans, the Rule of Three by Gerald M. Weinberg.

## License

MIT, see [LICENSE](LICENSE).
