#!/usr/bin/env bash
# Tests of time.sh with made-up transcripts. Usage: tests/time.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(cd "$(mktemp -d)" && pwd -P); trap 'chmod -R u+w "$root"; rm -rf "$root"' EXIT
unset AAD_DELEGATE AAD_REVIEW
export AAD_TIME_DIR=$root/time CLAUDE_CONFIG_DIR=$root/claude
x=$aad/time.sh; logs=$root/claude/projects/p; mkdir -p "$logs" "$AAD_TIME_DIR"; tab=$'\t'
n=0; bad=0
t() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "pass  $1"; else bad=$((bad + 1)); printf 'FAILED %s\n want: %s\n got:  %s\n' "$1" "$2" "$3"; fi; }
base=$(( ($(date +%s) / 86400 - 2) * 86400 ))           # two days ago, midnight UTC
iso() { jq -nr --argjson t $((base + $1 * 60)) '$t | todate | sub("Z"; ".000Z")'; }
# rec <session> <minute> agent|owner|queued|note|ask|answer
rec() {
  local c o='null' p='null' ty=user
  case $3 in
    agent) ty=assistant; c='[{"type":"text","text":"x"}]' ;;
    owner) c='"hi"'; o='{"kind":"human"}'; p='"typed"' ;;
    queued) c='"hi"'; o='{"kind":"human"}'; p='"queued"' ;;
    note) c='"<task-notification>"'; o='{"kind":"task-notification"}'; p='"system"' ;;
    ask) ty=assistant; c='[{"type":"tool_use","id":"q1","name":"AskUserQuestion","input":{}}]' ;;
    answer) c='[{"type":"tool_result","tool_use_id":"q1","content":"a"}]' ;;
  esac
  echo "{\"type\":\"$ty\",\"timestamp\":\"$(iso "$2")\",\"origin\":$o,\"promptSource\":$p,\"message\":{\"content\":$c}}" >> "$logs/$1.jsonl"
}
e() { printf '%s\t%s\t%s\t/x\tFast\texisting\t%s\t%s\tlive\n' $((base + $1 * 60)) r "$2" "$3" "$4" >> "$AAD_TIME_DIR/events.tsv"; } # minute task event session
row() { awk -F'\t' -v i="$1" -v v="$2" '$2 == i && $4 == v { print $5 "/" $6 }' "$AAD_TIME_DIR/segments.tsv"; }

# A: 01 is agent 10 + owner 5; 02 has an answer (4), a pause of 20 and a background agent (30)
rec s1 0 owner; rec s1 10 agent; rec s1 15 owner; e 0 A start s1; e 16 A 01 s1
rec s1 17 ask; rec s1 21 answer; rec s1 23 agent; rec s1 43 owner; rec s1 44 agent; rec s1 74 note; rec s1 75 agent; e 75 A 02 s1
# B: the same session goes on with another task
rec s1 80 queued; rec s1 90 agent; e 90 B start s1; e 92 B 01 s1; rec s1 95 agent; e 95 B 02 s1; e 96 B 05 s1; e 97 B finish s1
# after a finish the session talks about something else
rec s1 100 owner; rec s1 110 agent
# C: another client, no transcript
e 200 C start s9; e 260 C 01 s9; e 270 C finish s9
"$x" table >/dev/null
t "agent and owner" 600/300 "$(row A 01 | awk -F/ '{ print ($1 >= 600 && $1 <= 720) ? 600 : $1, $2 }' | tr ' ' /)"
t "answer, pause, background agent" 2040/240 "$(row A 02)"
t "the next task gets its own time" 300 "$(( $(row B 01 | cut -d/ -f1) + $(row B 02 | cut -d/ -f1) ))"
t "nothing after the finish" 0/0 "$(row B finish)"
t "no transcript: nothing stored" "" "$(row C 01)"
md=$AAD_TIME_DIR/TIME.md
t "no transcript: calendar only" "| 01 Triage | - | - | 1 h 0 m |" "$(grep '1 h 0 m |$' "$md" | tail -1)"
t "closed together" 1 "$(grep -c '^| 02-05 (closed together)' "$md")"
t "three tasks" 1 "$(grep -c 'Total: 3' "$md")"
rm "$logs/s1.jsonl"; "$x" table >/dev/null
t "kept after the transcript is gone" 2040/240 "$(row A 02)"
t "kept in the page" 1 "$(grep -c '^| 02 Exploring | 34 m | 4 m |' "$md")"

# Recording
export AAD_TIME_DIR=$root/time2; ev=$AAD_TIME_DIR/events.tsv
repo=$root/shop; mkdir -p "$repo/tasks/T-1"; git -C "$repo" init -q; printf 'mode: Fast\nflow: bugfix\n' > "$repo/tasks/T-1/stages.md"
git -C "$repo" add -A; git -C "$repo" -c user.name=t -c user.email=t@t commit -qm x; git -C "$repo" worktree add -q "$root/wt" 2>/dev/null
names() { awk -F'\t' '{ printf "%s:%s ", $2, $7 }' "$ev"; }
export CLAUDE_CODE_SESSION_ID=s5
"$x" begin "$repo"; printf '%s\t-\t-\t/\t-\t-\tbegin\ts5\tlive\n' 5 > "$ev"; "$x" begin "$repo"
"$x" event "$repo/tasks/T-1" 01; "$x" event "$repo/tasks/T-1" 01; "$x" event "$root/wt/tasks/T-1" 02; "$x" event "$repo/tasks/T-1" 01
t "repeated checks, a worktree" "-:begin -:begin shop:start shop:01 shop:02 " "$(names)"
t "starts at the first begin" 5 "$(awk -F'\t' '$7 == "start" { print $1 }' "$ev")"
"$x" event "$repo/tasks/T-1" run-on; "$x" event "$repo/tasks/T-1" finish; "$x" event "$repo/tasks/T-1" run-off
t "guard off after the finish is no pause" finish "$(tail -1 "$ev" | cut -f7)"
AAD_DELEGATE=1 "$x" event "$repo/tasks/T-1" accepted; t "a delegate records nothing" finish "$(tail -1 "$ev" | cut -f7)"
AAD_TIME_DIR='' "$x" event "$repo/tasks/T-1" 03; t "a scratch folder records nothing" 0 $?
"$x" event "$repo/tasks/T-1" lunch 2>/dev/null; t "unknown event" 2 $?

# A broken place for the table does not change the other scripts
printf 'accepted: x\n' > "$repo/tasks/T-1/run.md"; echo 'approved: x' > "$repo/tasks/T-1/approval.txt"
mkdir "$root/ro"; chmod a-w "$root/ro"
a=$("$aad/guard.sh" on "$repo/tasks/T-1"); ac=$?; b=$(AAD_TIME_DIR=$root/ro/x "$aad/guard.sh" on "$repo/tasks/T-1"); bc=$?
t "guard.sh: same exit code" $ac $bc; t "guard.sh: same text and a warning" "$a"$'\n'"WARN  time not recorded (time.sh event)" "$b"
a=$("$aad/profile.sh" "$repo"); ac=$?; b=$(AAD_TIME_DIR=$root/ro/x "$aad/profile.sh" "$repo" 2>&1); t "profile.sh: unchanged" "$ac$a" "$?$b"
echo "$((n - bad)) passed, $bad failed"; [ $bad = 0 ]
