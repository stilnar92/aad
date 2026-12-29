#!/usr/bin/env bash
# Tests of advise.sh, of the reset date in limits.sh and of the advice check, with fake CLIs. Usage: tests/advise.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(mktemp -d); trap 'rm -rf "$root"' EXIT
jq=$(command -v jq); mkdir "$root/bin" "$root/logs"; ln -s "$jq" "$root/bin/jq"
export PATH=$root/bin:/usr/bin:/bin AAD_CACHE=$root/cache AAD_AGY_LOGS=$root/logs AAD_LIMITS_TIMEOUT=3 AAD_REVIEW_TIMEOUT=20
n=0; bad=0
t() { local name=$1 want=$2 text=$3 o c; shift 3; o=$("$@" 2>&1); c=$?; n=$((n + 1))
  if [ $c = "$want" ] && grep -qE -- "$text" <<< "$o"; then echo "pass  $name"; else bad=$((bad + 1)); printf 'FAILED %s (exit %s)\n%s\n' "$name" $c "$o"; fi; }
fake() { printf '#!/bin/bash\n%s\n' "$2" > "$root/bin/$1"; chmod +x "$root/bin/$1"; }
day=$(($(date +%s) + 7200)); week=$((day + 604800))
fake codex "while read -r l; do case \$l in *rateLimits*) echo '{\"id\":2,\"result\":{\"ordinaryUsageAllowed\":false,\"rateLimits\":{\"primary\":{\"usedPercent\":100,\"windowDurationMins\":300,\"resetsAt\":$day},\"secondary\":{\"usedPercent\":16,\"windowDurationMins\":10080,\"resetsAt\":$week}}}}';; esac; done"
good='case "$*" in *"END OF REVIEW"*) echo "a finding"; echo "END OF REVIEW";; *) exit 1;; esac'
fake opencode 'exit 1'; fake claude 'exit 1'
git init -q "$root/repo"; git -C "$root/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m a; echo hi > "$root/p"
task=$root/repo/tasks/X-1; mkdir -p "$task"; set_adv() { echo "advisers: $1" > "$task/stages.md"; rm -rf "$task/advice" "$AAD_CACHE"; }
go() { "$aad/advise.sh" --leader claude "$root/repo" "$task" 04 "$root/p"; }

t "the 5h window gives the date, not the week" 3 "resets $(date -r $day '+%Y-%m-%d %H:%M' 2>/dev/null || date -d @$day '+%Y-%m-%d %H:%M')" "$aad/limits.sh" codex
fake opencode "$good"; set_adv "codex, opencode"
t "codex is out, opencode answers" 0 "04 \| opencode \| OK" go
t "the failed one is reported" 0 "codex \| not performed" bash -c "rm -rf '$AAD_CACHE'; '$aad/advise.sh' --leader claude '$root/repo' '$task' 04 '$root/p'"
t "the answer is saved" 0 "a finding" cat "$task/advice/04-opencode.md"
fake opencode 'exit 1'; fake claude "$good"; set_adv "codex, opencode"
t "the leader is the last one" 0 "04 \| claude \| OK" go
fake claude 'exit 1'; set_adv "codex, opencode"; t "nobody answers" 3 "claude \| not performed" go
set_adv "none: not allowed"; t "no permission, nobody is asked" 2 "nobody may be asked" go
fake opencode "touch '$root/asked'; $good"; fake claude "$good"; set_adv "codex"; go >/dev/null 2>&1
t "an adviser who is not named gets nothing" 1 "" test -e "$root/asked"

# The check of advice.md, taken out of check.sh
eval "$(sed -n '/^check_advice() {/,/^}/p' "$aad/check.sh")"
dir=$task short=0 flow=existing; fail() { echo "FAIL $*"; }; field() { sed -n "s/^$2: *//p" "$dir/$1"; }
row() { set_adv "codex, opencode"; printf '%s\n' "$@" > "$dir/advice.md"; }
row "| 04 | codex | not performed: limit | none | none |"; t "giving up early is refused" 0 "opencode is missing" check_advice 04
row "| 04 | codex | not performed: limit | none | none |" "| 04 | opencode | 3 points | all | none |"; t "one answer is enough" 0 "^$" check_advice 04
row "| 04 | codex | not performed: limit | none | none |" "| 04 | opencode | not performed: limit | none | none |"; t "everybody was tried" 0 "^$" check_advice 04
row "| 04 | codex | not performed: limit | none | none |" "| 04 | claude | 3 points | all | none |"; t "the leader's clean context counts" 0 "^$" check_advice 04
echo "$((n - bad)) passed, $bad failed"; [ $bad = 0 ]
