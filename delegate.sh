#!/usr/bin/env bash
# Gives one task to an agent of any provider, with write access to one worktree.
#   delegate.sh <claude|codex|opencode|agy> <worktree> <prompt-file> <output-file> <tasks-dir> [task-dir]
# tasks-dir holds SETUP.md and KNOWLEDGE.md; the delegate reads them there. task-dir: where usage.tsv records the tokens.
# Must be a linked worktree on a branch, clean at the start. The delegate edits; the coordinator checks and commits.
# Limits: AAD_TASK_TIMEOUT seconds (default 3600). AAD_ROLE: clear, hard (default), rescue ...: model and effort, models.sh.
# AAD_CONTINUE=1: a correction of unfinished work, uncommitted changes in the worktree are allowed.
# In Herdr, claude and codex work in a terminal that the user can watch and answer (herdr.sh; AAD_HERDR=0: hidden as before). It stays open
# for corrections until "herdr.sh close <worktree>". AAD_ATTACH=1: sends nothing, waits again for the report of an open terminal.
# The delegate cannot git push (githooks/pre-push). A delegate that is out of limit is not started (limits.sh).
# Exit: 0 finished, 3 not performed, 2 usage.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 5 ] || [ $# -eq 6 ] || { sed -n '2,12p' "$0"; exit 2; }
who=$1; prompt=$3; limit=${AAD_TASK_TIMEOUT:-3600}
case $who in claude|codex|opencode|agy) ;; *) echo "unknown agent: $who"; exit 2 ;; esac
wt=$(cd "$2" 2>/dev/null && pwd -P) || { echo "no such directory: $2"; exit 2; }
[ -s "$prompt" ] || { echo "empty prompt file: $prompt"; exit 2; }
tasks=$(cd "$5" 2>/dev/null && pwd -P) || { echo "no such directory: $5"; exit 2; }
task=${6:--}; [ "$task" = - ] || task=$(cd "$6" 2>/dev/null && pwd -P) || { echo "no such directory: $6"; exit 2; }
out=$(cd "$(dirname "$4")" 2>/dev/null && pwd -P)/$(basename "$4"); [ -d "$(dirname "$4")" ] || { echo "no directory for $4"; exit 2; }
none() { echo "NOT PERFORMED ($who): $*" | tee "$out"; exit 3; }
command -v "$who" >/dev/null || none "CLI is not installed"
role=${AAD_ROLE:-hard}; pick=$("$here/models.sh" "$role" "$who" 2>&1) || { echo "$pick"; exit 2; }
read -r model effort <<< "$pick"
quota=$("$here/limits.sh" "$who") || none "$quota"
[ "$(git -C "$wt" rev-parse --absolute-git-dir 2>/dev/null)" != "$(cd "$wt" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd -P)" ] || none "$wt is a main working copy, not a linked worktree"
git -C "$wt" symbolic-ref -q HEAD >/dev/null || none "the worktree is not on a branch"
[ -n "${AAD_CONTINUE:-}${AAD_ATTACH:-}" ] || [ -z "$(git -C "$wt" status --porcelain)" ] || none "the worktree has uncommitted changes"
head=$(git -C "$wt" rev-parse HEAD); log=$(mktemp); trap 'rm -f "$log" "$log.out" "$log.raw" "$log.start" "$log.text"' EXIT
text="You are an executor with a brief from another agent; the task is already approved. Do only what the brief says, now: do not start /aad or another process, do not ask for approval; if you cannot finish, report the obstacle. Leave out correction blocks and other additions meant for a conversation with the user.

$(cat "$prompt")

First read $tasks/SETUP.md and $tasks/KNOWLEDGE.md (read-only; report new discoveries at the end, the coordinator records them). Change files only inside $wt. Do not commit, push, switch branches, deploy or touch other directories. Never print or write secret values; use them by name through secret.sh as SETUP.md describes. Finish with: what you changed, checks you ran with their results, what is not done, and what the next agent should know."
[ "$who" != agy ] || text="$text
Do not run any shell command, not even ls or git: it is refused and your turn ends. Use the file reading and editing tools. The coordinator runs the checks: list the ones to run.
Files in the repository:
$(git -C "$wt" ls-files | head -300)"
limited() { perl -e '
  my $s = shift; my $p = fork; die unless defined $p;
  if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
  $SIG{ALRM} = sub { kill "TERM", -$p; sleep 3; kill "KILL", -$p; waitpid $p, 0; exit 124 };
  $SIG{TERM} = $SIG{INT} = sub { kill "TERM", -$p; exit 130 };
  alarm $s; waitpid $p, 0; exit($? & 127 ? 1 : $? >> 8)' "$limit" "$@"; }
# Subscription logins only: API keys in the environment could switch to paid billing.
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN OPENAI_API_KEY CODEX_API_KEY GEMINI_API_KEY GOOGLE_API_KEY
export AAD_DELEGATE=1 GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0="$here/githooks"
work() { git -C "$wt" rev-parse HEAD; git -C "$wt" status --porcelain --untracked-files=all; git -C "$wt" diff HEAD; git -C "$wt" ls-files -o --exclude-standard -z | (cd "$wt" && xargs -0 shasum 2>/dev/null); }
before=$(work | shasum)
cd "$wt" || exit 2
: > "$log.start"; : > "$log.raw"; t0=$(date +%s)
# Runs in the background and is waited for, so that stopping this script reaches it
herdr() { "$here/herdr.sh" "$@" & local p=$!; trap 'kill $p 2>/dev/null; wait $p; exit 130' TERM INT; wait $p; local c=$?; trap - TERM INT; return $c; }
seen=7
if "$here/herdr.sh" on; then
  step=$(basename "$out"); step=${step%.*}; name=$([ "$task" = - ] && basename "$wt" || basename "$task")
  case $who in
    claude|codex) printf '%s\n' "$text" > "$log.text"; herdr agent "$who" "$wt" "$name" "$step" "$model" "$effort" "$log.text" "$log.out" "$log.raw" "$log"; seen=$? ;;
    agy) herdr show "$name-$step-agy" "$log.out" "$log" "$here/agy-acp.sh" "$wt" "$text" accept-edits "$limit"; seen=$? ;;
  esac
  [ $seen -ne 7 ] || echo "Herdr did not start $who, it runs hidden: $(tail -c 300 "$log" 2>/dev/null)"
fi
if [ $seen -ne 7 ]; then code=$seen; else
[ -z "${AAD_ATTACH:-}" ] || none "AAD_ATTACH works only in Herdr"
case $who in
  claude) limited claude -p "$text" --model "$model" --effort "$effort" --output-format json --permission-mode auto --permission-prompts none </dev/null >"$log.raw" 2>"$log" ;;
  codex) limited codex exec --json -m "$model" --effort "$effort" -s workspace-write -C "$wt" -o "$log.out" "$text" </dev/null >"$log.raw" 2>"$log" ;;
  opencode) limited opencode run --auto -m "$model" "$text" </dev/null >"$log.out" 2>"$log" ;;
  agy) limited "$here/agy-acp.sh" "$wt" "$text" accept-edits "$limit" </dev/null >"$log.out" 2>"$log" ;;
esac
code=$?
"$here/answer.sh" "$who" "$log.raw" "$log.out" "$log"
fi
case $code in 0) res=ok; [ "$(work | shasum)" != "$before" ] || res="ok, no changes" ;; 124) res=timeout ;; 5) res="waits for the user" ;; *) res="exit $code" ;; esac
used=$("$here/usage.sh" add "$task" "$(basename "$out")" "$role" "$who" "$model" "$effort" $(($(date +%s) - t0)) "$res" "$([ "$who" = agy ] && echo "$log" || echo "$log.raw")")
[ $code -eq 0 ] || "$here/limits.sh" note "$who" "$log.start" "$log"
[ $code -ne 124 ] || none "timeout after ${limit}s; partial changes are left in $wt"
[ $code -ne 5 ] || none "$(tail -1 "$log"); partial changes are left in $wt"
[ $code -eq 0 ] || none "exit $code: $(tail -c 600 "$log")"
{ echo "<!-- agent: $who; $used; base: $head; $(date '+%Y-%m-%d %H:%M') -->"; cat "$log.out"; } >"$out" || { echo "cannot write $out"; exit 1; }
[ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || echo "WARNING: $who created commits, review them"
[ "$res" = ok ] || echo "WARNING: $who changed no files, read its answer: it may have stopped with a question"
echo "OK $who -> $out ($used)"; git -C "$wt" status --short
