#!/usr/bin/env bash
# One adviser for a stage: tries the allowed ones in turn until somebody answers.
#   advise.sh --leader <cli> <repo> <task-dir> <NN> <prompt-file>
# Order: the names in advisers: of stages.md, as they stand there; then the leader's own CLI with a clean context.
# Only those names get the code. Nobody is allowed (none: ...): it stops.
# Answer: <task-dir>/advice/<NN>-<cli>.md. AAD_ROLE (default advice), AAD_REVIEW_TIMEOUT (default 600, agy 900) for each one.
# May take long when several fail: run it in the background.
# Prints one line for each attempt; every line is a row for advice.md. Exit: 0 answered, 3 nobody did, 2 usage.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 6 ] && [ "$1" = --leader ] || { sed -n '2,9p' "$0"; exit 2; }
lead=$2; repo=$3; task=$4; n=$5; prompt=$6
case $lead in claude|codex|opencode|agy) ;; *) echo "unknown agent: $lead"; exit 2 ;; esac
[ -s "$task/stages.md" ] || { echo "no stages.md in $task"; exit 2; }
[ -s "$prompt" ] || { echo "empty prompt file: $prompt"; exit 2; }
names=$(sed -n 's/^advisers:[[:space:]]*//p' "$task/stages.md" | head -1)
case $names in ''|none:*) echo "advisers: ${names:-is missing} in stages.md: nobody may be asked"; exit 2 ;; esac
mkdir -p "$task/advice" || exit 2
for who in $(tr ',' ' ' <<< "$names" | tr ' ' '\n' | grep -vx "$lead") "$lead"; do
  out=$task/advice/$n-$who.md
  AAD_ROLE=${AAD_ROLE:-advice} AAD_REVIEW_TIMEOUT=${AAD_REVIEW_TIMEOUT:-$([ "$who" = agy ] && echo 900 || echo 600)} \
    "$here/review.sh" "$who" "$repo" HEAD "$prompt" "$out" "$task" > "$out.log" 2>&1
  code=$?; line=$(tr '\n' ' ' < "$out.log" | cut -c1-300); rm -f "$out.log"
  if [ $code -eq 0 ]; then echo "$n | $who | $line"; exit 0; fi
  echo "$n | $who | not performed: $line"
done
exit 3
