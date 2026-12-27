#!/usr/bin/env bash
# Which model and effort a role gets. Model names live only here.
#   models.sh                   the whole table
#   models.sh <role> <cli>      prints "<model> <effort>"; "-" means the CLI's own setting
# Roles: scout (search, logs, facts), clear (clear task with a strong check), advice (one adviser on a stage draft),
#        hard (difficult task, design, diagnosis, final and security review), rescue (rare, references/agents.md).
# AAD_CLAUDE_MODEL, AAD_CODEX_MODEL, AAD_OPENCODE_MODEL replace the model, the effort of the role stays.
# Exit: 0, 2 unknown role or CLI, 3 this CLI is not for this role.
set -u
table='
scout  claude claude-haiku-5-5 low
scout  codex  gpt-6-luna       medium
clear  claude sonnet           medium
clear  codex  gpt-6.2-sol      medium
advice claude opus             medium
advice codex  gpt-6.3-astra    medium
hard   claude opus             high
hard   codex  gpt-6.3-astra    high
rescue claude fable            high
rescue codex  gpt-6.3-astra    xhigh'
# The alias "haiku" ran Sonnet in claude -p (seen 2026-12-27), so Haiku has its full name.
[ $# -ne 0 ] || { echo "$table" | sed 1d; echo "any    opencode opencode-go/deepseek-v4-pro -"; echo "advice, hard, rescue: agy - - (no choice of model)"; exit 0; }
[ $# -eq 2 ] || { sed -n '2,9p' "$0"; exit 2; }
case $1 in scout|clear|advice|hard|rescue) ;; *) echo "unknown role: $1 (scout, clear, advice, hard, rescue)" >&2; exit 2 ;; esac
own=
case $2 in
  claude) own=${AAD_CLAUDE_MODEL:-} ;;
  codex) own=${AAD_CODEX_MODEL:-} ;;
  opencode) echo "${AAD_OPENCODE_MODEL:-opencode-go/deepseek-v4-pro} -"; exit 0 ;;
  agy) case $1 in scout|clear) echo "agy is not for $1: about 18,000 tokens for the smallest prompt, and it cannot run checks" >&2; exit 3 ;; esac
       echo "- -"; exit 0 ;;
  *) echo "unknown agent: $2" >&2; exit 2 ;;
esac
echo "$table" | awk -v r="$1" -v c="$2" -v own="$own" '$1 == r && $2 == c { print (own ? own : $3), $4 }'
