#!/usr/bin/env bash
# Time per task and stage, for all projects, in ~/.claude/aad-time (AAD_TIME_DIR replaces it).
#   time.sh event <task-dir> <name>   a boundary: 01..10, research, approve, run-on, run-off, review, finish, accepted, release, close, archive
#   time.sh begin [dir]               work starts, the task folder may not exist yet (profile.sh calls it)
#   time.sh table                     calculate and write TIME.md; prints its path
#   time.sh show  <task-dir>          the stages of one task
#   time.sh total <task-dir>          one line; also writes TIME.md
# check.sh, guard.sh and profile.sh record the boundaries themselves. By hand: only research, review and accepted.
# events.tsv: epoch, repo, task, directory, mode, flow, event, session, source (live, or approx: restored later).
# segments.tsv: calculated times; kept, because the client deletes old transcripts.
# Agent and owner time come from Claude Code transcripts. Another client: calendar time only.
set -u
root=${AAD_TIME_DIR:-$HOME/.claude/aad-time}; ev=$root/events.tsv; seg=$root/segments.tsv
logs=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects
tab=$'\t'
usage() { sed -n '2,8p' "$0"; exit 2; }
field() { sed -n "s/^$1:[[:space:]]*//p" "$dir/stages.md" 2>/dev/null | head -1 | tr '\t' ' '; }
task_of() { # sets dir, repo, id. A worktree belongs to the project of its main copy
  local g
  dir=$(cd "$1" 2>/dev/null && pwd -P) || { echo "no such directory: $1" >&2; exit 2; }
  g=$(cd "$dir" && g=$(git rev-parse --git-common-dir 2>/dev/null) && cd "$g" && pwd -P)
  case $g in */.git) g=${g%/.git} ;; "") g=$(dirname "$(dirname "$dir")") ;; esac
  repo=${g##*/}; id=${dir##*/}
}
silent() { # delegates and reviewers are part of the coordinator's time; scratch folders are not tasks
  [ -z "${AAD_DELEGATE:-}${AAD_REVIEW:-}" ] || return 0
  [ -z "${AAD_TIME_DIR:-}" ] || return 1
  case $dir/ in /tmp/*|/private/tmp/*|/private/var/folders/*|/var/folders/*) return 0 ;; esac
  return 1
}
put() { printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\tlive\n' "$1" "$repo" "$id" "$dir" "$mode" "$flow" "$2" "${CLAUDE_CODE_SESSION_ID:--}" >> "$ev"; }

record() { # name
  local now start
  now=$(date +%s); mode=$(field mode); flow=$(field flow); mode=${mode:--}; flow=${flow:--}
  mkdir -p "$root" && touch "$ev" || exit 1
  if ! awk -F'\t' -v r="$repo" -v i="$id" '$2 == r && $3 == i { f = 1; exit } END { exit !f }' "$ev"; then
    # The first event of a task: work began at the first "begin" of this session that no other task used
    start=$(awk -F'\t' -v s="${CLAUDE_CODE_SESSION_ID:--}" '$8 == s && s != "-" { if ($7 != "begin") b = ""; else if (b == "") b = $1 } END { print b }' "$ev")
    [ -n "$start" ] || start=$(stat -f %B "$dir/stages.md" 2>/dev/null || stat -c %W "$dir/stages.md" 2>/dev/null)
    case $start in ''|0|*[!0-9]*) start=$now ;; esac
    put "$start" start || exit 1
  fi
  # A stage ends once: a repeated check, or a check of an earlier stage, is not a new boundary
  case $1 in [01][0-9])
    ! awk -F'\t' -v r="$repo" -v i="$id" -v n="$1" '$2 == r && $3 == i && $7 ~ /^[01][0-9]$/ && $7 + 0 >= n + 0 { f = 1; exit } END { exit !f }' "$ev" || return 0 ;;
  run-off) # after the finish the guard goes off: that is not a pause
    [ "$(awk -F'\t' -v r="$repo" -v i="$id" '$2 == r && $3 == i { e = $7 } END { print e }' "$ev")" = run-on ] ||
      [ "$(awk -F'\t' -v r="$repo" -v i="$id" '$2 == r && $3 == i { e = $7 } END { print e }' "$ev")" = review ] || return 0 ;;
  finish) # the same check again within 5 minutes
    ! awk -F'\t' -v r="$repo" -v i="$id" -v t="$now" '$2 == r && $3 == i { e = $7; w = $1 } END { exit !(e == "finish" && t - w < 300) }' "$ev" || return 0 ;;
  esac
  put "$now" "$1"
}

gaps() { # session: start ms, end ms, agent|owner, session
  local f files=()
  for f in "$logs"/*/"$1".jsonl "$logs"/*/"$1"/subagents/*.jsonl; do [ ! -f "$f" ] || files+=("$f"); done
  [ ${#files[@]} -gt 0 ] || return 0
  # Lines may be cut off in the middle while the client writes: fromjson? skips them
  jq -Rr 'fromjson? | select(.timestamp != null and (.type == "user" or .type == "assistant"))
    | ((.timestamp[0:19] + "Z" | fromdateiso8601) * 1000 + ((.timestamp | capture("\\.(?<m>[0-9]{3})").m // "0") | tonumber)) as $t
    | (.message.content) as $c
    | (if ($c | type) == "array" then $c else [] end) as $a
    | if .isSidechain == true then [$t, "x", "-"]
      elif .type == "assistant" then
        [$t, "x", ([$a[] | select(.type == "tool_use" and (.name == "AskUserQuestion" or .name == "ExitPlanMode")) | .id] | join(",") | if . == "" then "-" else . end)]
      elif ([$a[] | select(.type == "tool_result")] | length) > 0 then [$t, "r", ([$a[] | select(.type == "tool_result") | .tool_use_id] | join(","))]
      elif (.origin.kind? == "human" and .promptSource != "queued")
        or (($c | type) == "string" and ($c | test("^<(command-name|local-command-caveat)>"))) then [$t, "o", "-"]
      else [$t, "x", "-"] end | @tsv' "${files[@]}" 2>/dev/null | sort -n -k1,1 -s |
  awk -F'\t' -v OFS='\t' -v s="$1" '
    { kind = "agent"
      if ($2 == "x" && $3 != "-") { n = split($3, q, ","); for (i = 1; i <= n; i++) ask[q[i]] = 1 }
      if ($2 == "o") kind = "owner"
      if ($2 == "r") { n = split($3, q, ","); for (i = 1; i <= n; i++) if (q[i] in ask) kind = "owner" }
      if (NR > 1 && $1 > last) print last, $1, kind, s
      last = $1 }'
}

build() { # [repo id]: writes TIME.md, or prints one task
  local now s
  [ -s "$ev" ] || { echo "no tasks recorded"; return 0; }
  box=$(mktemp -d) || return 1; trap 'rm -rf "${box:-}"' EXIT
  touch "$seg" || return 1; now=$(date +%s)
  sort -s -n -k1,1 "$ev" > "$box/ev"
  # Which sessions still have to be read: those of segments that are not calculated yet
  awk -F'\t' -v OFS='\t' -v now="$now" '
    FILENAME == ARGV[1] { done[$1 FS $2 FS $3 FS $4] = 1; next }
    $7 == "begin" { next }
    { k = $2 FS $3; key = k FS $1 FS $7; split($8, p, " ")
      ses[k FS $8] = 1
      if ($7 != "start" && !(key in done)) need[k] = 1
      last[k] = $7; }
    END { for (x in ses) { split(x, p, FS); k = p[1] FS p[2]
      if (p[3] != "-" && ((k in need) || last[k] ~ /^(start|research|0[1-9]|run-on|review)$/)) print p[3] } }' "$seg" "$box/ev" | sort -u > "$box/sessions"
  while IFS= read -r s; do gaps "$s" > "$box/one"; [ ! -s "$box/one" ] || { cat "$box/one" >> "$box/gaps"; echo "$s" >> "$box/known"; }; done < "$box/sessions"
  touch "$box/gaps" "$box/known"
  # The same gap may be in two transcripts: a forked session copies the records
  sort -u -k1,3 "$box/gaps" | sort -n -k1,1 > "$box/g2"
  awk -F'\t' -v OFS='\t' -v now="$now" '
    FILENAME == ARGV[1] { known[$1] = 1; next }
    FILENAME == ARGV[2] { old[$1 FS $2 FS $3 FS $4] = $5 FS $6; next }
    FILENAME == ARGV[3] {
      s = $8; i = ++sn[s]; st[s, i] = $1; sk[s, i] = ($7 == "begin") ? "" : $2 FS $3
      if ($7 != "begin") { k = $2 FS $3; j = ++kn[k]; kt[k, j] = $1; ke[k, j] = $7; ks[k, j] = s; if (j == 1) order[++nk] = k }
      next }
    function owner(s, t,   i, prev, next_, b) { # the task of the next event of the session; after the last one, its task while it is open
      prev = 0; next_ = 0; b = 0; tail = 0
      for (i = 1; i <= sn[s]; i++) if (sk[s, i] != "") { if (st[s, i] <= t) prev = i; else { next_ = i; break } }
      for (i = prev + 1; i <= sn[s] && (!next_ || i < next_); i++) if (sk[s, i] == "") { b = i; break }
      if (next_ && !(b && t < st[s, b] && (!prev || sk[s, prev] != sk[s, next_]))) return sk[s, next_]
      tail = 1; return prev ? sk[s, prev] : "" }
    { t = $1 / 1000; len = ($2 - $1) / 1000; s = $4
      if (len > ($3 == "owner" ? 900 : 3600)) next
      k = owner(s, t); if (k == "") next
      for (j = 1; j <= kn[k] && kt[k, j] <= t; j++); # j: the event that ends the segment
      if (j == 1) next
      if (tail && ks[k, j - 1] != s) next
      sum[k, j, $3] += len }
    END { for (x = 1; x <= nk; x++) { k = order[x]
      for (j = 2; j <= kn[k] + 1; j++) {
        if (j > kn[k]) { if (ke[k, j - 1] !~ /^(start|research|0[1-9]|run-on|review)$/) continue; end = now; name = "now" }
        else { end = kt[k, j]; name = ke[k, j] }
        key = k FS end FS name
        if (key in old) { split(old[key], o, FS); a = o[1]; w = o[2] }
        else if ((ks[k, j - 1] in known) || (j <= kn[k] && (ks[k, j] in known))) { a = int(sum[k, j, "agent"] + .5); w = int(sum[k, j, "owner"] + .5) }
        else a = w = "-"
        print k, end, name, a, w, end - kt[k, j - 1], ke[k, j - 1] } } }' "$box/known" "$seg" "$box/ev" "$box/g2" > "$box/calc"
  # Keep what is final. The last 10 minutes may not be in the transcript yet
  awk -F'\t' -v OFS='\t' -v now="$now" '$4 != "now" && $5 != "-" && $3 < now - 600 { print $1, $2, $3, $4, $5, $6 }' "$box/calc" > "$box/new"
  cat "$seg" "$box/new" | sort -u > "$box/seg" && mv "$box/seg" "$seg"
  # Local dates for the page
  awk -F'\t' '$7 != "begin"' "$box/ev" | jq -Rr 'split("\t") | [.[1], .[2], .[4], .[5], .[6], .[8], (.[0] | tonumber), (.[0] | tonumber | localtime | strftime("%Y-%m-%d %H:%M"))] | @tsv' > "$box/meta"
  awk -F'\t' -v now="$(date '+%Y-%m-%d %H:%M')" -v only="${1:+$1$tab$2}" -v form="${3:-page}" '
    function dur(s) { if (s == "-" || s == "") return "-"; if (s > 0 && s < 60) return "<1 m"; s = int(s / 60 + .5)
      if (s >= 2880) return int(s / 1440) " d " int(s % 1440 / 60) " h"; if (s >= 60) return int(s / 60) " h " (s % 60) " m"; return s " m" }
    function add(a, b) { return b == "-" ? (a == "" ? "-" : a) : (a == "-" ? 0 : a) + b }
    function cell(p) { return dur(A[k, p]) " / " dur(W[k, p]) }
    function phase(e, prev) { if (e == "now") return prev ~ /^(run-on|review)$/ ? "run" : "doc"
      if (e ~ /^([01][0-9]|research|approve)$/) return "doc"; if (e ~ /^(run-on|run-off|review|finish)$/) return "run"; return "after" }
    function name(e, prev) {
      if (e == "now") return "Now, after: " (prev in ST ? ST[prev] : prev in ON ? ON[prev] : prev)
      if (e in ST) return e ~ /^[01]/ ? e " " ST[e] : ST[e]
      if (e == "run-on") return prev == "run-off" ? "Run paused" : prev == "finish" ? "Before a new run" : "Waiting and preparing the run"
      if (e == "review") return "Development"
      if (e == "run-off" || e == "finish") return prev == "review" ? "Checks and review" : prev == "run-on" ? "Run" : prev == "finish" ? "Rework after the report" : "Run"
      if (e == "accepted") return "Acceptance"; if (e == "release") return "Preparing the release"
      if (e == "close") return "Closing"; if (e == "archive") return "Lessons and archive"; return e }
    function state(e) { if (e ~ /^[01][0-9]$|^research$|^start$/) return "document, passed: " (e in ST ? (e ~ /^[01]/ ? e : ST[e]) : "-")
      if (e == "approve") return "approved"; if (e == "run-on" || e == "review") return "running"; if (e == "run-off") return "paused"
      if (e == "finish") return "waits for acceptance"; if (e == "accepted") return "accepted"; if (e == "release") return "accepted, released"
      if (e == "close") return "closed"; if (e == "archive") return "archived"; return e }
    function details(   i, h) {
      print "| Stage | Agent | You | Calendar |\n|---|---|---|---|"
      for (i = 1; i <= gn[k]; i++) printf "| %s | %s | %s | %s |\n", G[k, i], dur(GA[k, i]), dur(GW[k, i]), dur(GC[k, i])
      printf "| **Total** | **%s** | **%s** | **%s** |\n", dur(TA[k]), dur(TW[k]), dur(TC[k]) }
    function share(   t) { t = TA[k] + TW[k]; return t > 0 ? int((A[k, "doc"] + W[k, "doc"]) * 100 / t + .5) "%" : "-" }
    BEGIN { split("01 Triage|02 Exploring|03 Event Storming, diagnosis or invariants|04 Domain|05 Questions and decisions|06 Behaviour|07 Screens|08 Design|09 Spec|10 Readiness", q, "|")
      for (i in q) ST[substr(q[i], 1, 2)] = substr(q[i], 4); ST["research"] = "Research"; ST["approve"] = "Approval"; ST["start"] = "start"; ON["run-on"] = "run started"; ON["review"] = "review started" }
    FILENAME == ARGV[1] { k = $1 FS $2; if (!(k in first)) { first[k] = $8; order[++nk] = k } mode[k] = $3; flow[k] = $4; last[k] = $5; if ($6 == "approx") approx[k] = "~"; next }
    { k = $1 FS $2; p = phase($4, $8); A[k, p] = add(A[k, p], $5); W[k, p] = add(W[k, p], $6)
      TA[k] = add(TA[k], $5); TW[k] = add(TW[k], $6); TC[k] += $7
      if ($5 == "-") part[k] = 1
      if ($7 == 0 && $4 !~ /^[01]/) next # approved together with stage 10, for example
      i = gn[k]
      if ($4 ~ /^[01][0-9]$/ && $8 ~ /^[01][0-9]$/ && $7 < 120) { # closed together: one group
        sub(/^[0-9-]+.*/, substr(G[k, i], 1, 2) "-" $4 " (closed together)", G[k, i])
        GA[k, i] = add(GA[k, i], $5); GW[k, i] = add(GW[k, i], $6); GC[k, i] += $7
      } else { i = ++gn[k]; G[k, i] = name($4, $8); GA[k, i] = $5; GW[k, i] = $6; GC[k, i] = $7 } }
    END {
      if (only != "") { k = only; if (!(k in first)) { print "no time recorded for this task"; exit }
        if (form == "show") { details(); print "" }
        printf "Time: agent %s, you %s, calendar %s; documentation %s of the active time%s\n", dur(TA[k]), dur(TW[k]), dur(TC[k]), share(), (k in approx) ? " (approximate)" : ""; exit }
      print "# Time spent on aad tasks\n\nUpdated: " now ". Written by `time.sh`, do not edit by hand.\n"
      print "Cells «agent / you»: how long the agent worked and how long your reading and answers took. A pause of yours longer than 15 minutes does not count. Waiting for permission to run a command counts as agent time. A stage that is not listed was skipped, or its time is in the next row. `~` time restored from old sessions, approximate. `-` no data.\n"
      print "## All tasks\n\n| Task | Project | Mode, flow | Start | Documentation | Run | After | Total agent | Total you | Documentation share | Calendar | State |\n|---|---|---|---|---|---|---|---|---|---|---|---|"
      for (x = nk; x >= 1; x--) { k = order[x]; split(k, n, FS)
        printf "| %s%s | %s | %s, %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n", approx[k], n[2], n[1], mode[k], flow[k], first[k], cell("doc"), cell("run"), cell("after"), dur(TA[k]), dur(TW[k]), share(), dur(TC[k]), state(last[k])
        for (i = 1; i <= 3; i++) { p = substr("doc  run  after", i * 5 - 4, 5); gsub(/ /, "", p); SA[p] += A[k, p]; SW[p] += W[k, p] } ; ga += TA[k]; gw += TW[k] }
      printf "| **Total: %d** | | | | %s / %s | %s / %s | %s / %s | **%s** | **%s** | %s | | |\n", nk, dur(SA["doc"]), dur(SW["doc"]), dur(SA["run"]), dur(SW["run"]), dur(SA["after"]), dur(SW["after"]), dur(ga), dur(gw), (ga + gw > 0 ? int((SA["doc"] + SW["doc"]) * 100 / (ga + gw) + .5) "%" : "-")
      print "\n## By stage"
      for (x = nk; x >= 1; x--) { k = order[x]; split(k, n, FS); printf "\n### %s%s (%s)\n\n", approx[k], n[2], n[1]; details() } }' "$box/meta" "$box/calc" > "$box/out"
  if [ $# -gt 0 ]; then cat "$box/out"; else mv "$box/out" "$root/TIME.md"; echo "$root/TIME.md"; fi
}

case ${1:-} in
  event) [ $# -eq 3 ] || usage
    case $3 in 0[1-9]|10|research|approve|run-on|run-off|review|finish|accepted|release|close|archive) ;; *) echo "unknown event: $3" >&2; exit 2 ;; esac
    task_of "$2"; silent || record "$3" ;;
  begin) dir=$(cd "${2:-$PWD}" 2>/dev/null && pwd -P) || exit 2
    silent || [ -z "${CLAUDE_CODE_SESSION_ID:-}" ] || { repo=- id=- mode=- flow=-; mkdir -p "$root" && put "$(date +%s)" begin; } ;;
  table) [ $# -eq 1 ] || usage; build ;;
  show) [ $# -eq 2 ] || usage; task_of "$2"; build "$repo" "$id" show ;;
  total) [ $# -eq 2 ] || usage; task_of "$2"; silent || { (build) >/dev/null && build "$repo" "$id" total; } ;;
  *) usage ;;
esac
