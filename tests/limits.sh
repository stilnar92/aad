#!/usr/bin/env bash
# Tests of limits.sh and of the refusal in review.sh, with fake CLIs. Usage: tests/limits.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(mktemp -d); trap 'rm -rf "$root"' EXIT
mkdir "$root/bin" "$root/logs"; export PATH=$root/bin:/usr/bin:/bin AAD_CACHE=$root/cache AAD_AGY_LOGS=$root/logs AAD_LIMITS_TIMEOUT=3
jq=$(PATH=$PATH:/opt/homebrew/bin:/usr/local/bin command -v jq) && [ -x "$root/bin/jq" ] || ln -s "$jq" "$root/bin/jq"
n=0; bad=0
t() { # name, exit, text, command...
  local name=$1 want=$2 text=$3 o c; shift 3; o=$("$@" 2>&1); c=$?; n=$((n + 1))
  if [ $c = "$want" ] && grep -qE -- "$text" <<< "$o"; then echo "pass  $name"; else bad=$((bad + 1)); printf 'FAILED %s (exit %s)\n%s\n' "$name" $c "$o"; fi; }
fake() { printf '#!/bin/bash\necho x >> "%s/%s.calls"\n%s\n' "$root" "$1" "$2" > "$root/bin/$1"; chmod +x "$root/bin/$1"; rm -rf "$AAD_CACHE"; }
l=$aad/limits.sh; soon=$(($(date +%s) + 7200))
codex() { fake codex "while read -r l; do case \$l in *rateLimits*) echo '{\"id\":2,\"result\":{\"ordinaryUsageAllowed\":$3,\"rateLimits\":{\"primary\":{\"usedPercent\":$1,\"windowDurationMins\":300,\"resetsAt\":$soon},\"secondary\":{\"usedPercent\":$2,\"windowDurationMins\":10080,\"resetsAt\":$soon}}}}';; esac; done"; }
go() { fake opencode "echo '{\"data\":{\"go\":{\"rolling\":{\"percent\":$1,\"limited\":false,\"resetsAt\":${soon}000},\"monthly\":{\"percent\":$2,\"limited\":$3,\"resetsAt\":${soon}000}}}}'"; }

codex 9 1 true;   t "codex ok" 0 "codex: ok, 5h 9%, week 1%" "$l" codex
codex 9 85 true;  t "codex low" 0 "codex: low" "$l" codex
codex 96 1 true;  t "codex out" 3 "codex: out" "$l" codex
codex 9 1 false;  t "codex refused by the provider" 3 "codex: out" "$l" codex
fake codex 'echo "not json"'; t "broken answer" 0 "codex: unknown" "$l" codex
fake codex 'sleep 30'; t "silent provider" 0 "codex: unknown" "$l" codex
rm "$root/bin/codex"; t "missing CLI" 3 "codex: missing" "$l" codex
go 3 10 false; t "opencode ok" 0 "opencode: ok" "$l" opencode
: > "$root/opencode.calls"; "$l" opencode >/dev/null; t "answer is cached" 1 "" grep -q x "$root/opencode.calls"
go 0 100 true; t "opencode out" 3 "month 100%, resets 20" "$l" opencode
fake opencode 'echo "{\"data\":{\"go\":null}}"'; t "opencode not signed in" 0 "unknown" "$l" opencode
fake claude 'printf "Current session: 5%% used · resets Dec 27 at 7:50pm (Asia/X)\nCurrent week (all models): 97%% used · resets Dec 28 at 11pm (Asia/X)\n"'; t "claude out" 3 "week 97%, resets Dec 28 at 11pm" "$l" claude
fake agy 'exit 1'; t "agy unknown" 0 "agy: unknown" "$l" agy
: > "$root/start"; touch -t 202001010000 "$root/start"; : > "$root/err"
echo "429: RESOURCE_EXHAUSTED Resets in 92h41m42s." > "$root/logs/acp-server-1.log"; "$l" note agy "$root/start" "$root/err"
t "agy quota remembered" 3 "limit reached, try after" "$l" agy
left=$(($(cut -f1 "$AAD_CACHE/agy.block") - $(date +%s))); t "agy reset time" 0 "" test $left -gt 333690 -a $left -le 333702
printf '1\tlimit reached\n' > "$AAD_CACHE/agy.block"; t "expired error" 0 "agy: unknown" "$l" agy
rm "$root/logs/"*; echo "account is not eligible for Antigravity" > "$root/err"; "$l" note agy "$root/start" "$root/err"; t "location error" 3 "location check" "$l" agy
go 3 10 false; echo "usage limit reached (weekly, resets in 5d 3h)" > "$root/err"; "$l" note opencode "$root/start" "$root/err"; t "opencode error remembered" 3 "limit reached" "$l" opencode
go 3 10 false; echo "syntax error" > "$root/err"; "$l" note opencode "$root/start" "$root/err"; t "other errors are ignored" 0 "opencode: ok" "$l" opencode
codex 50 1 true; go 3 10 false; t "most free first, leader last" 0 "opencode codex agy claude" bash -c "$l --leader claude | awk 'NR > 1 { printf \"%s \", \$1 }'"

git init -q "$root/repo"; git -C "$root/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m a; echo hi > "$root/p"
go 0 100 true; : > "$root/opencode.calls"; t "review.sh refuses" 3 "NOT PERFORMED \(opencode\): opencode: out" "$aad/review.sh" opencode "$root/repo" HEAD "$root/p" "$root/o"
t "only the limits were asked" 0 "^ *1$" bash -c "wc -l < '$root/opencode.calls'"
mkdir -p "$root/repo/docs" "$root/repo/tasks/X-1"; echo "NOW-IN-DOCS" > "$root/repo/docs/now.md"; printf '<!-- aad:docs-map -->\n| behaviour | `docs/now.md` |\n' > "$root/repo/tasks/SETUP.md"
fake claude 'case "$*" in *"END OF REVIEW"*) cat .aad-review/SYSTEM.md; echo "END OF REVIEW";; esac'
"$aad/review.sh" claude "$root/repo" HEAD "$root/p" "$root/o" "$root/repo/tasks/X-1" >/dev/null 2>&1; t "reviewer gets the current behaviour" 0 "NOW-IN-DOCS" cat "$root/o"
echo "$((n - bad)) passed, $bad failed"; [ $bad = 0 ]
