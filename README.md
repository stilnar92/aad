# aad

A Claude Code skill for work with AI agents where a misunderstanding costs more than the preparation: **the document first, then an unattended run.** The name stands for Adaptive Agentic Development.

An agent fills in whatever the task leaves out. So you and the agent first prepare a document, stage by stage. Then agents carry it out without you, inside the limits you approved.

1. **Spec, with you.** Each stage leaves a file, a script checks it, and only you can drop a stage. No production code, only throwaway prototypes.
2. **Run, without you.** A coordinator works from the approved document, parks what the document does not answer, and leaves a report. Only you accept the result.

## Why

A small fix can be requested in one sentence. A new feature cannot: the agent runs into questions, and if you are not around, it picks the answers itself. They are often reasonable, but not the ones you would have picked. Telling it to "think it through first" is not enough either: in early attempts the agent silently dropped parts of the preparation and went straight to the next step.

## The ideas behind it

Most of these were around long before AI; here they are applied to a new kind of worker.

- **Delegate implementation, not understanding.** The main principle; the others follow from it. If you don't understand how a solution works and why it was chosen, you can't judge it, or fix it when it breaks. So the agent shows you the result of every stage, not just the finished code.
- **First understand what really happens.** Expensive mistakes often appear before any code, when people understand the same word differently or forget that something can fail. A colleague asks when a word seems odd; an agent may pick one meaning and move on. Hence Event Storming and a shared glossary.
- **Don't argue about what can be measured.** A model's confident answer about speed or limits is a guess. If a choice depends on it, run a small experiment and look at the numbers.
- **Cheap decisions for the agent, expensive ones for you.** Names and the inside of a module are easy to change, so the agent decides and writes it down. The data schema, permissions, money and anything hard to reverse stay with you. If it's unclear, the decision counts as expensive. Questions come one at a time.
- **A solution should survive an argument.** The first option a model suggests usually sounds convincing. The Rule of Three: if you can't think of three ways a plan can fail, you haven't thought it through.
- **Important rules are checked by a machine.** An agent may follow a request in the instructions, or miss it. A test, a linter rule or a script is stronger.
- **Trust evidence, not a confident tone.** A fact needs a source, a finished task needs the output of a real run, and code needs a reviewer who did not write it. Several models agreeing is not proof: they can all make the same mistake.

## How it works

### Preparation

1. **Every stage leaves a file.** The agent opens it on your screen and waits. Silence is not approval. Only you can drop a stage, and your words and the date are recorded.
2. **Research comes before the choice of a stack.** First the limits (size, speed, price, licence), then at least two options, then prototypes of the hardest part. The result that rules an option out is written down before the experiment. Prototypes never become production code.
3. **Criteria can be checked.** "Works correctly" is not good enough: a criterion needs a command or a scenario, and a result that a faulty version would not produce.
4. **Advisers from other providers** look for what is missing in the drafts, if you allowed it. The agent checks their points against the code; expensive choices still come to you.
5. **A fresh pair of eyes.** An agent that hasn't seen the conversation reads the document and says where it would have to guess. While a blocking issue is open, the document can't be approved.
6. **Approval is tied to the files.** The script stores their checksums; a later edit cancels the approval.

### The run

The order is fixed: a working state, the contract between the parts, one end-to-end scenario, and only then everything else, in parallel where possible. Tests come first. When the document has no answer:

| Situation | What the agent does |
|---|---|
| Easy to undo, agreed behaviour stays the same | Picks the simplest option and writes it down |
| Irreversible, or changes agreed behaviour | Sets the task aside and takes the next independent one |
| The document is wrong | Leaves it unchanged, records the evidence, sets aside what it affects |
| Two attempts failed | Asks an adviser that did not write the code |
| The third attempt failed | Sets the task aside and describes what it tried |

At the end every criterion is checked again, and an agent that did not write the code reviews it. `Critical` adds a security review and a test of the tests, and always stops before the merge.

### Afterwards

What was missed becomes a test, a linter rule or, as a last resort, a line in the instructions. Rules, decisions and diagrams that are still true move to the project docs; the task folder goes away, so the next agent doesn't take an old specification for the truth.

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
| `/aad time [task-dir]` | Shows how long tasks and stages took: the agent, you and the calendar |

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

## Set it up with a prompt

Paste this into Claude Code, and it will install the skill and adapt it to your computer. To do it by hand, see [Install](#install).

```text
Set up the aad skill from https://github.com/stilnar92/aad on this computer.

1. Read its README first. Check the requirements and tell me what is missing.
   Ask before you install anything.
2. Clone the repo into ~/.claude/skills/aad, exactly this folder. If the folder
   already exists, do not overwrite it: show me what is there and ask.
3. Read guard.sh and next.sh and tell me in a few sentences what they do,
   because they will run as hooks.
4. Show me the change to ~/.claude/settings.json: the two hooks from "Install",
   added next to the hooks I already have. After my OK, back the file up,
   make the change and check that it is still valid JSON.
5. Ask me, one question at a time:
   - In which language should task documents be? If not English, add a line
     about it to ~/.claude/CLAUDE.md.
   - Which models does my plan include? Show me models.sh and change it only
     if something does not fit.
   - Do several of my repos share rules (task source, branches, finish line)?
     If so, make a profile from profiles/_template.md with me.
   Remind me that codex, opencode and agy send code to their providers.
   Do not turn any of them on for me.
6. Run tests/next.sh and show me the result.
7. Finish with a short list: what you installed, what you changed, what is
   still missing, and how to undo it. Then tell me to start a new session
   and run /aad spec <my idea>.
```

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
- Optional: Herdr with its `hc` command. In a Herdr session executors work in terminals of their own, where you can watch, answer and correct them. Without it they run hidden.
- Optional: the skills listed in [Skills and sources](#skills-and-sources). If one is missing, short rules in the stage files replace it.

## Make it yours

- **Language.** Task documents and templates are in English. For another language, tell the agent or write it in your `CLAUDE.md`: "aad documents in Spanish". The `<!-- aad:... -->` markers, field names, statuses and run states stay in English: the scripts read them. Documents with the earlier Russian states still work.
- **Models.** Every launch has a role (`scout`, `clear`, `advice`, `hard`, `rescue`). `models.sh` is the only place with model names; change them to what your plans include.
- **Profiles.** Rules shared by a group of repos (task source, branches, finish line) go into `profiles/<name>.md`, copied from `profiles/_template.md`. Git ignores them, so they stay on your computer.

## Know before you use it

- **The guard is not a sandbox.** It recognises commands by their text and works in full only in Claude Code.
- **Your code may go to other companies.** Codex, OpenCode and agy send it to their providers. The skill asks once per project and uses only those you allowed.
- **The script checks form, not quality.** A section can be filled in and still be bad.
- **It keeps a time log.** `time.sh` reads the Claude Code transcripts on your computer to calculate the time, and writes only to `~/.claude/aad-time`. Nothing is sent anywhere. With other clients only calendar time is known.
- **It uses a lot of tokens.** Ask for small, safe changes in one sentence instead.

## Tests

```bash
for t in tests/*.sh; do bash "$t"; done
```

## Skills and sources

Skills it calls, if they are installed:

| Skill | Where aad uses it |
|---|---|
| [find-solution](https://github.com/stilnar92/find-solution) | Expensive choices and disputes between advisers |
| [grilling](https://github.com/mattpocock/skills/tree/main/skills/productivity/grilling) | The interview |
| [domain-modeling](https://github.com/mattpocock/skills/tree/main/skills/engineering/domain-modeling) | Event Storming and the domain |
| [codebase-design](https://github.com/mattpocock/skills/tree/main/skills/engineering/codebase-design) | The design |
| [diagnosing-bugs](https://github.com/mattpocock/skills/tree/main/skills/engineering/diagnosing-bugs) | The cause of a bug or an outage |
| [research](https://github.com/mattpocock/skills/tree/main/skills/engineering/research), [prototype](https://github.com/mattpocock/skills/tree/main/skills/engineering/prototype) | Research and quick samples |
| [tdd](https://github.com/mattpocock/skills/tree/main/skills/engineering/tdd) | Writing the code, tests first |
| [code-review](https://github.com/mattpocock/skills/tree/main/skills/engineering/code-review) | The final review |
| [impeccable](https://github.com/pbakaus/impeccable) | Screens and mockups |

All from `grilling` to `code-review` are in [mattpocock/skills](https://github.com/mattpocock/skills). `design-task`, which some files mention for Figma work, is a private skill of the author and is not needed.

Included: `vendor/security-audit` is part of Cloudflare's [security-audit-skill](https://github.com/cloudflare/security-audit-skill), MIT, with its own license file.

Ideas and tools:

- [Event Storming](https://www.eventstorming.com/) by Alberto Brandolini and [Domain-Driven Design](https://www.domainlanguage.com/ddd/) by Eric Evans.
- The Rule of Three from [The Secrets of Consulting](https://leanpub.com/thesecretsofconsulting) by Gerald M. Weinberg; the post that led to find-solution is in [emacsway-log](https://t.me/emacsway_log/1881) (in Russian).
- [dev-quality-gates](https://github.com/mokevnin/dev-quality-gates): checks to set up for each stack.
- [Excalidraw](https://excalidraw.com), [ExcalidrawZ](https://github.com/chocoford/ExcalidrawZ) and the [C4 model](https://c4model.com) for diagrams.
- Other agents: [Codex](https://github.com/openai/codex), [OpenCode](https://opencode.ai), [Antigravity](https://antigravity.google) (`agy`).

By the same author: [brief-skills](https://github.com/stilnar92/brief-skills), for agreeing on a task brief with product, design and QA before any code.

## License

MIT, see [LICENSE](LICENSE).
