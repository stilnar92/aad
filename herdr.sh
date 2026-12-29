#!/usr/bin/env bash
# Runs an executor in a Herdr terminal, where the user can watch it, answer it and correct it. Used by delegate.sh and review.sh.
#   herdr.sh on                       exit 0: this session runs in Herdr (AAD_HERDR=0 turns it off)
#   herdr.sh agent <claude|codex> <worktree> <task> <step> <model> <effort> <prompt-file> <answer-file> <usage-file> <error-file>
#   herdr.sh show <name> <answer-file> <error-file> <command...>      a program without a conversation (agy): only to look at
#   herdr.sh close <worktree>         after acceptance: ends the terminal of this worktree
# The terminal of a worktree is remembered in its git folder (aad-terminal). It stays open until "close".
# AAD_CONTINUE=1: the prompt goes to that terminal, if it is alive. AAD_ATTACH=1: nothing is sent, only waits for its report again.
# Seconds: AAD_TASK_TIMEOUT (3600, without the time it waits for a person), AAD_STALL (600: no new text and no changed file, says so once,
# stops nothing), AAD_ASK (1800: how long to wait for a person). Lines for the coordinator go to stderr.
# Exit of agent: 0 report is there, 124 timeout, 5 waits for a person, 6 stopped without a report, 7 not started (use the old way), 2 usage.
set -u
note() { # one notification for the user
  echo "HERDR $*" >&2
  [ -n "${AAD_QUIET:-}" ] || ! command -v osascript >/dev/null ||
    osascript -e 'on run a' -e 'display notification (item 1 of a) with title "aad"' -e 'end run' "$*" >/dev/null 2>&1
}
clean=(env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN -u OPENAI_API_KEY -u CODEX_API_KEY -u GEMINI_API_KEY -u GOOGLE_API_KEY)
# hc does not pass our environment on
for v in AAD_DELEGATE AAD_REVIEW GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0; do [ -z "${!v:-}" ] || clean+=("$v=${!v}"); done
named() { printf %s "$1" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9' '-' | sed -E 's/-+/-/g; s/^-//' | cut -c1-26 | sed 's/-$//'; }
get() { hc get "$1" --json 2>/dev/null; }
saved() { sed -n "s/^$1=//p" "$file" 2>/dev/null; }
alive() { # the remembered terminal lives and still belongs to this worktree
  term=$(saved terminal); [ -n "$term" ] && [ "$(get "$term" | jq -r 'select(.state == "live") | .labels["aad.worktree"] // empty')" = "$wt" ]
}

case ${1:-} in
on) [ "${AAD_HERDR:-1}" != 0 ] && [ -n "${HC_TERMINAL_ID:-}" ] && command -v hc >/dev/null && command -v jq >/dev/null; exit ;;
close)
  [ $# -eq 2 ] && wt=$(cd "$2" 2>/dev/null && pwd -P) && file=$(git -C "$wt" rev-parse --absolute-git-dir)/aad-terminal || exit 2
  if alive; then hc kill "$term" >/dev/null && hc rm "$term" >/dev/null && echo "closed $term"; else echo "no open terminal for $wt"; fi
  rm -f "$file"; exit 0 ;;
show)
  [ $# -ge 5 ] || exit 2
  name=$(named "$2")-$$; name=${name: -32}; out=$3; err=$4; shift 4
  t=$(hc run --bg --no-notify --name "$name" --cwd "$PWD" --label aad.show=1 --json -- "${clean[@]}" \
    bash -c 'o=$1 e=$2; shift 2; "$@" 2>"$e" </dev/null | tee "$o"; exit "${PIPESTATUS[0]}"' _ "$out" "$err" "$@" 2>/dev/null | jq -r '.address // empty')
  [ -n "$t" ] || exit 7
  trap 'hc kill "$t" >/dev/null 2>&1; hc rm "$t" >/dev/null 2>&1; exit 130' TERM INT
  while s=$(get "$t") && [ "$(jq -r .state <<< "$s")" = live ]; do sleep "${AAD_POLL:-3}" & wait $!; done
  code=$(jq -r '.exit_code // 1' <<< "${s:-null}" 2>/dev/null); hc rm "$t" >/dev/null 2>&1
  exit "${code:-1}" ;;
agent) [ $# -eq 11 ] || { sed -n '2,13p' "$0"; exit 2; } ;;
*) sed -n '2,13p' "$0"; exit 2 ;;
esac

who=$2 wt=$3 task=$4 step=$5 model=$6 effort=$7 prompt=$8 out=$9; shift 9; raw=$1 err=$2
file=$(git -C "$wt" rev-parse --absolute-git-dir)/aad-terminal
turn=0; t0=$(date -u +%Y-%m-%dT%H:%M:%S)
if alive; then
  [ "$(saved who) $(saved model) $(saved effort)" = "$who $model $effort" ] ||
    { echo "terminal $term of $(saved who), $(saved model) is still open in this worktree: herdr.sh close first" >> "$err"; exit 6; }
  [ -n "${AAD_CONTINUE:-}${AAD_ATTACH:-}" ] || { echo "terminal $term is still open in this worktree: AAD_CONTINUE=1 for a correction, or herdr.sh close" >> "$err"; exit 6; }
elif [ -n "${AAD_ATTACH:-}" ]; then echo "no open terminal to wait for" >> "$err"; exit 6
else term=; fi

if [ -n "${AAD_ATTACH:-}" ]; then
  report=$(saved report); session=$(saved session); t0=$(saved start); turn=$(saved turn)
else
  box=$(mktemp -d "${TMPDIR:-/tmp}/aad-report.XXXXXX") || exit 2; box=$(cd "$box" && pwd -P); report=$box/report.md
  text="$(cat "$prompt")

Write the final report to the file $report (outside the worktree, this one file is allowed), as the very last thing you do. Its last line is exactly: END OF REPORT
The user can see this terminal and may write to you here. Follow them inside the scope of the brief and put their words and what you changed because of them in the report. What they ask outside the scope goes in the report, not in the code. A decision that only a person can make and that blocks everything left: ask it here with 2-4 options, then wait; do not guess."
  if [ -n "$term" ]; then
    session=$(saved session); turn=$(get "$term" | jq -r '.turn // 0')
    hc send "$term" "$text" >/dev/null 2>>"$err" || exit 6
  else
    session=$(uuidgen | tr 'A-Z' 'a-z')
    case $who in
      claude) cmd=(claude --model "$model" --effort "$effort" --permission-mode auto --session-id "$session" "$text") ;;
      codex) cmd=(codex --no-daemon -m "$model" -c "model_reasoning_effort=\"$effort\"" -s workspace-write -a never --add-dir "$box" -C "$wt" "$text") ;;
      *) exit 2 ;;
    esac
    # A readable name; taken already: with a number
    for name in "$(named "$task-$step")" "$(named "$task-$step")-$((RANDOM % 1000))"; do
      term=$(hc run --bg --name "$name" --cwd "$wt" --label "aad.task=$task" --label "aad.step=$step" --label "aad.worktree=$wt" --json \
        -- "${clean[@]}" "${cmd[@]}" 2>>"$err" | jq -r '.address // empty')
      [ -z "$term" ] || break
    done
    [ -n "$term" ] || { rm -rf "$box"; exit 7; }
  fi
  printf '%s\n' "terminal=$term" "who=$who" "model=$model" "effort=$effort" "session=$session" "report=$report" "start=$t0" "turn=$turn" > "$file"
fi
echo "HERDR $who works in terminal $term ($task $step)" >&2

usage() { # tokens since t0, in the form that usage.sh reads; nothing found: unknown
  local f
  if [ "$who" = claude ]; then
    f=$(ls "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"$session".jsonl 2>/dev/null | head -1); [ -n "$f" ] || return
    jq -cs --arg t "$t0" '[.[] | select(.type == "assistant" and .message.usage != null and .timestamp >= $t)] | group_by(.message.id) | map(last.message)
      | select(length > 0) | {usage: (map(.usage) | {input_tokens: (map(.input_tokens // 0) | add), output_tokens: (map(.output_tokens // 0) | add),
          cache_creation_input_tokens: (map(.cache_creation_input_tokens // 0) | add), cache_read_input_tokens: (map(.cache_read_input_tokens // 0) | add)}),
         modelUsage: (map({(.model): {}}) | add)}' "$f" 2>/dev/null > "$raw"
  else
    f=$(find "${CODEX_HOME:-$HOME/.codex}/sessions" -name '*.jsonl' -mtime -2 -exec grep -lF "$report" {} + 2>/dev/null | head -1); [ -n "$f" ] || return
    jq -cs --arg t "$t0" '[.[] | select(.payload.type? == "token_count" and .payload.info != null) | {at: .timestamp, u: .payload.info.total_token_usage}]
      | (map(select(.at < $t)) | last.u // {}) as $a | (last.u // empty) as $b
      | {type: "turn.completed", usage: ($b | with_entries(select(.value | type == "number") | .value -= ($a[.key] // 0)))}' "$f" 2>/dev/null > "$raw"
  fi
}
finish() { usage; exit "$1"; }
trap 'hc interrupt "$term" >/dev/null 2>&1; exit 130' TERM INT   # as before: stopping the script stops the work
# Letters only: a running clock or a counter is not progress
look() { { hc read --lines 0 "$term" 2>/dev/null | perl -CS -pe 's/[\d.,]+\s*[a-z]{0,2}\b//g; s/[^\p{L}]//g'
  git -C "$wt" status --porcelain; git -C "$wt" diff HEAD; git -C "$wt" ls-files -o --exclude-standard -z | (cd "$wt" && xargs -0 shasum 2>/dev/null); } | shasum; }
complete() { grep -v '^[[:space:]]*$' "$report" 2>/dev/null | tail -1 | grep -qx '[[:space:]]*END OF REPORT[[:space:]]*'; }

busy=0 asked=0 quiet=0 still=0 told=; last=; seen=; poll=${AAD_POLL:-5}; prev=$(date +%s)
while :; do
  sleep "$poll" & wait $!
  now=$(date +%s); d=$((now - prev)); prev=$now
  s=$(get "$term"); state=$(jq -r '.state // "gone"' <<< "${s:-null}" 2>/dev/null); st=$(jq -r '.status.state // "none"' <<< "${s:-null}" 2>/dev/null)
  now_turn=$(jq -r '.turn // 0' <<< "${s:-null}" 2>/dev/null)
  if [ "$state" != live ]; then
    # One failed question to hc is not the end of the terminal
    if [ -z "$s" ] && [ $quiet -lt 60 ]; then quiet=$((quiet + d)); continue; fi
    complete && { sed '/^[[:space:]]*END OF REPORT[[:space:]]*$/d' "$report" > "$out"; finish 0; }
    echo "the terminal $term was closed before the report" >> "$err"; finish 6
  fi
  if [ "$st" = blocked ]; then
    quiet=0; asked=$((asked + d))
    [ "$seen" = blocked ] || note "$task $step: $who needs your answer in terminal $term ($(jq -r '.status.msg // .status.kind // "question"' <<< "$s" | cut -c1-80))"
    seen=blocked
    [ $asked -lt "${AAD_ASK:-1800}" ] || { echo "waits for the user in terminal $term; after the answer: AAD_ATTACH=1" >> "$err"; finish 5; }
    continue
  fi
  seen=$st; asked=0; busy=$((busy + d))
  case $st in
    idle|done|error)
      if [ "$now_turn" -gt "$turn" ] || [ "$st" = error ]; then
        complete && { sed '/^[[:space:]]*END OF REPORT[[:space:]]*$/d' "$report" > "$out"; finish 0; }
        # The user may be typing a correction: give them a moment
        quiet=$((quiet + d))
        if [ $quiet -ge "${AAD_GRACE:-60}" ]; then
          [ "$st" != error ] || hc read --lines 0 "$term" 2>/dev/null | tail -30 >> "$err"
          echo "stopped ($st) without a finished report; look at terminal $term" >> "$err"; finish 6
        fi
      fi ;;
    none) quiet=0; [ $busy -lt "${AAD_START:-30}" ] || [ "$told" = start ] || { told=start; note "$task $step: $who has not started, look at terminal $term (it may ask whether to trust the folder)"; } ;;
    *) quiet=0; h=$(look)
      if [ "$h" != "$last" ]; then last=$h; still=0; else still=$((still + d)); fi
      [ $still -lt "${AAD_STALL:-600}" ] || [ "$told" = stall ] || { told=stall; note "$task $step: $who shows nothing new for $((still / 60)) min, look at terminal $term"; } ;;
  esac
  [ $busy -lt "${AAD_TASK_TIMEOUT:-3600}" ] || { hc interrupt "$term" >/dev/null 2>&1; echo "timeout; the terminal $term is stopped but open" >> "$err"; finish 124; }
done
