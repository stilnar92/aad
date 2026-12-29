#!/usr/bin/env bash
# Tests of herdr.sh and of how delegate.sh, review.sh and guard.sh use it, with a fake hc and fake CLIs. Usage: tests/herdr.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$root"' EXIT
mkdir "$root/bin" "$root/logs" "$root/cache" "$root/tmp" "$root/home"; jq=$(command -v jq)
export PATH=$root/bin:/usr/bin:/bin AAD_CACHE=$root/cache AAD_AGY_LOGS=$root/logs AAD_LIMITS_TIMEOUT=3 TMPDIR=$root/tmp ROOT=$root
export HC_TERMINAL_ID=t1 AAD_POLL=0.2 AAD_QUIET=1 AAD_GRACE=1 CLAUDE_CONFIG_DIR=$root/home CODEX_HOME=$root/home OPENAI_API_KEY=secret-key
[ -x /usr/bin/jq ] || ln -s "$jq" "$root/bin/jq"
unset AAD_ROLE AAD_USAGE AAD_CLAUDE_MODEL AAD_CODEX_MODEL AAD_OPENCODE_MODEL AAD_HERDR AAD_CONTINUE AAD_ATTACH AAD_ASK AAD_STALL AAD_TASK_TIMEOUT
n=0; bad=0
t() { # name, exit, text, command...
  local name=$1 want=$2 text=$3 o c; shift 3; o=$("$@" 2>&1); c=$?; n=$((n + 1))
  if [ $c = "$want" ] && grep -qE -- "$text" <<< "$o"; then echo "pass  $name"; else bad=$((bad + 1)); printf 'FAILED %s (exit %s)\n%s\n' "$name" $c "$o"; fi; }
for c in claude codex agy; do printf 'ok\t1\t5h 1%%\tresets later\n' > "$root/cache/$c"; printf '#!/bin/bash\necho hidden > "%s/hidden"\necho "{\\"result\\":\\"hidden run\\",\\"usage\\":{\\"input_tokens\\":5,\\"output_tokens\\":5}}"\n' "$root" > "$root/bin/$c"; chmod +x "$root/bin/$c"; done

# hc: $ROOT/plan has one status for each "get", the last one stays. "report" writes the finished report first.
cat > "$root/bin/hc" <<'HC'
#!/bin/bash
echo "$*" >> "$ROOT/hc.log"; cmd=$1; shift
report() { grep -oE '/[^ ]*/aad-report[^ ]*/report.md' "$ROOT/prompt" | tail -1; }
case $cmd in
run)
  [ ! -e "$ROOT/broken" ] || { echo "core is down" >&2; exit 1; }
  printf '%s\n' "$@" > "$ROOT/run.args"; printf '%s\n' "$@" > "$ROOT/prompt"; : > "$ROOT/live"; rm -f "$ROOT/shown" "$ROOT/turns"
  for a in "$@"; do case $a in aad.worktree=*) echo "${a#*=}" > "$ROOT/wt.path" ;; aad.show=1) : > "$ROOT/shown" ;; esac; done
  if [ -e "$ROOT/shown" ]; then while [ "$1" != -- ]; do shift; done; shift; "$@" > /dev/null; echo $? > "$ROOT/code"; fi
  echo '{"address":"t9"}' ;;
send) shift; printf '%s\n' "$*" > "$ROOT/prompt"; printf '%s\n' "$*" > "$ROOT/sent"; echo x >> "$ROOT/turns" ;;
get)
  [ ! -e "$ROOT/shown" ] || { echo "{\"address\":\"t9\",\"state\":\"finished\",\"exit_code\":$(cat "$ROOT/code")}"; exit; }
  [ -e "$ROOT/live" ] || { echo '{"error":{}}' >&2; exit 3; }
  s=$(head -1 "$ROOT/plan"); [ "$(wc -l < "$ROOT/plan")" -le 1 ] || sed -i.b 1d "$ROOT/plan"
  case $s in
    report) printf 'changed b\nEND OF REPORT\n' > "$(report)"; echo b >> "$(cat "$ROOT/wt.path")/b"; s=done ;;
    cut) echo 'half a report' > "$(report)"; s=done ;;
    closed) printf '{"address":"t9","state":"finished","labels":{}}\n'; exit ;;
  esac
  turn=$((1 + $(cat "$ROOT/turns" 2>/dev/null | wc -l))); [ "$s" != before ] || { s=idle; turn=0; }
  [ "$s" = none ] && st=null || st="{\"state\":\"$s\",\"msg\":\"which one?\"}"
  jq -n --arg w "$(cat "$ROOT/wt.path")" --argjson s "$st" --argjson u "$turn" '{address: "t9", state: "live", turn: $u, status: $s, labels: {"aad.worktree": $w}}' ;;
read) echo "Working 12s $RANDOM"; [ ! -e "$ROOT/moves" ] || LC_ALL=C tr -dc a-z < /dev/urandom | head -c 9 ;;
kill|rm) rm -f "$ROOT/live" ;;
esac
HC
chmod +x "$root/bin/hc"

git init -q "$root/repo"; g() { git -C "$root/repo" -c user.name=t -c user.email=t@t "$@"; }
k=$root/repo/tasks/SH-473; mkdir -p "$k"; echo a > "$root/repo/a"; g add a; g commit -qm a; echo look > "$root/p"; echo x > "$k/spec.md"
g worktree add -q -b w "$root/wt"
plan() { printf '%s\n' "$@" > "$root/plan"; }
fresh() { rm -f "$root/live" "$root/sent" "$root/hidden" "$root/hc.log" "$root/shown"; git -C "$root/wt" clean -qfd; rm -f "$(git -C "$root/wt" rev-parse --absolute-git-dir)/aad-terminal"; }
d() { local who=$1; shift; env "$@" "$aad/delegate.sh" "$who" "$root/wt" "$root/p" "$root/T-01.md" "$root/repo/tasks" "$k"; }

plan working working report
t "claude works in a terminal" 0 "HERDR claude works in terminal t9 \(SH-473 T-01\)" d claude A=1
t "its report is the answer" 0 "^changed b$" cat "$root/T-01.md"
t "without the last line" 1 "" grep -q "END OF REPORT" "$root/T-01.md"
t "not hidden" 1 "" test -e "$root/hidden"
t "readable name" 0 "^sh-473-t-01$" cat "$root/run.args"
t "label of the task" 0 "^aad.task=SH-473$" cat "$root/run.args"
t "label of the step" 0 "^aad.step=T-01$" cat "$root/run.args"
t "model of the role" 0 "^opus$" cat "$root/run.args"
t "keys are removed" 0 "^OPENAI_API_KEY$" cat "$root/run.args"
t "the key itself is not passed" 1 "" grep -q secret-key "$root/run.args"
t "push is blocked there too" 0 "^GIT_CONFIG_VALUE_0=.*/githooks$" cat "$root/run.args"
t "it is a delegate for the guard" 0 "^AAD_DELEGATE=1$" cat "$root/run.args"
t "the terminal stays open" 1 "" grep -q '^kill' "$root/hc.log"
t "recorded without tokens" 0 "T-01.md.hard.claude.opus.high.unknown.*ok$" tail -1 "$k/usage.tsv"

plan working report; git -C "$root/wt" clean -qfd
t "a second writer in the same worktree" 3 "still open in this worktree" d claude A=1
t "another agent in the same worktree" 3 "herdr.sh close first" d codex AAD_CONTINUE=1
plan working report
t "correction goes to the open terminal" 0 "OK claude" d claude AAD_CONTINUE=1
t "and is sent" 0 "^t9 |look" cat "$root/sent"
t "close" 0 "closed t9" "$aad/herdr.sh" close "$root/wt"
t "close twice" 0 "no open terminal" "$aad/herdr.sh" close "$root/wt"

fresh; plan working report; mkdir -p "$root/home/sessions" "$root/home/projects/p"
t "codex" 0 "OK codex" d codex A=1
t "codex runs without its daemon" 0 "^--no-daemon$" cat "$root/run.args"
t "codex effort" 0 'model_reasoning_effort="high"' cat "$root/run.args"
t "codex never asks for approval" 0 "^never$" cat "$root/run.args"

# Tokens: written by the fake session while the agent works
fresh; plan working working working report
( for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do s=$(grep -A1 -xF -- --session-id "$root/run.args" 2>/dev/null | tail -1); [ -e "$root/live" ] && [ -n "$s" ] && break; sleep 0.1; done
  for i in 1 2; do echo '{"type":"assistant","timestamp":"2999-01-01T00:00:00.000Z","message":{"id":"m1","model":"claude-real","usage":{"input_tokens":2,"cache_creation_input_tokens":100,"cache_read_input_tokens":1000,"output_tokens":30}}}'; done > "$root/home/projects/p/$s.jsonl"
  echo '{"type":"assistant","timestamp":"2000-01-01T00:00:00.000Z","message":{"id":"m0","model":"claude-real","usage":{"input_tokens":9999,"output_tokens":9999}}}' >> "$root/home/projects/p/$s.jsonl" ) &
t "claude tokens, each message once, only of this launch" 0 "claude-real, effort high, 1132 tokens \(cached 1000\)" d claude A=1; wait

fresh; plan working blocked blocked blocked working report
t "a question is announced" 0 "needs your answer in terminal t9 \(which one" d claude A=1
fresh; plan working blocked blocked blocked working report
t "once" 0 "^1$" bash -c "'$aad/delegate.sh' claude '$root/wt' '$root/p' '$root/T-01.md' '$root/repo/tasks' '$k' 2>&1 | grep -c 'needs your answer'"
fresh; plan blocked
t "nobody answers" 3 "waits for the user in terminal t9.*AAD_ATTACH=1" d claude AAD_ASK=1
t "recorded as waiting" 0 "waits for the user$" tail -1 "$k/usage.tsv"
plan working report
t "after the answer: wait again" 0 "OK claude" d claude AAD_ATTACH=1
t "nothing was sent" 1 "" test -e "$root/sent"
fresh; t "attach without a terminal" 3 "no open terminal to wait for" d claude AAD_ATTACH=1

fresh; plan working cut
t "unfinished report" 3 "stopped \(done\) without a finished report; look at terminal t9" d claude A=1
t "unfinished: stays open" 0 "" test -e "$root/live"
fresh; plan before before before before before before report
t "idle before the start is not the end" 0 "OK claude" d claude A=1
fresh; plan closed
t "closed by the user" 3 "was closed before the report" d claude A=1
fresh; plan none none none none none none report
t "not started: trust question" 0 "has not started, look at terminal t9" d codex AAD_START=1

fresh; plan working working working working working working working working working working working working report
t "stall is announced, a clock is not progress" 0 "shows nothing new" d claude AAD_STALL=2
t "a stalled agent is not stopped" 1 "" grep -qE '^(interrupt|kill)' "$root/hc.log"
fresh; : > "$root/moves"; plan working working working working working working working working working working working working report
d claude AAD_STALL=2 > "$root/o" 2>&1; t "new text is progress" 1 "" grep -q "nothing new" "$root/o"; rm "$root/moves"
fresh; plan working
t "timeout" 3 "timeout after 2s" d claude AAD_TASK_TIMEOUT=2
t "timeout stops the work" 0 "^interrupt t9" cat "$root/hc.log"

fresh; plan working
(d claude A=1 > "$root/o" 2>&1 & echo $! > "$root/pid"; wait) & sleep 2; pkill -TERM -f "$aad/delegate.sh claude $root/wt"; wait
t "stopping the script stops the work" 0 "^interrupt t9" cat "$root/hc.log"

fresh; : > "$root/broken"
t "hc does not start it: the old way" 0 "it runs hidden" d claude A=1
t "hidden answer" 0 "hidden run" cat "$root/T-01.md"; rm "$root/broken"
fresh; t "turned off" 0 "OK claude" d claude AAD_HERDR=0
t "turned off: hc is not touched" 1 "" test -e "$root/hc.log"
fresh; t "outside Herdr" 0 "OK claude" d claude HC_TERMINAL_ID=
t "outside: hc is not touched" 1 "" test -e "$root/hc.log"

cp -R "$aad" "$root/skill"; printf '#!/bin/bash\necho "advice for $3"\necho "END OF REVIEW"\necho "{\\"totalTokens\\":77}" >&2\n[ ! -e "$ROOT/agyfails" ] || exit 4\n' > "$root/skill/agy-acp.sh"
r() { (cd "$root/repo" && env "$@" "$root/skill/review.sh" agy . HEAD "$root/p" "$root/08-agy.md" tasks/SH-473); }
fresh; t "agy review is shown" 0 "OK agy.*77 tokens" r A=1
t "agy answer" 0 "^advice for plan$" cat "$root/08-agy.md"
t "agy terminal is removed" 0 "^rm t9" cat "$root/hc.log"
: > "$root/agyfails"; fresh; t "agy failure is a failure" 3 "NOT PERFORMED \(agy\): exit 4" r A=1; rm "$root/agyfails"
fresh; t "agy outside Herdr" 0 "OK agy" r AAD_HERDR=0
fresh; t "other reviewers stay hidden" 3 "NOT PERFORMED" bash -c "cd '$root/repo' && '$aad/review.sh' claude . HEAD '$root/p' '$root/o' tasks/SH-473"
t "claude review did not use hc" 1 "" test -e "$root/hc.log"

printf 'allow: push\nshared: none\n' > "$k/spec.md"; echo "$k" > "$root/repo/.git/aad-runs"
h() { jq -n --arg c "$1" --arg w "$root/repo" --arg a "${2:-}" '{tool_name: "Bash", cwd: $w, tool_input: {command: $c}} + (if $a == "" then {} else {agent_id: $a} end)' | "$aad/guard.sh" hook; }
t "guard: a subagent starts no terminals" 2 "other terminals" h "hc run --bg claude x" a1
t "guard: the coordinator may" 0 "" h "hc run --bg --name web npm start"
t "guard: a merge inside hc run" 2 "Merging a PR" h "hc run 'gh pr merge 5'"
t "guard: a subagent may read" 0 "" h "hc read t7" a1
echo "$((n - bad)) passed, $bad failed"; [ $bad = 0 ]
