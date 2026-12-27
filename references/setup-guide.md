# Project setup and secrets

`tasks/SETUP.md` (next to the task directories, from `templates/SETUP.md`) belongs to the project, not to one task. Start it in stage 02, complete it in stage 09, keep it true during the run. A later task only adds what is new.

## Collect before the user leaves
1. Derive what you can from the profile, the code, lock files, the design and the machine. Run every check command.
2. Ask only for what you cannot find: accounts, domains, server access, paid services, design files.
3. Go through the whole path of the run: install, start, seed data, log in **as each role**, run tests, call each external service, reach the finish line. Whatever stops you there is a missing row.
4. Install missing project dependencies. Ask before installing anything system-wide.
5. What stays missing gets `missing: T-..`; that task will be parked.

Access rule: the least that is enough. Test environment by default, read-only on servers where possible. Production access is not needed for a run; if a task needs it, it belongs in `/aad release`.

## One command to a green baseline
An agent must be able to tell "I broke it" from "it was already broken". One idempotent command (`setup`, by the project's own runner) in a fresh worktree:
1. checks tools and versions, says clearly what is missing (for example, Docker is not running);
2. installs dependencies from the lock file;
3. creates the local env file only if it does not exist, never with production secrets;
4. gives this worktree its own ports, database and container project name, so parallel worktrees do not collide (see "Ports by slot");
5. starts services, applies migrations, loads test data including the users from `aad:accounts`;
6. makes one real request to the running system, with a time limit;
7. prints `baseline: green`, or stops with a non-zero code and the next step.

The project has such a command: use it. It does not: the run's first task builds it, and it goes into `aad:commands`. Prove it: run it twice, and in two worktrees at once. Not worth it for a library or a single script: a command that installs and tests is enough.

### Ports by slot
The default way to do step 4 when the project has none. A slot is a number for each worktree; every host port = default port + slot.
- The main working copy has slot 0 and keeps the default ports. A new worktree takes the first free number from 1; a slot is free when its folder no longer exists.
- The list (slot, path) is a file in the shared git folder (`git rev-parse --git-common-dir`), so all worktrees see it. Take a lock while changing it (`mkdir` is atomic).
- The script writes the ports, the URLs built from them and the container project name (the folder name) into the local env file of the worktree. An existing env file is not overwritten.
- Shift **every** port that listens on the host, metrics and debug ports too. If two default ports are close together (9090 and 9091), slots overlap: move one default or use a step of 10. The dev server must fail on a busy port, not silently take another.
- Print the slot and the addresses at the end, and write them in `run.md`.

Only a web client without services: the dev server port is enough (`PORT=3001`).

## Quality gates
- Fast ones (seconds) after every edit or before a commit, slow ones before review. One tool for one job.
Checks that stop a bad change without anybody reading it. Look at what the project already runs, then propose only what is missing and fits; new dependencies need the user's OK.
- JS/TS: strict `tsc --noEmit`, a linter, Knip (unused files, exports, dependencies), dependency-cruiser (forbidden imports, cycles). Other stacks: https://github.com/mokevnin/dev-quality-gates.
- Each gate returns a non-zero code. **Prove it can fail**: break the rule once, see it fail, revert.
- Old violations go to a baseline, so that only new ones fail. Do not fix them in this task.
- Write each gate as a row in `aad:commands` of `SETUP.md`. The run executes all of them on the final commit.

## Secrets
Values live in the macOS Keychain, by project and environment. Documents, prompts, commits, logs and screenshots contain names only.

| Need | Command (`$AAD/secret.sh`) |
|---|---|
| User adds a value, in their own terminal | `secret.sh set shop/test ADMIN_PASSWORD` (hidden) or `--paste` from the clipboard |
| New test user password | `secret.sh generate shop/test USER_PASSWORD` |
| Is everything there | `secret.sh has shop/test ADMIN_PASSWORD API_KEY` |
| Use in a command | `secret.sh run shop/test API_KEY -- npm test` |
| App needs a `.env` | `secret.sh dotenv shop/test .env API_KEY` (only a git-ignored file) |
| Before finishing | `secret.sh scan shop/test <repo> <base>` |

- Give the user the ready list of `set` commands with full paths. Never ask them to paste a secret into the chat. If they do, do not repeat it; ask them to store it and replace it at the source.
- Do not read a value to look at it, and do not call `security ... -w` yourself.
- **Browser login:** a script reads the password from the environment (`secret.sh run ... -- npx playwright test`) and saves the session to a git-ignored file, which later checks reuse. Typing a password through a browser tool puts it in the conversation: only for a throwaway test account, never otherwise.
- `prod` asks for confirmation in the user's terminal; an unattended agent cannot use it. Do not work around that.
- SSH keys stay in `~/.ssh` and the agent; write only the alias.
- A profile may name Keychain entries that already exist. Reuse them; do not copy.
- Not on macOS (CI, server): use that platform's secret store with the same names.
