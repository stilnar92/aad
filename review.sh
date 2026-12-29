#!/usr/bin/env bash
# Runs one reviewer in a disposable worktree and saves its answer.
#   review.sh <claude|codex|opencode|agy> <repo> <commit> <prompt-file> <output-file> [task-dir [base]]
# The prompt may use @TASK@ (copy of task-dir with SETUP.md, KNOWLEDGE.md, SYSTEM.md), @REPO@ (the worktree), @COMMIT@
# and, when base is given, @DIFF@ (a file with git diff base..commit, for reviewers that cannot run commands).
# Limits: AAD_REVIEW_TIMEOUT seconds (default 900, agy 1800). AAD_ROLE: advice, hard (default), rescue ...: model and effort, models.sh.
# Tokens go to usage.tsv in task-dir (AAD_USAGE: another directory).
# AAD_WEB=1: web search for Codex (research). A reviewer that is out of limit is not started (limits.sh).
# Output in <task-dir>/advice/: advice for a stage; the caller may go on writing in task-dir meanwhile.
# Exit: 0 reviewed, 3 not performed, 2 usage.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 5 ] || { sed -n '2,12p' "$0"; exit 2; }
who=$1; commit=$3; prompt=$4; task=${6:-}; base=${7:-}
repo=$(cd "$2" 2>/dev/null && pwd -P) || { echo "no such directory: $2"; exit 2; }
out=$(cd "$(dirname "$5")" 2>/dev/null && pwd -P)/$(basename "$5"); [ -d "$(dirname "$5")" ] || { echo "no directory for $5"; exit 2; }
usage=${AAD_USAGE:-${task:--}}; [ "$usage" = - ] || usage=$(cd "$usage" 2>/dev/null && pwd -P) || { echo "no such directory: ${AAD_USAGE:-$task}"; exit 2; }
limit=${AAD_REVIEW_TIMEOUT:-$([ "$who" = agy ] && echo 1800 || echo 900)}
case $who in claude|codex|opencode|agy) ;; *) echo "unknown reviewer: $who"; exit 2 ;; esac
none() { echo "NOT PERFORMED ($who): $*" | tee "$out"; exit 3; }
[ -s "$prompt" ] || { echo "empty prompt file: $prompt"; exit 2; }
command -v "$who" >/dev/null || none "CLI is not installed"
role=${AAD_ROLE:-hard}; pick=$("$here/models.sh" "$role" "$who" 2>&1) || { echo "$pick"; exit 2; }
read -r model effort <<< "$pick"
quota=$("$here/limits.sh" "$who") || none "$quota"
sha=$(git -C "$repo" rev-parse --verify "$commit^{commit}" 2>/dev/null) || none "unknown commit $commit"

box=$(mktemp -d "${TMPDIR:-/tmp}/aad-review.XXXXXX") || exit 2
wt=$box/repo
cleanup() { git -C "$repo" worktree remove --force "$wt" >/dev/null 2>&1; rm -rf "$box"; git -C "$repo" worktree prune; }
trap cleanup EXIT; trap 'exit 130' INT TERM
git -C "$repo" worktree add --quiet --detach "$wt" "$sha" 2>"$box/err" || none "worktree: $(cat "$box/err")"
wt=$(cd "$wt" && pwd -P)
if [ -n "$task" ]; then
  mkdir -p "$wt/.aad-review" && cp -R "$task/." "$wt/.aad-review/" || none "cannot copy $task"
  rm -rf "$wt/.aad-review/advice" "$wt/.aad-review/advice.md" "$wt/.aad-review/usage.tsv"   # advisers must not see each other's answers
  for f in "$wt"/.aad-review/diagrams/*.excalidraw; do [ ! -f "$f" ] || "$here/diagram.sh" text "$f" > "${f%.excalidraw}.txt" 2>/dev/null; done
  for f in SETUP.md KNOWLEDGE.md SYSTEM.md; do [ ! -f "$task/../$f" ] || cp "$task/../$f" "$wt/.aad-review/$f"; done
  # Current behaviour may live in the project docs (aad:docs-map); the reviewer always finds it as SYSTEM.md
  f=$("$here/docs-map.sh" "$task/.." behaviour); f=$(git -C "$task" rev-parse --show-toplevel 2>/dev/null)/${f:-none}
  [ ! -f "$f" ] || cp "$f" "$wt/.aad-review/SYSTEM.md"
fi
if [ -n "$base" ]; then
  mkdir -p "$wt/.aad-review"
  { git -C "$repo" diff --stat "$base..$sha" && git -C "$repo" diff --no-ext-diff "$base..$sha"; } >"$wt/.aad-review/diff.patch" 2>"$box/err" || none "diff: $(cat "$box/err")"
fi
text=$(cat "$prompt"); text=${text//@TASK@/.aad-review}; text=${text//@DIFF@/.aad-review/diff.patch}; text=${text//@REPO@/$wt}; text=${text//@COMMIT@/$sha}
text="You are a reviewer with a brief from another agent. Do only what the brief says: do not start /aad or another process, and leave out correction blocks and other additions meant for a conversation with the user.

$text

Use your file reading and search tools; shell commands may be refused, then go on without them. Put the whole answer in your reply, not in a separate file. End with this exact line when you are finished: END OF REVIEW"
# A refused command ends agy's turn with an empty answer, so it must not try one.
[ "$who" != agy ] || text="$text

Important: do not run any shell command, not even ls or git: it is refused and your turn ends. Use only the file reading and search tools. Files prepared for you:
$(cd "$wt" && find .aad-review -type f 2>/dev/null | sort)
Files in the repository:
$(git -C "$wt" ls-files | head -300)"
skip=(":(top,exclude,glob)**/usage.tsv")   # another launch may record its tokens meanwhile
if [ -n "$task" ] && [ "$(dirname "$out")" = "$(cd "$task" && pwd -P)/advice" ]; then
  p=$(git -C "$task" rev-parse --show-prefix 2>/dev/null); [ -z "$p" ] || skip+=(":(top,exclude)${p%/}")
fi
state() { (cd "$1" && git rev-parse HEAD && git status --porcelain=v1 --untracked-files=all -- :/ ${skip[@]+"${skip[@]}"} && git diff HEAD -- :/ ${skip[@]+"${skip[@]}"} | shasum
  [ ! -d .aad-review ] || find .aad-review -type f -exec shasum {} + | sort) 2>/dev/null; }
before=$(state "$wt"); main=$(state "$repo")

# macOS has no timeout(1): run in its own process group and kill the group on alarm.
limited() { perl -e '
  my $s = shift; my $p = fork; die unless defined $p;
  if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
  $SIG{ALRM} = sub { kill "TERM", -$p; sleep 3; kill "KILL", -$p; waitpid $p, 0; exit 124 };
  $SIG{TERM} = $SIG{INT} = sub { kill "TERM", -$p; exit 130 };
  alarm $s; waitpid $p, 0; exit($? & 127 ? 1 : $? >> 8)' "$limit" "$@"; }

# Subscription logins only: API keys in the environment could switch to paid billing.
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN OPENAI_API_KEY CODEX_API_KEY GEMINI_API_KEY GOOGLE_API_KEY
export AAD_REVIEW=1   # no reminders about unfinished tasks for a reviewer (next.sh)
cd "$wt" || exit 2
: > "$box/start"; t0=$(date +%s); shown=7   # 7: not in Herdr
case $who in
  claude) limited claude -p "$text" --model "$model" --effort "$effort" --output-format json --permission-mode dontAsk --permission-prompts none --no-session-persistence \
            --strict-mcp-config --tools "Read,Grep,Glob,Bash" \
            --allowedTools "Read" "Grep" "Glob" "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" \
            </dev/null >"$box/log" 2>"$box/err" ;;
  codex) limited codex exec --json -m "$model" --effort "$effort" ${AAD_WEB:+--web-search live} -s read-only --ephemeral -C "$wt" -o "$box/out" "$text" </dev/null >"$box/log" 2>"$box/err" ;;
  opencode) limited opencode run --agent plan --archived -m "$model" "$text" </dev/null >"$box/out" 2>"$box/err" ;;
  agy) # in Herdr the user can see it work (herdr.sh); it answers nobody
    if "$here/herdr.sh" on; then
      "$here/herdr.sh" show "$(basename "${task:-review}")-$(basename "${out%.*}")" "$box/out" "$box/err" "$here/agy-acp.sh" "$wt" "$text" plan "$limit" & p=$!
      trap "kill $p 2>/dev/null; wait $p; exit 130" INT TERM; wait $p; shown=$?; trap "exit 130" INT TERM
    fi
    [ $shown -ne 7 ] || limited "$here/agy-acp.sh" "$wt" "$text" plan "$limit" </dev/null >"$box/out" 2>"$box/err" ;;
esac
code=$?; [ $shown -eq 7 ] || code=$shown
cd / || exit 2
"$here/answer.sh" "$who" "$box/log" "$box/out" "$box/err"
case $code in 0) grep -q "END OF REVIEW" "$box/out" 2>/dev/null && res=ok || res=incomplete ;; 124) res=timeout ;; *) res="exit $code" ;; esac
used=$("$here/usage.sh" add "$usage" "$(basename "$out")" "$role" "$who" "$model" "$effort" $(($(date +%s) - t0)) "$res" "$([ "$who" = agy ] && echo "$box/err" || echo "$box/log")")
if [ $code -ne 0 ] || ! grep -q "END OF REVIEW" "$box/out" 2>/dev/null; then
  "$here/limits.sh" note "$who" "$box/start" "$box/err"
fi
note=
[ "$(state "$wt")" = "$before" ] || note="WARNING: $who changed files in its disposable copy"
[ "$(state "$repo")" = "$main" ] || note="$note WARNING: the main repo changed during the review, check git status"
[ $code -ne 124 ] || none "timeout after ${limit}s: $(tail -c 600 "$box/out" 2>/dev/null) $(tail -c 600 "$box/err" 2>/dev/null)"
[ $code -eq 0 ] || none "exit $code: $(tail -c 600 "$box/err")"
[ -n "$(tr -d '[:space:]' <"$box/out" 2>/dev/null)" ] || none "empty answer: $(tail -c 600 "$box/err")"
grep -v '^[[:space:]]*$' "$box/out" | tail -3 | grep -q "END OF REVIEW" || none "stopped before finishing: $(tail -c 400 "$box/out") $(tail -c 400 "$box/err")"
{ echo "<!-- reviewer: $who; $used; commit: $sha; $(date '+%Y-%m-%d %H:%M') -->"; [ -z "$note" ] || echo "$note"; cat "$box/out"; } >"$out" || { echo "cannot write $out"; exit 1; }
[ -z "$note" ] || echo "$note"
echo "OK $who -> $out ($used)"
