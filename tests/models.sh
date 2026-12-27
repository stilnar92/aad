#!/usr/bin/env bash
# Tests of models.sh, usage.sh and of how review.sh and delegate.sh use them, with fake CLIs. Usage: tests/models.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$root"' EXIT
mkdir "$root/bin" "$root/logs" "$root/cache"; jq=$(command -v jq)
export PATH=$root/bin:/usr/bin:/bin AAD_CACHE=$root/cache AAD_AGY_LOGS=$root/logs AAD_LIMITS_TIMEOUT=3
[ -x /usr/bin/jq ] || ln -s "$jq" "$root/bin/jq"
unset AAD_ROLE AAD_USAGE AAD_CLAUDE_MODEL AAD_CODEX_MODEL AAD_OPENCODE_MODEL
n=0; bad=0
t() { # name, exit, text, command...
  local name=$1 want=$2 text=$3 o c; shift 3; o=$("$@" 2>&1); c=$?; n=$((n + 1))
  if [ $c = "$want" ] && grep -qE -- "$text" <<< "$o"; then echo "pass  $name"; else bad=$((bad + 1)); printf 'FAILED %s (exit %s)\n%s\n' "$name" $c "$o"; fi; }
m=$aad/models.sh; u=$aad/usage.sh
for c in claude codex opencode; do printf 'ok\t1\t5h 1%%\tresets later\n' > "$root/cache/$c"; done   # limits are not asked

while read -r role cli want; do t "$role $cli" 0 "^$want\$" "$m" $role $cli; done <<'T'
scout claude claude-haiku-5-5 low
scout codex gpt-6-luna medium
clear claude sonnet medium
clear codex gpt-6.2-sol medium
advice claude opus medium
advice codex gpt-6.3-astra medium
hard claude opus high
hard codex gpt-6.3-astra high
rescue claude fable high
rescue codex gpt-6.3-astra xhigh
hard opencode opencode-go/deepseek-v4-pro -
hard agy - -
T
t "agy is not for small work" 3 "agy is not for clear" "$m" clear agy
t "unknown role" 2 "unknown role" "$m" cheap claude
t "unknown agent" 2 "unknown agent" "$m" hard gemini
t "override keeps the effort" 0 "^gpt-x high$" env AAD_CODEX_MODEL=gpt-x "$m" hard codex

git init -q "$root/repo"; g() { git -C "$root/repo" -c user.name=t -c user.email=t@t "$@"; }
mkdir -p "$root/repo/tasks/X-1"; echo a > "$root/repo/a"; g add a; g commit -qm a; echo "look" > "$root/p"; k=$root/repo/tasks/X-1; echo x > "$k/spec.md"
fake() { printf '#!/bin/bash\nprintf "%%s\\n" "$@" > "%s/%s.args"\n%s\n' "$root" "$1" "$2" > "$root/bin/$1"; chmod +x "$root/bin/$1"; }
fake claude 'ls .aad-review > "'"$root"'/seen" 2>/dev/null
echo "{\"type\":\"result\",\"is_error\":false,\"result\":\"fine\\nEND OF REVIEW\",\"usage\":{\"input_tokens\":2,\"cache_creation_input_tokens\":100,\"cache_read_input_tokens\":1000,\"output_tokens\":30},\"modelUsage\":{\"claude-real\":{}}}"'
fake codex 'while [ $# -gt 0 ]; do [ "$1" != -o ] || printf "fine\nEND OF REVIEW\n" > "$2"; shift; done
echo "{\"type\":\"turn.completed\",\"usage\":{\"input_tokens\":500,\"cached_input_tokens\":400,\"output_tokens\":20}}"'
fake opencode 'printf "fine\nEND OF REVIEW\n"'
r() { local who=$1; shift; (cd "$root/repo" && env "$@" "$aad/review.sh" "$who" . HEAD "$root/p" "$root/o-$who" tasks/X-1); }   # relative paths on purpose
flag() { grep -A1 -xF -- "$2" "$root/$1.args" | tail -1; }

t "claude review" 0 "OK claude.*claude-real, effort high, 1132 tokens \(cached 1000\)" r claude A=1
t "default role is hard: model" 0 "^opus$" flag claude --model
t "default role is hard: effort" 0 "^high$" flag claude --effort
t "the answer is taken out of the JSON" 0 "^fine$" cat "$root/o-claude"
t "codex review" 0 "OK codex.*gpt-6.3-astra, effort medium, 520 tokens \(cached 400\)" r codex AAD_ROLE=advice
t "codex effort" 0 "^medium$" flag codex --effort
t "no usage from the provider" 0 "OK opencode.*unknown tokens" r opencode A=1
t "wrong role starts nothing" 2 "unknown role" r claude AAD_ROLE=cheap
t "three launches recorded" 0 "^ *3$" bash -c "wc -l < '$k/usage.tsv'"
t "real model recorded" 0 "o-claude.hard.claude.claude-real.high.1132.1000.30.[0-9]+.ok$" grep o-claude "$k/usage.tsv"
r claude A=1 > "$root/again" 2>&1; t "reviewers do not see usage.tsv" 1 "" grep -q usage "$root/seen"
fake opencode "echo x >> '$k/usage.tsv'; printf 'fine\nEND OF REVIEW\n'"; r opencode A=1 > "$root/w" 2>&1
t "usage.tsv of a parallel launch is no warning" 1 "" grep -q WARNING "$root/w"
fake opencode "echo x >> '$root/repo/a'; printf 'fine\nEND OF REVIEW\n'"; t "other changes still warn" 0 "WARNING: the main repo changed" r opencode A=1
g checkout -q -- a

fake claude 'echo "{\"type\":\"result\",\"is_error\":true,\"result\":\"You have hit your weekly limit\",\"usage\":{\"input_tokens\":0,\"output_tokens\":0}}"; exit 1'
t "claude limit inside the JSON" 3 "hit your weekly limit" r claude A=1
t "claude limit is remembered" 3 "limit reached" "$aad/limits.sh" claude
rm -f "$root/cache/claude.block"; printf 'ok\t1\t5h 1%%\tresets later\n' > "$root/cache/claude"
fake codex 'echo "{\"type\":\"turn.failed\",\"error\":{\"message\":\"usage limit reached\"}}"; exit 1'
t "codex limit inside the JSON" 3 "usage limit reached" r codex A=1
t "failed launch recorded" 0 "codex.*unknown.*exit 1$" tail -1 "$k/usage.tsv"

g worktree add -q -b w "$root/wt"; fake claude 'echo b >> b; echo "{\"result\":\"did it\",\"usage\":{\"input_tokens\":5,\"output_tokens\":5},\"modelUsage\":{\"claude-s\":{}}}"'
d() { AAD_ROLE=clear "$aad/delegate.sh" claude "$root/wt" "$root/p" "$root/d" "$root/repo/tasks" "$@"; }
t "delegate" 0 "OK claude.*claude-s, effort medium, 10 tokens" d "$k"
t "delegate model" 0 "^sonnet$" flag claude --model
t "delegate answer" 0 "^did it$" cat "$root/d"
t "delegate recorded" 0 "d.clear.claude.claude-s.medium.10.0.5.[0-9]+.ok$" tail -1 "$k/usage.tsv"
t "no warning after a change" 1 "" bash -c "AAD_CONTINUE=1 AAD_ROLE=clear '$aad/delegate.sh' claude '$root/wt' '$root/p' '$root/d' '$root/repo/tasks' | grep WARNING"
t "delegate without task-dir" 0 "not recorded: no task directory" env AAD_CONTINUE=1 AAD_ROLE=hard "$aad/delegate.sh" claude "$root/wt" "$root/p" "$root/d" "$root/repo/tasks"

fake claude 'echo "{\"result\":\"May I start?\",\"usage\":{\"input_tokens\":5,\"output_tokens\":5}}"'
t "an executor that did nothing" 0 "WARNING: claude changed no files" env AAD_CONTINUE=1 "$aad/delegate.sh" claude "$root/wt" "$root/p" "$root/d" "$root/repo/tasks" "$k"
t "and it is recorded" 0 "ok, no changes$" tail -1 "$k/usage.tsv"
t "the executor knows its role" 0 "You are an executor with a brief" cat "$root/claude.args"

mkdir "$root/s"
t "note" 0 "" "$u" note "$root/s" T-01 clear claude sonnet 1200 ok
t "note without a number" 0 "" "$u" note "$root/s" T-02 clear claude sonnet unknown failed
t "note refuses a wrong number" 2 "must be a number" "$u" note "$root/s" T-03 clear claude sonnet 12k ok
t "sum" 0 "^\| clear \| claude \| sonnet \| 2 \| 1200 \| 0 \| 1 \| 1 \|$" "$u" sum "$root/s"
t "sum of nothing" 0 "no launches" "$u" sum "$root"
echo "$((n - bad)) passed, $bad failed"; [ $bad = 0 ]
