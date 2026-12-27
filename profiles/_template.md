# Profile: <name>

match-remote: <part of the origin URL, for example git.example.com>
match-path: <parent folder of the repos, for example ~/work/example; used only where there is no origin>

Rules shared by a group of repos. Copy this file to `profiles/<name>.md`; the name goes into `profile:` of `stages.md`.
Point to existing skills and configs, do not copy them. No secret values. A profile may add or tighten rules; it cannot drop a stage, an approval or a guard rule. Delete sections that have nothing to say. One repo only: use its `tasks/SETUP.md` instead of a profile.

## Task source
Where a task comes from, what to read, what `/aad spec` without an argument does.

## Repo and task directory
How to find the repo for a task, the form of `<ID>`, whether `tasks/` may be committed.

## Git and worktrees
Base branch, allowed and forbidden remotes, branch names, how a worktree is made.

## Setup and logins
Where commands, addresses, test accounts and names of secrets come from.

## Design
Medium of the mockups and how the built screens are compared with them.

## Finish line
Usual finish line by mode and the `allow:` it needs.

## Writes to other systems
Exactly which writes are allowed, by whom, in which language.

## Release
What `/aad release` may do and what it never does.
