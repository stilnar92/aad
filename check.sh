#!/usr/bin/env bash
# Checks that no /aad stage was silently skipped. Proves presence and consistency, not quality.
#   check.sh stage   <task-dir> <NN>       stages 01..NN are complete
#   check.sh approve <task-dir> "<words>"  gate passed and the user approved: store hashes
#   check.sh run     <task-dir>            approved and unchanged since
#   check.sh finish  <task-dir> <commit>   report complete; Critical: security review of that commit
#   check.sh release <task-dir>            accepted by the user, no open security findings, release plan exists
#   check.sh close   <task-dir>            spike: decision recorded; hotfix: postmortem complete
#   check.sh archive <task-dir>            finished, every file has a place, nothing refers to the folder any more
set -u
usage() { sed -n '2,10p' "$0"; exit 2; }
[ $# -ge 2 ] || usage
cmd=$1; dir=${2%/}
[ -d "$dir" ] || { echo "no such directory: $dir"; exit 2; }
dir=$(cd "$dir" && pwd)   # docs() changes directory, a relative path would break it
errors=0
date_re='[0-9]{4}-[0-9]{2}-[0-9]{2}'
here=$(cd "$(dirname "$0")" && pwd)
fail() { echo "FAIL  $*"; errors=$((errors + 1)); }
field() { sed -n "s/^$2:[[:space:]]*//p" "$dir/$1" 2>/dev/null | head -1; }

# Text between a marker and the next marker or level 1-2 heading outside code fences.
section() {
  awk -v m="<!-- aad:$2 -->" '
    /^[ \t]*```/ { fence = !fence }
    !fence && index($0, m) { on = 1; next }
    on && !fence && (/<!-- aad:/ || /^##? /) { exit }
    on { print }' "$dir/$1"
}
need() { # file marker [diagram]
  local body
  grep -qF "<!-- aad:$2 -->" "$dir/$1" || { fail "$1: section aad:$2 is missing"; return; }
  body=$(section "$1" "$2")
  # A diagram or section dropped by the user: <!-- skip-approved: "their words", YYYY-MM-DD -->
  if grep -q 'skip-approved:' <<< "$body"; then
    case $1:$2 in
      *:confirmed|design.md:seams) fail "$1: section aad:$2 cannot be dropped"; return ;;
      context.md:*|event-storming.md:*|domain.md:*|behaviour.md:*|ui.md:*|design.md:*) ;;
      *) fail "$1: section aad:$2 cannot be dropped"; return ;;
    esac
    grep -qE "<!-- skip-approved: *\"[^\"]{2,}\", *$date_re" <<< "$body" || fail "$1: aad:$2: skip-approved needs the user's words in quotes and a date"
    return
  fi
  [ -n "$(printf '%s' "$body" | sed -e 's/<!--.*-->//g' -e 's/[[:space:]—-]//g')" ] || { fail "$1: section aad:$2 is empty"; return; }
  [ "${3:-}" = diagram ] || return
  local f files
  files=$(grep -oE "\]\(diagrams/[^)]+\.excalidraw\)" <<< "$body" | sed -E "s/^\]\((.*)\)\$/\1/")
  if [ -z "$files" ]; then
    # Tasks started before Excalidraw have no diagrams: field and may keep Mermaid.
    [ -z "$(field stages.md diagrams)" ] && grep -qE '^[[:space:]]*```mermaid' <<< "$body" ||
      fail "$1: section aad:$2 needs a link to a diagram: [name](diagrams/<file>.excalidraw)"
    return
  fi
  while IFS= read -r f; do
    f=$("$here/diagram.sh" check "$dir/$f" 2>&1) || fail "$1: aad:$2: $f"
  done <<< "$files"
}
rows() { section spec.md "$1" | grep -E "^\| *$2-[0-9]+ *\|"; }

check_spec() {
  local k v s
  for k in mode flow finish reviewers executors external-code; do
    v=$(field spec.md "$k"); [ -n "$v" ] || fail "spec.md: '$k:' is empty"
  done
  v=$(field spec.md allow | tr "," " ")   # read by guard.sh
  [ -n "${v// /}" ] || fail "spec.md: 'allow:' is empty (none, or push, pr, merge, deploy, force-push)"
  for s in $v; do
    case $s in push|pr|none) ;;
      merge|deploy|force-push) [ "$mode" != Critical ] || fail "spec.md: allow: $s is not possible in Critical, the run stops at an unmerged branch" ;;
      *) fail "spec.md: allow: unknown action $s" ;; esac
  done
  [ $short = 1 ] || [ -n "$(field spec.md shared)" ] || fail "spec.md: 'shared:' is empty (files only the coordinator changes, or none)"
  [ "$(field spec.md mode)" = "$mode" ] || fail "spec.md: mode differs from stages.md"
  for s in problem scope criteria rights environment; do need spec.md $s; done
  if [ $short = 0 ]; then
    for s in context behaviour design unknowns tasks docs release limits "done"; do need spec.md $s; done
  fi
  if [ "$ui" = yes ] && [ "$mode" != Fast ] && [ -f "$dir/ui.md" ]; then
    for s in $(section ui.md mockups | grep -oE "^\| *S-[0-9]+" | grep -oE "S-[0-9]+" | sort -u); do
      rows criteria AC | grep -qE "(^|[^A-Z])$s([^0-9]|\$)" || fail "spec.md: no criterion compares screen $s with its mockup"
    done
  fi
  case $flow in bugfix|refactor|hotfix) [ "$(field spec.md flow)" = "$flow" ] || fail "spec.md: flow differs from stages.md" ;; esac
  if [ "$flow" = refactor ]; then
    for s in $(section invariants.md invariants | grep -oE "^\| *I-[0-9]+" | grep -oE "I-[0-9]+" | sort -u); do
      rows criteria AC | grep -qE "(^|[^A-Z])$s([^0-9]|\$)" || fail "spec.md: no criterion proves invariant $s"
    done
  fi
  if [ "$flow" = hotfix ]; then
    need spec.md release
    section spec.md release | grep -qE "[Оо]ткат|[Rr]oll ?back" || fail "spec.md: aad:release of a hotfix must say how to roll back"
    v=$(field spec.md base)
    [ -n "$v" ] && git -C "$dir" rev-parse -q --verify "$v^{commit}" >/dev/null 2>&1 || fail "spec.md: base must be the commit running in production"
  fi
  { rows criteria AC | sed 's/^/AC/'; rows environment E | sed 's/^/EN/'
    [ $short = 1 ] || { rows unknowns U | sed 's/^/UN/'; rows tasks T | sed 's/^/TA/'; }
  } | awk -v fast=$short '
    function trim(s) { gsub(/^[ \t`]+|[ \t`]+$/, "", s); return s }
    function bad(s) { print s }
    function reach(a, b,   n, p, i) {   # does a depend on b, directly or not
      if ((a, b) in memo) return memo[a, b]
      memo[a, b] = 0; n = split(deps[a], p, /[ ,]+/)
      for (i = 1; i <= n; i++) if (p[i] in task && (p[i] == b || reach(p[i], b))) { memo[a, b] = 1; return 1 }
      return 0
    }
    {
      kind = substr($0, 1, 2); line = substr($0, 3)
      gsub(/\\\|/, "\001", line)
      n = split(line, c, "|"); id = trim(c[2])
      want = kind == "AC" ? 4 : kind == "EN" ? 3 : kind == "UN" ? 5 : 7
      if (n - 2 != want) { bad(id ": expected " want " columns, found " n - 2 " (escape | as \\|)"); next }
      for (i = 3; i <= want + 1; i++) if (trim(c[i]) == "") bad(id ": column " i - 1 " is empty")
      if (id in seen) bad(id ": duplicate id"); seen[id] = 1
      if (kind == "AC") { ac[id] = 1; nac++ }
      if (kind == "EN") nen++
      if (kind == "TA") { task[id] = 1; order[++nt] = id; mods[id] = trim(c[4]); deps[id] = trim(c[5]); cov[id] = trim(c[6]) }
    }
    END {
      if (!nac) bad("no acceptance criteria (AC-01 ...)")
      if (!nen) bad("no environment commands (E-01 ...)")
      if (fast == 1) exit
      if (!nt) bad("no tasks (T-01 ...)")
      for (i = 1; i <= nt; i++) {
        t = order[i]; k = cov[t] == "-" ? 0 : split(cov[t], p, /[ ,]+/)   # "-": a preparatory task
        for (j = 1; j <= k; j++) if (p[j] in ac) covered[p[j]] = 1; else bad(t ": unknown criterion " p[j])
        if (deps[t] != "-") { k = split(deps[t], p, /[ ,]+/); for (j = 1; j <= k; j++) if (!(p[j] in task)) bad(t ": unknown dependency " p[j]) }
        if (reach(t, t)) bad(t ": circular dependency")
      }
      for (a in ac) if (!(a in covered)) bad(a ": no task covers it")
      for (i = 1; i <= nt; i++) for (j = i + 1; j <= nt; j++) {
        a = order[i]; b = order[j]; if (reach(a, b) || reach(b, a)) continue
        ka = split(mods[a], x, /[ ,]+/); kb = split(mods[b], y, /[ ,]+/)
        for (p1 = 1; p1 <= ka; p1++) for (q = 1; q <= kb; q++) {
          m1 = trim(x[p1]); m2 = trim(y[q]); sub(/\/+$/, "", m1); sub(/\/+$/, "", m2)
          if (m1 == m2 || index(m1 "/", m2 "/") == 1 || index(m2 "/", m1 "/") == 1) bad(a " and " b " can run in parallel but both own " m1)
        }
      }
    }' > "$tmp"
  while IFS= read -r s; do fail "spec.md: $s"; done < "$tmp"
}

# Project setup lives next to the task directories. Every row is ok or names the task it blocks.
check_setup() {
  local f=../SETUP.md s env name project line
  [ -s "$dir/$f" ] || { fail "tasks/SETUP.md is missing (templates/SETUP.md)"; return; }
  grep -qE "\{\{" "$dir/$f" && fail "SETUP.md: unfilled placeholders"
  for s in tools commands services access accounts secrets; do need $f $s; done
  while IFS= read -r line; do fail "SETUP.md: status must be ok or missing: T-..: $line"; done < <(
    for s in tools commands services access accounts secrets; do section $f $s; done |
      awk -F"|" "/^\|/ && !/^\|[ -]*-[- |]*\$/ { v = \$(NF-1); gsub(/^[ \`]+|[ \`]+\$/, \"\", v); if (v != \"Статус\" && v != \"Status\" && v != \"ok\" && v !~ /^missing: *T-[0-9]+/) print \$2 }")
  project=$(field $f secrets)
  [ -n "$project" ] || { fail "SETUP.md: secrets: must be the project name in the Keychain, or none"; return; }
  [ "$project" != none ] && [ "$(uname)" = Darwin ] || return
  while IFS="|" read -r _ name env _; do
    name=$(printf "%s" "$name" | tr -d " \`"); env=$(printf "%s" "$env" | tr -d " \`")
    "$here/secret.sh" has "$project/$env" "$name" >/dev/null 2>&1 || fail "SETUP.md: secret $name ($env) is marked ok but is not in the Keychain: $here/secret.sh set $project/$env $name"
  done < <(section $f secrets | grep -E "^\|.*\| *\`?ok\`? *\|[[:space:]]*\$" | grep -vE "\| *\`?prod\`? *\|")
}
check_leaks() { # $1: commit
  local project env base out
  project=$(field ../SETUP.md secrets); base=$(field approval.txt base)
  [ -n "$project" ] && [ "$project" != none ] && [ "$(uname)" = Darwin ] || return
  [ -n "$base" ] || { fail "approval.txt has no base commit"; return; }
  for env in local test prod; do
    out=$("$here/secret.sh" scan "$project/$env" --files "$dir/.." 2>&1) || fail "secret value in the task files: $out"
    out=$("$here/secret.sh" scan "$project/$env" "$(git -C "$dir" rev-parse --show-toplevel)" "$base" "$1" 2>&1) || fail "secret value in the repo: $out"
  done
}
same_code() { # $1 reviewed, $2 final commit: only files under tasks/ may have changed since the review
  local r p
  r=$(git -C "$dir" rev-parse --verify "$1^{commit}" 2>/dev/null) || return 1
  [ "$r" != "$2" ] || return 0
  p=$(git -C "$dir/.." rev-parse --show-prefix); [ -n "$p" ] || return 1
  git -C "$dir" merge-base --is-ancestor "$r" "$2" &&
    git -C "$(git -C "$dir" rev-parse --show-toplevel)" diff --quiet "$r" "$2" -- . ":(exclude)$p"
}

check_ui() {
  local s link
  need ui.md screens diagram
  for s in wireframes style mockups confirmed; do need ui.md $s; done
  section ui.md mockups | grep -E "^\| *S-[0-9]+ *\|" > "$tmp"
  [ -s "$tmp" ] || { fail "ui.md: no mockups listed (S-01 ...)"; return; }
  for s in $(section ui.md screens | grep -oE "S-[0-9]+" | sort -u); do
    grep -qE "^\| *$s *\|" "$tmp" || fail "ui.md: screen $s has no mockup"
  done
  while IFS="|" read -r _ s state width link _; do
    s=$(printf "%s" "$s" | tr -d " "); link=$(printf "%s" "$link" | sed -E "s/^[ \`]+|[ \`]+\$//g; s/^\[[^]]*\]\((.*)\)\$/\1/")
    [ -n "$(printf "%s" "$state" | tr -d " ")" ] && [ -n "$(printf "%s" "$width" | tr -d " ")" ] || fail "ui.md: $s: state or width is empty"
    case $link in
      https://*) ;;
      "") fail "ui.md: $s: no link to the mockup" ;;
      *) [ -s "$dir/${link%%[#?]*}" ] || fail "ui.md: $s: mockup $link does not exist" ;;
    esac
  done < "$tmp"
}

# A profile that fits this repo must be named, otherwise its rules were probably not read.
check_profile() {
  local want have
  want=$(AAD_NO_BEGIN=1 "$here/profile.sh" "$dir" 2>&1) || { fail "profile: $want"; return; }
  want=${want##*/}; want=${want%.md}
  have=$(field stages.md profile)
  if [ -n "$want" ] && [ "$have" != "$want" ]; then fail "stages.md: this repo has the profile '$want' ($here/profiles/$want.md): read it and set 'profile: $want'"
  elif [ -n "$have" ] && [ "$have" != none ] && [ ! -f "$here/profiles/$have.md" ]; then fail "stages.md: no such profile: $have"; fi
}

check_diagnosis() {
  local s r c
  for s in symptom reproduction hypotheses cause fix; do need diagnosis.md $s; done
  section diagnosis.md hypotheses | grep -qE "^\| *HY-[0-9]+ *\|" || fail "diagnosis.md: no hypotheses (HY-01 ...)"
  r=$(field diagnosis.md reproduced); c=$(field diagnosis.md cause)
  if [ "$flow" = bugfix ]; then
    [ "$r" = yes ] || fail "diagnosis.md: reproduced must be yes. Cannot reproduce: switch to spike, or first add logging as a separate task"
    [ "$c" = proven ] || fail "diagnosis.md: cause must be proven before a fix is approved"
  else
    case $r in yes|no) ;; *) fail "diagnosis.md: reproduced must be yes or no" ;; esac
    case $c in proven|unknown) ;; *) fail "diagnosis.md: cause must be proven or unknown" ;; esac
  fi
}
check_invariants() {
  local s
  need invariants.md invariants; need invariants.md allowed
  section invariants.md invariants | grep -E "^\| *I-[0-9]+ *\|" > "$tmp"
  [ -s "$tmp" ] || fail "invariants.md: no invariants (I-01 ...)"
  s=$(awk -F"|" '{ bad = (NF - 2 != 4); for (i = 2; i < NF; i++) if ($i ~ /^[ `-]*$/) bad = 1; if (bad) print $2 }' "$tmp" | tr -d "\n")
  [ -z "$s" ] || fail "invariants.md:$s: a column is empty or missing"
}
next_day() { date -j -v+1d -f %Y-%m-%d "$1" +%Y-%m-%d 2>/dev/null || date -d "$1 +1 day" +%Y-%m-%d 2>/dev/null; }
check_due() { # the documents skipped in a hotfix are owed within a day of triage
  local due start
  due=$(field stages.md docs-due); start=$(field stages.md confirmed | grep -oE "$date_re" | head -1)
  grep -qxE "$date_re" <<< "$due" || { fail "stages.md: a hotfix needs docs-due: YYYY-MM-DD"; return; }
  [ -n "$start" ] || { fail "stages.md: 'confirmed:' needs the date of the user's words"; return; }
  [[ ! $due > $(next_day "$start") ]] || fail "stages.md: docs-due is more than one day after $start"
}
warn_debts() { # an old debt is shown and never blocks: the next outage must not wait for it
  local f d due
  for f in "$dir"/../*/stages.md; do
    d=${f%/stages.md}
    [ -f "$f" ] && [ "$(sed -n 's/^flow:[[:space:]]*//p' "$f" | head -1)" = hotfix ] || continue
    due=$(sed -n 's/^docs-due:[[:space:]]*//p' "$f" | head -1)
    [[ $due < $(date +%Y-%m-%d) ]] && ! grep -qE "^closed:.*$date_re" "$d/postmortem.md" 2>/dev/null || continue
    echo "WARN  hotfix $(basename "$d"): the postmortem was due $due. Remind the user: /aad close"
  done
}

# Advice of other providers (references/advisers.md). $1: stage number or R. No field: a task from before advisers.
check_advice() {
  local n=$1 adv s who got every=0
  adv=$(field stages.md advisers); case $adv in ""|none:*) return ;; esac
  who=$(tr "," "\n" <<< "$adv" | tr -d " " | sort -u)
  if [ "$n" = 10 ]; then
    [ $short = 0 ] || { for s in $who; do ! section readiness.md reviews | grep -qiw "$s" || return 0; done
      fail "readiness.md: no adviser in aad:reviews (or \"not performed\" and why)"; return; }
    for s in $who; do field spec.md reviewers | grep -qw "$s" || fail "spec.md: reviewers: adviser $s is missing (advisers: in stages.md)"; done
    return
  fi
  case $n in 01|09) return ;; esac
  [ $short = 0 ] || [ "$n-$flow" = R-spike ] || return 0
  case $n-$flow in R-*|08-*|03-bugfix) every=1 ;; esac
  got=$(grep -E "^\| *$n *\|" "$dir/advice.md" 2>/dev/null)
  [ -n "$got" ] || { fail "advice.md: no adviser for stage $n (references/advisers.md; \"not performed: why\" counts)"; return; }
  awk -F"|" "{ bad = (NF - 2 != 5); for (i = 2; i < NF; i++) if (\$i ~ /^[ \`-]*\$/) bad = 1; if (bad) exit 1 }" <<< "$got" || fail "advice.md: stage $n: a column is empty or missing (write \"none\")"
  # Nobody answered: then everybody allowed must have been tried.
  [ -n "$(grep -vi "not performed" <<< "$got")" ] || every=1
  [ $every = 1 ] || return 0
  for s in $who; do grep -qE "^\| *$n *\| *$s *\|" <<< "$got" || fail "advice.md: stage $n needs every adviser, $s is missing (\"not performed: why\" counts)"; done
}

check_stage() {
  local n=$1 file s
  case $n in
    01) file=stages.md ;; 02) file=context.md ;; 03) file=event-storming.md ;; 04) file=domain.md ;;
    05) file=decisions.md ;; 06) file=behaviour.md ;; 07) file=ui.md ;; 08) file=design.md ;; 09) file=spec.md ;; 10) file=readiness.md ;;
  esac
  case $n-$flow in 03-bugfix|03-hotfix) file=diagnosis.md ;; 03-refactor) file=invariants.md ;; esac
  local row status approval
  row=$(grep -E "^\| *$n *\|" "$dir/stages.md" | head -1)
  [ -n "$row" ] || { fail "stage $n is missing from stages.md (required for $mode)"; return; }
  status=$(printf '%s' "$row" | awk -F'|' '{gsub(/ /,"",$3); print $3}')
  approval=$(printf '%s' "$row" | awk -F'|' '{gsub(/^ +| +$/,"",$5); print $5}')
  case $status in
    done) ;;
    skipped)
      case $n-$flow in 03-bugfix|03-hotfix|03-refactor) fail "stage 03 ($file) cannot be skipped in $flow: without it use flow: existing"; return ;; esac
      case $n-$mode in 01-*|09-*|10-*|08-Critical) fail "stage $n cannot be skipped in $mode"; return ;; esac
      printf '%s' "$approval" | sed -E "s/$date_re//; s/[[:punct:][:space:]—]//g" | grep -q .. && printf '%s' "$approval" | grep -qE "$date_re" ||
        fail "stage $n ($file) is skipped without the user's approval (their words and a date YYYY-MM-DD)"
      return ;;
    *) fail "stage $n ($file) is '$status', not done"; return ;;
  esac
  [ -s "$dir/$file" ] || { fail "stage $n is marked done but $file is missing or empty"; return; }
  grep -nE '\{\{|TODO|TBD' "$dir/$file" > "$tmp" && fail "$file: unfilled placeholders on line $(cut -d: -f1 "$tmp" | head -5 | tr '\n' ' ')"
  [ $(($(grep -cE '^[[:space:]]*```' "$dir/$file") % 2)) -eq 0 ] || fail "$file: a code block is not closed"
  check_advice "$n"
  case $n in
    01) case $(field stages.md advisers) in ""|none:*[![:space:]]*) ;;
          *) for s in $(field stages.md advisers | tr "," " "); do
               case $s in claude|codex|opencode|agy) ;; *) fail "stages.md: advisers: names from claude, codex, opencode, agy, or none: <reason>"; break ;; esac
             done ;; esac
        [ "$mode-$ui" != Fast-yes ] || fail "stages.md: a new or changed screen (ui: yes) needs at least Standard"
        case $(field stages.md ui) in yes|no) ;; *) fail "stages.md: ui must be yes or no" ;; esac
        [ -n "$(field stages.md flow)" ] || fail "stages.md: flow is empty"
        check_profile
        case $flow in
          hotfix) check_due ;;
          spike) field stages.md question | grep -q "[^[:space:]-]" || fail "stages.md: a spike needs question: with the time limit" ;;
        esac
        warn_debts; warn_unarchived
        [ -n "$(field stages.md confirmed)" ] || fail "stages.md: the user has not confirmed the mode and stage list" ;;
    02) need context.md facts
        [ "$mode" = Fast ] || [ "$flow" = bugfix ] || need context.md c4 diagram ;;
    03) case $flow in bugfix|hotfix) check_diagnosis; return ;; refactor) check_invariants; return ;; esac
        for s in events commands actors policies external hotspots confirmed; do need event-storming.md $s; done
        need event-storming.md board diagram ;;
    04) for s in terms rules examples; do need domain.md $s; done; need domain.md model diagram ;;
    05) need decisions.md decisions
        if [ -f "$dir/event-storming.md" ]; then
          for s in $(section event-storming.md hotspots | grep -oE 'H-[0-9]+' | sort -u); do
            grep -qE "$s([^0-9]|\$)" "$dir/decisions.md" || fail "decisions.md: hot spot $s is not resolved"
          done
        fi ;;
    06) need behaviour.md flow diagram; need behaviour.md states diagram; need behaviour.md errors ;;
    07) check_ui ;;
    08) case $flow in bugfix|hotfix) ;; refactor) need design.md c4 diagram ;;
          *) for s in c4 sequence dataflow; do need design.md $s diagram; done ;; esac
        need design.md alternatives; need design.md seams
        if [ "$mode" = Critical ]; then
          section design.md threats | grep -qE "^\| *TH-[0-9]+ *\|" || fail "design.md: Critical needs threats TH-01 ... in aad:threats"
        fi ;;
    09) check_spec; [ $short = 1 ] && [ ! -f "$dir/../SETUP.md" ] || check_setup ;;
    10) for s in executor reviews verdict; do need readiness.md $s; done
        if [ "$mode" != Fast ]; then
          for s in $(field spec.md reviewers | grep -oE 'claude|codex|opencode|agy' | sort -u); do
            section readiness.md reviews | grep -qiw "$s" || fail "readiness.md: no result for reviewer $s (or \"not performed\" and why)"
          done
        fi
        section readiness.md verdict | grep -qE '^blocking: *0 *$' || fail "readiness.md: verdict is not 'blocking: 0'" ;;
  esac
}

check_upto() {
  local n last=$1 list
  [ -f "$dir/stages.md" ] || { fail "stages.md is missing: start with stage 01"; return; }
  mode=$(field stages.md mode); ui=$(field stages.md ui); flow=$(field stages.md flow)
  case $mode in Fast|Standard|Critical) ;; *) fail "stages.md: mode must be Fast, Standard or Critical"; return ;; esac
  short=0; { [ "$mode" != Fast ] && [ "$flow" != hotfix ]; } || short=1   # spec.md with the [Fast] sections only
  case $flow in
    ""|new|existing)
      if [ "$mode" = Fast ]; then list="01 02 05 09 10"
      elif [ "$ui" = no ]; then list="01 02 03 04 05 06 08 09 10"
      else list="01 02 03 04 05 06 07 08 09 10"; fi ;;
    bugfix)
      list="01 02 03 05"
      [ "$ui" != yes ] || list="$list 07"
      [ "$mode" != Critical ] || list="$list 08"
      list="$list 09 10" ;;
    refactor)
      list="01 02 03 05"
      [ "$mode" = Fast ] || list="$list 08"
      list="$list 09 10" ;;
    hotfix)
      list="01 03"
      [ "$mode" != Critical ] || list="$list 08"
      list="$list 09 10"
      [ "$mode" != Standard ] || fail "stages.md: a hotfix is Fast or Critical" ;;
    spike)
      list="01 02"
      [ "$mode" = Fast ] || fail "stages.md: a spike is Fast: it changes nothing. The task that follows gets its own mode"
      case $(field stages.md research) in project|task) ;; *) fail "stages.md: a spike needs research: project or task" ;; esac
      [ "$last" -le 2 ] || { fail "a spike has no stage $last, no approval and no run: finish it with check.sh close"; return; } ;;
    *) fail "stages.md: flow must be new, existing, bugfix, refactor, hotfix or spike"; return ;;
  esac
  case $flow in refactor|hotfix|spike) [ "$ui" != yes ] || fail "stages.md: flow $flow cannot change screens (ui: yes), use existing or bugfix" ;; esac
  # project: before Event Storming; task: any time, at the latest with the specification
  if [ "$last" -ge 9 ] || { [ "$last" -ge 3 ] && [ "$(field stages.md research)" = project ]; }; then check_research; fi
  for n in $list; do [ "$n" -le "$last" ] && check_stage "$n"; done
}

check_research() {
  local r s
  r=$(field stages.md research)
  case $r in
    none:*[![:space:]]*) return ;;
    project|task) ;;
    *) fail "stages.md: research must be project, task or none: <reason>"; return ;;
  esac
  [ -s "$dir/research.md" ] || { fail "research.md is missing (research: $r)"; return; }
  grep -qE "\{\{|TODO|TBD" "$dir/research.md" && fail "research.md: unfilled placeholders"
  check_advice R
  for s in questions limits options experiments choice; do need research.md $s; done
  for s in questions:Q:5 experiments:X:7; do
    section research.md "${s%%:*}" | grep -E "^\| *[QX]-[0-9]+ *\|" | awk -F"|" -v n="${s##*:}" "{ bad = (NF - 2 != n); for (i = 2; i < NF; i++) if (\$i ~ /^[ \`-]*\$/) bad = 1; if (bad) print \$2 }"
  done > "$tmp"
  while IFS= read -r s; do fail "research.md:$s: a column is empty or missing"; done < "$tmp"
  section research.md questions | grep -qE "^\| *Q-[0-9]+ *\|" || fail "research.md: no questions (Q-01 ...)"
}

docs() { (cd "$dir" && for f in stages research context event-storming diagnosis invariants domain decisions behaviour ui design spec readiness; do [ ! -f $f.md ] || echo $f.md; done
  [ ! -d diagrams ] || find diagrams -type f ! -name .DS_Store | sort
  [ ! -d mockups ] || find mockups -type f ! -name .DS_Store | sort); }

check_approved() {
  local changed
  check_upto 10
  [ -f "$dir/approval.txt" ] || { fail "not approved by the user (approval.txt is missing)"; return; }
  sed -n "s/^sha256: //p" "$dir/approval.txt" > "$tmp"
  [ -s "$tmp" ] || fail "approval.txt has no hashes"
  grep -qvE '^[0-9a-f]{64}  .' "$tmp" && fail "approval.txt has a damaged hash line"
  changed=$(cd "$dir" && shasum -a 256 -c "$tmp" 2>&1) || fail "changed after approval: $(printf "%s" "$changed" | grep -v ": OK\$" | tr "\n" " ")"
  docs | sort > "$tmp.docs"
  changed=$(sed -E 's/^[0-9a-f]{64}  //' "$tmp" | sort | diff - "$tmp.docs" | grep '^[<>]' | tr "\n" " ")
  [ -z "$changed" ] || fail "file list differs from the approved one (< removed, > added): $changed"
}

# $1: commit being finished or released; $2: strict = no open findings allowed
check_result() {
  local s open
  [ -s "$dir/report.md" ] || { fail "report.md is missing"; return; }
  grep -qE "\{\{" "$dir/report.md" && fail "report.md: unfilled placeholders"
  need report.md lessons
  [ "$(section report.md lessons | grep -c "^|")" -ge 3 ] || fail "report.md: aad:lessons has no rows (write one even if nothing was missed)"
  for s in $(rows criteria AC | grep -oE "^\| *AC-[0-9]+" | grep -oE "AC-[0-9]+"); do
    grep -qE "^\| *$s *\|" "$dir/report.md" || fail "report.md: no result for $s"
  done
  need report.md knowledge
  [ $short = 1 ] || need report.md docs
  for s in $(section report.md knowledge | grep -oE "K-[0-9]+" | sort -u); do
    grep -qE "^\| *$s *\|" "$dir/../KNOWLEDGE.md" 2>/dev/null || fail "report.md: $s is not in tasks/KNOWLEDGE.md"
  done
  check_leaks "$1"
  [ "$mode" = Critical ] || return
  need report.md mutation
  [ -s "$dir/security.md" ] || { fail "security.md is missing: Critical requires a security review"; return; }
  grep -qE "\{\{" "$dir/security.md" && fail "security.md: unfilled placeholders"
  same_code "$(field security.md commit)" "$1" || fail "security.md: the reviewed commit is not $1 and code changed since"
  for s in $(section design.md threats | grep -oE "^\| *TH-[0-9]+" | grep -oE "TH-[0-9]+"); do
    grep -qE "^\| *$s *\|" "$dir/security.md" || fail "security.md: threat $s has no result"
  done
  open=$(field security.md open)
  case $open in ""|*[!0-9]*) fail "security.md: open must be a number" ;;
    0) ;; *) [ "$2" != strict ] || fail "security.md: $open open finding(s) block the release" ;; esac
}

# $1: file, $2: field with the user's words and a date
words() { field "$1" "$2" | grep -qE "$date_re" && field "$1" "$2" | sed -E "s/$date_re//; s/[[:punct:][:space:]—]//g" | grep -q ..; }

# The end of a flow that has debts or never reaches a run
check_close() {
  local s v
  flow=$(field stages.md flow)
  case $flow in
    spike)
      check_upto 02; check_research
      [ -s "$dir/research.md" ] || return
      case $(field research.md outcome) in do|dont|change) ;; *) fail "research.md: outcome must be do, dont or change" ;; esac
      words research.md confirmed || fail "research.md: 'confirmed:' needs the user's words about the decision and a date"
      v=$(field research.md knowledge | grep -oE "K-[0-9]+" | sort -u)
      [ -n "$v" ] || fail "research.md: 'knowledge:' must name the row in tasks/KNOWLEDGE.md (K-...)"
      for s in $v; do grep -qE "^\| *$s *\|" "$dir/../KNOWLEDGE.md" 2>/dev/null || fail "research.md: $s is not in tasks/KNOWLEDGE.md"; done ;;
    hotfix)
      check_approved
      [ -s "$dir/postmortem.md" ] || { fail "postmortem.md is missing (templates/postmortem.md)"; return; }
      grep -qE "\{\{|TODO|TBD" "$dir/postmortem.md" && fail "postmortem.md: unfilled placeholders"
      for s in timeline cause missed test fix; do need postmortem.md $s; done
      [ "$mode" != Critical ] || need postmortem.md mutation
      [ "$(field postmortem.md cause)" = proven ] || fail "postmortem.md: cause must be proven"
      v=$(field postmortem.md merged)
      case $v in
        none:*[![:space:]]*) ;;
        *" -> "*) git -C "$dir" merge-base --is-ancestor "${v%% -> *}" "${v##* -> }" 2>/dev/null || fail "postmortem.md: merged: ${v%% -> *} is not in ${v##* -> }" ;;
        *) fail "postmortem.md: merged must be '<commit> -> <main branch>' or 'none: <reason>'" ;;
      esac
      words postmortem.md closed || fail "postmortem.md: 'closed:' needs the user's words and a date" ;;
    *) fail "close is only for spike and hotfix, this task has flow: ${flow:-empty}" ;;
  esac
}
# Accepted tasks whose folder was never cleaned up. Shown, never blocks.
warn_unarchived() {
  local f d list=''
  for f in "$dir"/../*/report.md; do
    d=$(cd "$(dirname "$f")" 2>/dev/null && pwd) && [ "$d" != "$dir" ] || continue
    sed -n 's/^accepted:[[:space:]]*//p' "$f" | head -1 | grep -qE "[0-9a-f]{7,40}.*$date_re" || continue
    list="$list ${d##*/}"
  done
  [ -z "$list" ] || echo "WARN  accepted, not archived:$list. Tell the user once: /aad archive"
}

# Before the task folder goes away (references/archive-guide.md). Does not repeat the approval checks:
# an old task may not meet newer rules.
check_archive() {
  local id=${dir##*/} top rel parent s v sha row decision t re hits
  [ -f "$dir/stages.md" ] || { fail "stages.md is missing: not a task directory"; return; }
  top=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || { fail "not in a git repository"; return; }
  rel=$(git -C "$dir" rev-parse --show-prefix); rel=${rel%/}; parent=${rel%/*}
  [ "$rel" != "$parent" ] || { fail "the task directory must be inside tasks/"; return; }
  mode=$(field stages.md mode); flow=$(field stages.md flow)
  [ "$("$here/guard.sh" status "$dir")" = off ] || fail "the guard is on: the run is not finished"
  [ -s "$dir/archive.md" ] || { fail "archive.md is missing (templates/archive.md)"; return; }
  grep -qE '\{\{|TODO|TBD' "$dir/archive.md" && fail "archive.md: unfilled placeholders"

  # Finished: cancelled by the user, closed (spike, hotfix), or accepted and merged into the current branch
  if [ -n "$(field archive.md cancelled | tr -d ' -')" ]; then
    words archive.md cancelled || fail "archive.md: 'cancelled:' needs the user's words and a date"
  else
    case $flow in
      spike|hotfix) check_close ;;
      *) sha=$(field report.md accepted | grep -oE "[0-9a-f]{7,40}" | head -1)
         v=$([ -n "$sha" ] && git -C "$dir" rev-parse -q --verify "$sha^{commit}" 2>/dev/null)
         if [ -z "$v" ] || ! words report.md accepted || ! field report.md accepted | sed -E "s/$sha|$date_re//g" | grep -q "[[:alpha:]]"; then fail "report.md: 'accepted:' must hold the accepted commit, the user's words and a date"
         elif ! git -C "$dir" merge-base --is-ancestor "$v" HEAD; then fail "the accepted commit $sha is not in the current branch: the docs would describe code that is not here"; fi
         [ "$mode" = Fast ] || [ -s "$dir/release.md" ] || section spec.md release | grep -qiE "^(не выпускаем|not released)" ||
           echo "WARN  spec.md has a release plan and there is no release.md: ask the user whether the release is still ahead" ;;
    esac
  fi
  words archive.md confirmed || fail "archive.md: 'confirmed:' needs the user's words and a date"
  need archive.md postponed

  # Every file has a decision
  section archive.md moves | awk -F"|" '
    /^\|[-: |]+$/ { on = 1; next }
    on && /^\|/ { for (i = 2; i <= 4; i++) { gsub(/^[ \t`]+|[ \t`]+$/, "", $i); if ($i == "") $i = "?" }; print $2 "\t" $3 "\t" $4 }' > "$tmp"
  [ -s "$tmp" ] || fail "archive.md: aad:moves has no rows"
  while IFS= read -r s; do fail "archive.md: $s"; done < <(
    (cd "$dir" && find . -type f ! -name .DS_Store ! -path ./archive.md | sed 's|^\./||' | sort) | awk -F"\t" '
      NR == FNR { p[++n] = $1; next }
      { hit = 0; for (i = 1; i <= n; i++) if ($0 == p[i] || (p[i] ~ /\/$/ && index($0, p[i]) == 1)) { used[i] = 1; hit = 1 }
        if (!hit) print "no decision for " $0 }
      END { for (i = 1; i <= n; i++) if (!(i in used)) print "no such file or folder: " p[i] " (a folder ends with /)" }' "$tmp" -)
  while IFS=$'\t' read -r row decision v; do
    [ "$v" != "?" ] || fail "archive.md: $row: the last column is empty"
    case $decision in
      "drop: "*[![:space:]]*) ;;
      "move -> "*)
        while IFS= read -r t; do
          t=$(printf '%s' "$t" | sed -E 's/^[ `]+|[ `]+$//g')
          case $t in ""|/*|*..*|"$rel"|"$rel"/*) fail "archive.md: $row: the target must be a path from the repo root, outside the task folder: '$t'" ;;
            *) [ -s "$top/$t" ] || fail "archive.md: $row: $t does not exist" ;; esac
        done < <(printf '%s\n' "${decision#move -> }" | tr "," "\n") ;;
      *) fail "archive.md: $row: the decision must be 'move -> <path>' or 'drop: <reason>'" ;;
    esac
  done < "$tmp"

  # What stays
  if [ -s "$dir/../done/$id.md" ]; then
    grep -qE '\{\{|TODO|TBD' "$dir/../done/$id.md" && fail "$parent/done/$id.md: unfilled placeholders"
    grep -q '^full:' "$dir/../done/$id.md" || fail "$parent/done/$id.md: the line 'full:' is missing (archive.sh fills it)"
  else fail "$parent/done/$id.md is missing (templates/done.md)"; fi
  for s in behaviour decisions architecture; do
    v=$("$here/docs-map.sh" "$dir/.." $s)
    [ -n "$v" ] || fail "SETUP.md: aad:docs-map has no place for $s (a path, or none)"
  done

  # References that would break. Other task folders may be approved and must not be edited: only a warning.
  re="(${parent##*/}|\\.\\.)/$(printf '%s' "$id" | sed 's/[].[*^$+?(){}|\\]/\\&/g')([^A-Za-z0-9_-]|\$)"
  hits=$({ git -C "$top" grep --untracked -lIE "$re" -- . ":(exclude)$rel" ":(exclude)$parent/done/$id.md"
           (cd "$top" && grep -rlIE "$re" "$parent" --exclude-dir="$id" 2>/dev/null | grep -vxF "$parent/done/$id.md"); } | sort -u)
  while IFS= read -r s; do
    case $s in
      "") ;;
      "$parent"/done/*) fail "$s still refers to $rel" ;;
      "$parent"/*/*) echo "WARN  $s refers to $rel (another task, left as it is)" ;;
      *) fail "$s still refers to $rel" ;;
    esac
  done <<< "$hits"
}
tmp=$(mktemp); trap 'rm -f "$tmp" "$tmp.docs"' EXIT
mode=''; ui=''; flow=''; short=0

case $cmd in
  stage) case ${3:-} in 0[1-9]|10) check_upto "$3" ;; *) usage ;; esac ;;
  approve)
    [ -n "${3:-}" ] || { echo "the user's words of approval are required"; exit 2; }
    check_upto 10
    base=$(git -C "$dir" rev-parse HEAD 2>/dev/null) || fail "not a git repository with a commit"
    [ "$flow" != hotfix ] || base=$(git -C "$dir" rev-parse --verify "$(field spec.md base)^{commit}" 2>/dev/null)   # production, not HEAD
    if [ $errors -eq 0 ]; then
      { echo "approved: $(date '+%Y-%m-%d %H:%M')"; printf 'words: %s\n' "$(printf '%s' "$3" | tr '\n' ' ')"; echo "base: $base"
        (cd "$dir" && docs | tr "\n" "\0" | xargs -0 shasum -a 256 | sed 's/^/sha256: /'); } > "$dir/approval.txt"
    fi ;;
  run) check_approved ;;
  finish)
    commit=$(git -C "$dir" rev-parse --verify "${3:-}^{commit}" 2>/dev/null) || { echo "unknown commit: ${3:-}"; exit 2; }
    check_approved; check_result "$commit" normal ;;
  release)
    check_approved
    accepted=$(field report.md accepted)
    sha=$(printf "%s" "$accepted" | grep -oE "[0-9a-f]{7,40}" | head -1)
    commit=$([ -n "$sha" ] && git -C "$dir" rev-parse --verify "$sha^{commit}" 2>/dev/null)
    [ -n "$commit" ] || fail "report.md: 'accepted:' must hold the accepted commit and the user's words"
    check_result "$commit" strict
    if [ "$mode" != Fast ] || [ "$flow" = hotfix ]; then
      ! section spec.md release | grep -qiE "^(не выпускаем|not released)" || fail "spec.md: this task is not meant to be released"
    fi ;;
  close) check_close ;;
  archive) check_archive ;;
  *) usage ;;
esac
if [ $errors -gt 0 ]; then echo "$errors problem(s)"; exit 1; fi
echo "OK ($mode)"
# Time per stage (time.sh). It never changes the result of the check
case $cmd in stage) e=$3 ;; run) exit 0 ;; *) e=$cmd ;; esac
"$here/time.sh" event "$dir" "$e" >/dev/null 2>&1 || echo "WARN  time not recorded (time.sh event)"
case $cmd in approve|finish|archive) "$here/time.sh" total "$dir" 2>/dev/null ;; esac
exit 0
