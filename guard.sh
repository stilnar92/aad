#!/usr/bin/env bash
# Stops forbidden actions during an unattended run. A guard against drift, not a sandbox.
#   guard.sh on   <task-dir>   start of the run: approved files become read-only, the hook starts to refuse
#   guard.sh off  <task-dir>   end or pause (run.md must say so), or the user is back
#   guard.sh status <task-dir>
#   guard.sh hook              PreToolUse hook: tool call as JSON on stdin, exit 2 = refused
#   guard.sh session           SessionStart hook: after compaction says what to read again
# Subagents: no external actions at all, no edits of "shared:" files from spec.md.
# Allowed actions come from "allow:" in the approved spec.md: none | push, pr, merge, deploy, force-push
set -u
common() { (cd "$1" 2>/dev/null && d=$(git rev-parse --git-common-dir 2>/dev/null) && cd "$d" && pwd -P); }
approved() { sed -nE 's/^sha256: [0-9a-f]{64}  //p' "$1/approval.txt" 2>/dev/null; echo approval.txt; }
deny() { echo "aad guard: $* Not allowed in this run ($task/spec.md, allow: ${allow:-none}). Do not work around it: park the task and write it in run.md." >&2; exit 2; }

if [ "${1:-}" = session ]; then
  cwd=$(jq -r ".cwd // empty" 2>/dev/null); g=$(common "${cwd:-$PWD}") && [ -s "$g/aad-runs" ] || exit 0
  echo "An /aad run is active. The summary is not the contract. Before anything else read again: ~/.claude/skills/aad/SKILL.md, references/run-guide.md there, and run.md and spec.md in: $(tr "\n" " " < "$g/aad-runs"). Then check the agents and the external actions listed in run.md: they may still run or be finished."
  exit 0
fi
if [ "${1:-}" != hook ]; then
  [ $# -eq 2 ] || { sed -n '2,9p' "$0"; exit 2; }
  task=$(cd "$2" 2>/dev/null && pwd -P) || { echo "no such directory: $2"; exit 2; }
  git=$(common "$task") || { echo "not in a git repository: $task"; exit 2; }
  mark=$git/aad-runs
  case $1 in
    on) [ -s "$task/approval.txt" ] || { echo "not approved: $task"; exit 1; }
        grep -qxF "$task" "$mark" 2>/dev/null || echo "$task" >> "$mark"
        approved "$task" | while IFS= read -r f; do chmod a-w "$task/$f"; done
        echo "guard on: $task (allow: $(sed -n 's/^allow:[[:space:]]*//p' "$task/spec.md" | head -1))" ;;
    off) grep -qE '^- (State|Состояние): *(paused|finished|пауза|завершено)' "$task/run.md" 2>/dev/null || [ -t 0 ] ||
           { echo "run.md does not say 'paused' or 'finished'. Update it first."; exit 1; }
         if [ -f "$mark" ]; then grep -vxF "$task" "$mark" > "$mark.new"; mv "$mark.new" "$mark"; [ -s "$mark" ] || rm -f "$mark"; fi
         approved "$task" | while IFS= read -r f; do [ ! -e "$task/$f" ] || chmod u+w "$task/$f"; done
         echo "guard off: $task" ;;
    status) grep -qxF "$task" "$mark" 2>/dev/null && echo on || echo off ;;
    *) sed -n '2,9p' "$0"; exit 2 ;;
  esac
  case $1 in on|off) "$(dirname "$0")/time.sh" event "$task" "run-$1" >/dev/null 2>&1 || echo "WARN  time not recorded (time.sh event)" ;; esac
  exit 0
fi

command -v jq >/dev/null || { echo "aad guard: jq is missing, the call cannot be checked" >&2; exit 2; }
in=$(cat); tool=$(jq -r '.tool_name // empty' <<< "$in"); cwd=$(jq -r '.cwd // empty' <<< "$in"); [ -n "$cwd" ] || cwd=$PWD
file=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<< "$in")
cmd=$(jq -r '.tool_input.command // empty' <<< "$in")
agent=${AAD_DELEGATE:-$(jq -r ".agent_id // empty" <<< "$in")}   # AAD_DELEGATE: set by delegate.sh
dirs=$cwd
if [ -n "$file" ]; then
  case $file in /*) ;; *) file=$cwd/$file ;; esac
  dirs=$(dirname "$file"); file=$(cd "$dirs" 2>/dev/null && pwd -P)/$(basename "$file")
elif [ -n "$cmd" ]; then
  # Every directory the command enters: cd X, git -C X
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    case $d in "~"*) d=$HOME${d#\~} ;; /*) ;; *) d=${dirs##*$'\n'}/$d ;; esac
    dirs=$dirs$'\n'$d
  done < <(printf '%s' "$cmd" | perl -0777 -ne 'while (/(?:\bcd|\s-C)\s+(?:"([^"]+)"|\x27([^\x27]+)\x27|([^\s;&|)]+))/g) { print(($1 // $2 // $3), "\n") }')
else exit 0; fi

tasks=''; main=''; first=1
while IFS= read -r d; do
  skip=''; [ -z "$first" ] || [ "$dirs" = "$cwd" ] || skip=1; first=''   # cwd does not count when the command names a directory
  g=$(common "$d") || continue
  [ -s "$g/aad-runs" ] || continue
  tasks=$tasks$(cat "$g/aad-runs")$'\n'
  [ -z "$skip" ] || continue
  # The main working copy, or a protected branch checked out in a worktree
  [ "$(cd "$d" && git rev-parse --absolute-git-dir)" != "$g" ] || main=1
  case $(git -C "$d" symbolic-ref -q --short HEAD) in main|master|prod|production|test|develop) main=1 ;; esac
done <<< "$dirs"
[ -n "$tasks" ] || exit 0

if [ -n "$cmd" ]; then
  # One command per line, without heredoc bodies and quoted text, unless a shell will run that text.
  plain=$(printf '%s' "$cmd" | perl -0777 -pe '
    s/\\\n/ /g;
    unless (/\b(?:ba|z|da)?sh\b[^\n;|&]*(?:\s-\w*c\b|<<)|\beval\b|\bhc\s+(?:run|exec|send)\b|\|\s*(?:ba|z)?sh\b/) {
      s/<<-?\s*(["\x27]?)(\w+)\1([^\n]*)\n.*?^\s*\2\s*$/$3/gms;
      s/"(?:\\.|[^"\\])*"/Q/gs; s/\x27[^\x27]*\x27/Q/gs }
    s/&&|\|\||[;|&()\x27"`]/\n/g')
  has() { printf '%s\n' "$plain" | grep -qE "$1"; }
  G='(^|[[:space:]])git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|-[^[:space:]]+))*[[:space:]]+'
fi
while IFS= read -r task; do
  [ -n "$task" ] || continue
  allow=$(sed -n 's/^allow:[[:space:]]*//p' "$task/spec.md" 2>/dev/null | head -1 | tr ',' ' ')
  [ -z "$agent" ] || allow="nothing for subagents, report to the coordinator"
  can() { [ -z "$agent" ] || return 1; case " $allow " in *" $1 "*) return 0 ;; esac; return 1; }
  if [ -n "$file" ]; then
    while IFS= read -r f; do [ "$file" != "$task/$f" ] || deny "$f is part of the approved document."; done < <(approved "$task")
    if [ -n "$agent" ]; then
      rel=${file#"$(cd "$(dirname "$file")" 2>/dev/null && cd "$(git rev-parse --show-toplevel)" && pwd -P)/"}
      while IFS= read -r f; do
        f=${f#./}; f=${f%/}; [ -n "$f" ] && [ "$f" != none ] || continue
        case $rel in "$f"|"$f"/*) deny "$f is a shared file, only the coordinator changes it." ;; esac
      done < <(sed -n "s/^shared:[[:space:]]*//p" "$task/spec.md" | head -1 | tr "," "\n" | sed "s/^[[:space:]\`]*//; s/[[:space:]\`]*\$//")
    fi
    continue
  fi
  ! has 'aad-guard-probe' || deny "Probe: the guard works."
  [ -z "$agent" ] || ! has "(^|[[:space:]])hc[[:space:]]+(run|exec|send|keys|machine|server)([[:space:]]|\$)" || deny "Starting or driving other terminals."
  if has "${G}push"; then
    can push || can merge || deny "git push."
    ! has "${G}push.*[[:space:]](-f|--force[^[:space:]]*|--mirror|--delete|-d|[+:][^[:space:]]+)([[:space:]]|\$)" || can force-push || deny "Force push or remote deletion."
    ! has "${G}push.*[[:space:]:/](main|master|prod|production)([[:space:]]|\$)" || can merge || deny "Push to a protected branch."
    ! has "${G}push.*([[:space:]:]|refs/heads/)(test|develop)([[:space:]]|\$)" || can merge || deny "Push to a shared branch."
    [ -z "$main" ] || ! has "${G}push([[:space:]]+-[^[:space:]]+)*([[:space:]]+[^[:space:]-][^[:space:]]*)?[[:space:]]*\$" || can merge || deny "Push from the main copy or a protected branch without naming the branch."
  fi
  ! has '(^|[[:space:]])(gh[[:space:]]+pr[[:space:]]+(create|ready)|glab[[:space:]]+mr[[:space:]]+create)' || can pr || deny "Opening a PR."
  ! has '(^|[[:space:]])(gh[[:space:]]+pr|glab[[:space:]]+mr)[[:space:]]+merge' || can merge || deny "Merging a PR."
  ! has "(^|[[:space:]])gh[[:space:]]+api[[:space:]].*/merges?([[:space:]]|\$)" || can merge || deny "Merging through the API."
  ! has "(^|[[:space:]])(cat|head|tail|less|more|grep|rg|sed|awk|source|\\.|cp|base64|strings)[[:space:]](.*[[:space:]/])?\\.env(\\.local|\\.production|\\.[^./[:space:]]+\\.local)?([[:space:]]|\$)" || deny "Reading .env: use secret.sh run, names are in .env.example."
  [ -z "$main" ] || ! has "${G}(merge|pull|rebase|cherry-pick|reset)([[:space:]]|\$)" || can merge || deny "Changing the main working copy or a protected branch."
  ! has '(^|[[:space:]])((npm|pnpm|yarn|bun|make|just|task)([[:space:]]+run)?[[:space:]]+[^[:space:]]*(deploy|release|publish)|(vercel|netlify|wrangler|fly|flyctl|firebase|serverless|sls|cdk|eas)[[:space:]]+([^[:space:]]+[[:space:]]+)?(deploy|submit|publish)|vercel[[:space:]].*--prod|kubectl[[:space:]]+(apply|delete|rollout|set|scale)|helm[[:space:]]+(install|upgrade|uninstall|rollback)|(terraform|tofu|pulumi)[[:space:]]+(apply|destroy|up)|ansible-playbook|docker[[:space:]]+(image[[:space:]]+)?push|gh[[:space:]]+(release[[:space:]]+create|workflow[[:space:]]+run))' || can deploy || deny "Deploy or publication."
done <<< "$(printf '%s' "$tasks" | sort -u)"
exit 0
