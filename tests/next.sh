#!/usr/bin/env bash
# Tests of next.sh in a temporary repo, with a fake check.sh. Usage: tests/next.sh
set -u
aad=$(cd "$(dirname "$0")/.." && pwd); root=$(cd "$(mktemp -d)" && pwd -P); trap 'rm -rf "$root"' EXIT
unset AAD_DELEGATE AAD_REVIEW
mkdir "$root/bin" "$root/repo"; cp "$aad/next.sh" "$root/bin/"; x=$root/bin/next.sh; r=$root/repo; git -C "$r" init -q
printf '#!/bin/sh\nexit ${FAKE_CHECK:-0}\n' > "$root/bin/check.sh"; chmod +x "$root/bin/check.sh"
n=0; bad=0
is() { # name, expected beginning of "step | start | why"
  local o; o=$("$x" "$d" 2>&1); n=$((n + 1))
  case $o in "X | $2"*) echo "pass  $1" ;; *) bad=$((bad + 1)); printf 'FAILED %s: %s\n' "$1" "$o" ;; esac; }
yes() { n=$((n + 1)); if eval "$2"; then echo "pass  $1"; else bad=$((bad + 1)); echo "FAILED $1"; fi; }
new() { # flow, status of stage 02, status of stage 10
  d=$r/tasks/X; rm -rf "$d"; mkdir -p "$d"
  printf 'mode: Standard\nflow: %s\ndocs-due: 2027-01-02\n\n| 01 | done | stages.md | |\n| 02 | %s | context.md | |\n| 03 | skipped | a.md | "no", 2027-01-01 |\n| 10 | %s | readiness.md | |\n' "$1" "$2" "$3" > "$d/stages.md"
  printf 'allow: %s\n<!-- aad:release -->\n%s\n' "${4:-none}" "${5:-to the server}" > "$d/spec.md"; }
run() { new "$1" done done "${3:-none}" "${4:-to the server}"; echo a > "$d/approval.txt"; echo "- ${S:-State}: $2" > "$d/run.md"; }
report() { printf '**%s:** %s\n\naccepted: %s\n%s\n' "${R:-Result}" "$1" "$2" "${3:-}" > "$d/report.md"; }
ok='abc1234, «yes», 2027-01-01'

new existing pending pending; is "first open stage" "spec | auto | stage 02"
new existing done pending; is "skipped stage does not count" "spec | auto | stage 10"
new existing done done; is "not approved" "spec | auto | the document is ready"
echo a > "$d/approval.txt"; is "approved" "run | ask | approved"
export FAKE_CHECK=1; is "changed after approval" "spec | auto | approved, but"; unset FAKE_CHECK

run existing "in progress"; is "run in progress" "run | ask | a run was started"
run existing "paused: no | access"; is "paused, a bar in the reason" "run | ask | paused: paused: no / access"
export FAKE_CHECK=1; is "paused, document changed" "spec | auto | the run is paused"; unset FAKE_CHECK
run existing finished; is "finished without a report" "run | ask | the run says"
report done ""; is "waits for acceptance" "accept | ask | the run is finished"
report "partly done" ""; is "partly done" "accept | ask | the run ended with open points"
report done "yes, good"; is "words without a commit are no acceptance" "accept | ask"
report done "<!-- 2027-01-01 -->"; is "a date alone is no acceptance" "accept | ask"

report done "$ok"; is "release" "release | ask"
report done "$ok" "released: not needed, «no», 2027-01-01"; is "release not needed" "learn | auto"
report done "$ok"; echo v2 > "$d/release.md"; is "released" "learn | auto"
report done "$ok" "learned: 2027-01-02"; is "all done" "archive | ask"
report done "$ok" "learned: {{date}}"; is "a placeholder is empty" "learn | auto"
report done "$ok" "learned:
<!-- After /aad learn: date -->"; is "the comment of the template is not a value" "learn | auto"
run existing finished "push, deploy"; report done "$ok"; is "deployed by the run" "learn | auto"
run existing finished none "not released: internal"; report done "$ok"; is "never released" "learn | auto"

# Documents from before the English templates
export S=Состояние R=Итог
run existing идёт; is "Russian: in progress" "run | ask | a run was started"
run existing "пауза: нет доступа"; is "Russian: paused" "run | ask | paused: пауза"
run existing завершено; report готово ""; is "Russian: waits for acceptance" "accept | ask | the run is finished"
report "готово частично" ""; is "Russian: partly done" "accept | ask | the run ended with open points"
run existing завершено none "не выпускаем: внутреннее"; report готово "$ok"; is "Russian: never released" "learn | auto"
unset S R

# Every state of the templates is understood
run existing "$(sed -nE 's/^- State: \{\{([^|]*) \|.*/\1/p' "$aad/templates/run.md")"; is "template: in progress" "run | ask | a run was started"
run existing "$(sed -nE 's/^- State:.*\| ([^|]*)\}\}/\1/p' "$aad/templates/run.md")"; is "template: finished" "run | ask | the run says"
"$aad/guard.sh" off "$d" </dev/null >/dev/null 2>&1; c=$?; yes "guard: off when finished" '[ $c = 0 ]'
run existing "in progress"; "$aad/guard.sh" off "$d" </dev/null >/dev/null 2>&1; c=$?; yes "guard: stays on in progress" '[ $c = 1 ]'

run hotfix finished; report done "$ok"; is "hotfix: release first" "release | ask"
echo v2 > "$d/release.md"; is "hotfix: then the postmortem" "close | auto | the postmortem is due 2027-01-02"
echo "closed: {{words, 2027-01-01}}" > "$d/postmortem.md"; is "hotfix: placeholder is not closed" "close | auto"
echo "closed: «ok», 2027-01-02" > "$d/postmortem.md"; is "hotfix: closed" "learn | auto"

new spike pending pending; is "spike: stage" "spec | auto | stage 02"
spike() { new spike done done; printf 'outcome: %s\nconfirmed: %s\n' "$1" "$2" > "$d/research.md"; }
new spike done done; is "spike: no research" "spec | auto | the research"
spike "{{spike: do | dont}}" ""; is "spike: placeholder" "spec | auto | the research"
spike dont "-"; is "spike: decision needed" "close | auto"
spike dont "«no», 2027-01-01"; is "spike: dropped" "archive | ask"
spike do "«yes», 2027-01-01"; is "spike: goes on" "spec | ask"
echo "cancelled: «no», 2027-01-01" > "$d/archive.md"; is "cancelled" "archive | ask | cancelled"

# list and the reminder
new existing pending pending; mkdir -p "$r/src/deep" "$r/tasks/done" "$root/empty"; echo a > "$r/tasks/done/Y.md"
yes "list from a subdirectory" '[ "$("$x" list "$r/src/deep" | grep -c "^X | spec")" = 1 ]'
yes "list from the task itself, once" '[ "$("$x" list "$d" | grep -c .)" = 1 ]'
yes "list without tasks" '[ -z "$("$x" list "$root/empty")" ]'
hook() { echo "{\"cwd\":\"$1\",\"source\":\"startup\"}" | "$x" session; }
yes "session: JSON for the user and for Claude" 'hook "$r/src" | jq -e "(.systemMessage | contains(\"X: stage 02\")) and .hookSpecificOutput.hookEventName == \"SessionStart\" and (.hookSpecificOutput.additionalContext | contains(\"X | spec | auto\"))" >/dev/null'
yes "session: silent without tasks" '[ -z "$(hook "$root/empty")" ]'
yes "session: silent for a reviewer" '[ -z "$(AAD_REVIEW=1 hook "$r")" ]'
yes "session: silent for an executor" '[ -z "$(AAD_DELEGATE=1 hook "$r")" ]'
yes "session: a missing directory is no error" 'hook "$root/nowhere" && [ -z "$(hook "$root/nowhere")" ]'
for i in 1 2 3 4 5 6; do cp -R "$d" "$r/tasks/Z$i"; done
yes "session: at most five lines" 'hook "$r" | jq -r .systemMessage | grep -q "and 2 more"'
b=$(cd "$r" && find . -type f | sort | xargs shasum); "$x" list "$r" >/dev/null
yes "changes nothing" '[ "$b" = "$(cd "$r" && find . -type f | sort | xargs shasum)" ]'
"$x" "$root/empty" >/dev/null 2>&1; c=$?; yes "not a task directory" '[ $c = 2 ]'
echo "$((n - bad)) of $n passed"; [ $bad = 0 ]
