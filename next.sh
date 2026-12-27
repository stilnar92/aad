#!/usr/bin/env bash
# Says what comes next for a task, from its files only. Changes nothing.
#   next.sh <task-dir>        the next step of one task
#   next.sh list [dir]        every unfinished task of the repo, one line each
#   next.sh session           SessionStart hook: reminds about unfinished tasks
# Fields: task | step | start | why.  start: auto = do it without asking for the command; ask = the user must say so first
# States and results are English; the Russian words of older documents are understood too.
set -u
here=$(cd "$(dirname "$0")" && pwd)
date_re='[0-9]{4}-[0-9]{2}-[0-9]{2}'
usage() { sed -n '2,6p' "$0"; exit 2; }
# The value of "name: value"; an unfilled placeholder or a dash counts as empty
field() { sed -n "s/^$2:[[:space:]]*//p" "$dir/$1" 2>/dev/null | head -1 | sed -E 's/^(\{\{.*|-)?[[:space:]]*$//; s/^\{\{.*//'; }
say() { printf '%s | %s | %s | %s\n' "${dir##*/}" "$1" "$2" "$3"; }

released() { # released, released by the run itself, or not meant to be released
  [ -s "$dir/release.md" ] || [ -n "$(field report.md released)" ] || field spec.md allow | grep -qw deploy ||
    awk '/<!-- aad:release -->/ { on = 1; next } on && /^##? |<!-- aad:/ { exit } on' "$dir/spec.md" 2>/dev/null | grep -qiE '^(не выпускаем|not released)'
}
after_acceptance() {
  local due
  released || { say release ask "accepted, not released; if no release is needed, say so"; return; }
  if [ "$flow" = hotfix ] && ! field postmortem.md closed | grep -qE "$date_re"; then
    due=$(field stages.md docs-due); say close auto "the postmortem is due ${due:-now}"; return
  fi
  [ -n "$(field report.md learned)" ] || { say learn auto "accepted; the lessons are not reviewed yet"; return; }
  say archive ask "everything is done; it removes the task folder"
}
next() {
  local stage state result
  flow=$(field stages.md flow)
  if field archive.md cancelled | grep -qE "$date_re"; then say archive ask "cancelled"; return; fi
  stage=$(awk -F'|' '$2 ~ /^ *(0[1-9]|10) *$/ && $3 !~ /^ *(done|skipped) *$/ { gsub(/ /, "", $2); print $2; exit }' "$dir/stages.md")

  if [ "$flow" = spike ]; then
    if [ -n "$stage" ]; then say spec auto "stage $stage is not finished"
    elif [ -z "$(field research.md outcome)" ]; then say spec auto "the research is not finished"
    elif ! field research.md confirmed | grep -qE "$date_re"; then say close auto "the research is ready, your decision is needed"
    elif [ "$(field research.md outcome)" = dont ]; then say archive ask "decided not to do it; it removes the task folder"
    else say spec ask "decided to do it: start the real task in the same folder"; fi
    return
  fi

  if [ -f "$dir/run.md" ]; then
    state=$(sed -nE 's/^- (State|Состояние):[[:space:]]*//p' "$dir/run.md" | head -1)
    case $state in
      finished*|завершено*)
        if [ ! -s "$dir/report.md" ]; then say run ask "the run says it is finished, but there is no report"
        elif field report.md accepted | grep -qE "[0-9a-f]{7,40}.*$date_re"; then after_acceptance
        else
          result=$(sed -nE 's/^\*\*(Result|Итог):\*\*[[:space:]]*//p' "$dir/report.md" | head -1 | tr '|' '/' | cut -c1-80)
          case $result in
            "partly done"*|stopped*|"готово частично"*|остановлено*) say accept ask "the run ended with open points (report.md) and is not accepted yet" ;;
            *) say accept ask "the run is finished and not accepted yet" ;;
          esac
        fi
        return ;;
      "in progress"*|идёт*) say run ask "a run was started and not finished; if no session works on it now, it can be resumed"; return ;;
    esac
    [ -n "$stage" ] || "$here/check.sh" run "$dir" >/dev/null 2>&1 || stage=10
    if [ -n "$stage" ]; then say spec auto "the run is paused and the document changed: finish stage $stage and approve again"
    else say run ask "paused: $(tr '|' '/' <<< "${state:-no state in run.md}" | cut -c1-120)"; fi
    return
  fi

  if [ -n "$stage" ]; then say spec auto "stage $stage is not finished"
  elif [ ! -s "$dir/approval.txt" ]; then say spec auto "the document is ready and not approved"
  elif ! "$here/check.sh" run "$dir" >/dev/null 2>&1; then say spec auto "approved, but check.sh run fails: fix it and approve again"
  else say run ask "approved, ready to start"; fi
}
list() { # from the directory up to the root of the repo: the first tasks/ that has a task
  local at top f found=0
  at=$(cd "$1" 2>/dev/null && pwd -P) || return 0
  top=$(git -C "$at" rev-parse --show-toplevel 2>/dev/null) || top=$at
  while :; do
    for f in "$at"/tasks/*/stages.md "$at"/stages.md; do
      [ -f "$f" ] || continue
      dir=${f%/stages.md}; found=1; next
    done
    [ $found = 0 ] && [ "$at" != "$top" ] && [ "$at" != / ] || return 0
    at=$(dirname "$at")
  done
}

case ${1:-} in
  list) [ $# -le 2 ] || usage; list "${2:-$PWD}" ;;
  session)
    # A reviewer or executor started by our scripts has its own brief
    [ -z "${AAD_DELEGATE:-}${AAD_REVIEW:-}" ] && command -v jq >/dev/null || exit 0
    in=$(cat); cwd=$(jq -r '.cwd // empty' <<< "$in" 2>/dev/null)
    out=$(list "${cwd:-$PWD}"); [ -n "$out" ] || exit 0
    n=$(grep -c . <<< "$out")
    lines=$(head -5 <<< "$out" | awk -F' [|] ' '{ printf "  %s: %s. Next: %s\n", $1, $4, ($2 == "accept" ? "check the result, then accept it or say what is wrong" : "/aad " $2) }')
    [ "$n" -le 5 ] || lines=$lines$'\n'"  and $((n - 5)) more: /aad"
    jq -n --arg u "aad, unfinished tasks: $n"$'\n'"$lines"$'\n''Say "continue" or /aad to go on.' \
      --arg c "Unfinished aad tasks in this project (task | step | start | why):"$'\n'"$out"$'\n'"The user already sees this list. Do not start any of it unasked and do not repeat it. If they say continue, дальше or /aad, use the aad skill, section \"What comes next\"." \
      '{systemMessage: $u, hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}' ;;
  ""|-*) usage ;;
  *) [ $# -eq 1 ] || usage
     dir=$(cd "$1" 2>/dev/null && pwd -P) || { echo "no such directory: $1"; exit 2; }
     [ -f "$dir/stages.md" ] || { echo "not a task directory, stages.md is missing: $dir"; exit 2; }
     next ;;
esac
