#!/usr/bin/env bash
# Tests of check.sh for every flow and mode. Usage: tests/flows.sh
# Each group works in its own temporary git repo, so they run in parallel.
set -u
check=$(cd "$(dirname "$0")/.." && pwd)/check.sh
export AAD_TIME_DIR=$(mktemp -d)
root=$(mktemp -d); trap 'rm -rf "$root" "$AAD_TIME_DIR"' EXIT
today=$(date +%Y-%m-%d)
day() { date -j -v"$1"d +%Y-%m-%d 2>/dev/null || date -d "$1 day" +%Y-%m-%d; }

ok()  { local n=$1 o; shift; if o=$("$check" "$@" 2>&1); then echo "pass  $n"; else printf 'FAILED %s\n%s\n' "$n" "$o"; fi; }
no()  { local n=$1 want=$2 o; shift 2   # must be refused, and for the expected reason
  if o=$("$check" "$@" 2>&1); then echo "FAILED $n: accepted"
  elif grep -qF -- "$want" <<< "$o"; then echo "pass  $n"
  else printf 'FAILED %s: refused for another reason\n%s\n' "$n" "$o"; fi; }
sub() { perl -0pi -e "$2" "$d/$1"; }
s() { printf '<!-- aad:%s -->\n%s\n\n' "$1" "${2:-text}"; }
m='```mermaid
graph TD
```'

# make <flow> <mode> <ui>: a complete task in $d; Mermaid diagrams, as in tasks without "diagrams:"
make() {
  local flow=$1 mode=$2 ui=$3 rows=$4 n f repo
  repo=$root/$flow-$mode-$ui; d=$repo/tasks/X-1; mkdir -p "$d"
  git -C "$repo" init -q; git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m base
  sha=$(git -C "$repo" rev-parse HEAD)
  git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m later
  { echo "mode: $mode"; echo "flow: $flow"; echo "profile: none"; echo "ui: $ui"; echo "research: ${5:-none: known}"
    echo "confirmed: \"yes\", $today"; [ "$flow" != hotfix ] || echo "docs-due: $(day +1)"; [ "$flow" != spike ] || echo "question: is it worth it, 1 day"
    for n in $rows; do
      case $n in 01) f=stages ;; 02) f=context ;; 03) f=slot ;; 04) f=domain ;; 05) f=decisions ;; 06) f=behaviour ;; 07) f=ui ;; 08) f=design ;; 09) f=spec ;; 10) f=readiness ;; esac
      echo "| $n | done | $f.md | |"
    done; } > "$d/stages.md"
  { s facts; [ "$mode" = Fast ] || [ "$flow" = bugfix ] || s c4 "$m"; } > "$d/context.md"
  s decisions > "$d/decisions.md"
  case $flow in
    bugfix|hotfix) { echo "reproduced: yes"; echo "cause: proven"; for n in symptom reproduction; do s $n; done
        s hypotheses "| HY-01 | a | b | c | d |"; s cause; s fix; } > "$d/diagnosis.md" ;;
    refactor) { s invariants "| I-01 | a | b | c |"; s allowed; } > "$d/invariants.md" ;;
    new|existing) { for n in events commands actors policies external hotspots confirmed; do s $n; done; s board "$m"; } > "$d/event-storming.md"
        { s terms; s rules; s examples; s model "$m"; } > "$d/domain.md"
        { s flow "$m"; s states "$m"; s errors; } > "$d/behaviour.md" ;;
  esac
  [ "$ui" = no ] || { s screens "S-01
$m"; for n in wireframes style confirmed; do s $n; done; s mockups "| S-01 | empty | 390 | https://example.com |"; } > "$d/ui.md"
  { case $flow in refactor) s c4 "$m" ;; new|existing) for n in c4 sequence dataflow; do s $n "$m"; done ;; esac
    s alternatives; s seams; [ "$mode" != Critical ] || s threats "| TH-01 | a | b | c |"; } > "$d/design.md"
  { echo "mode: $mode"; echo "flow: $flow"; echo "finish: branch"; echo "allow: none"; echo "shared: none"; echo "reviewers: claude"; echo "executors: claude"; echo "external-code: none"
    [ "$flow" != hotfix ] || echo "base: $sha"
    for n in problem scope rights context behaviour design docs limits "done"; do s $n; done
    s release "deploy, rollback: git revert"
    s criteria "| AC-01 | I-01 S-01 | run | ok |"; s environment "| E-01 | true | ok |"
    s unknowns "| U-01 | a | b | c | yes |"; s tasks "| T-01 | a | api | - | AC-01 | b | c |"; } > "$d/spec.md"
  { echo "secrets: none"; for n in tools commands services access accounts secrets; do s $n; done; } > "$d/../SETUP.md"
  { s executor; s reviews claude; s verdict "blocking: 0"; } > "$d/readiness.md"
}
# advice <stage> <who> [result]: one row
advice() { echo "| $1 | $2 | ${3:-ok} | a point | none |" >> "$d/advice.md"; }
full() { local n="$1/$2 ui=$3"; ok "$n stage 10" stage "$d" 10; ok "$n approve" approve "$d" "go"; ok "$n run" run "$d"; }

g_old() {
  local f=$1
  make $f Fast no "01 02 05 09 10"; full $f Fast no
  make $f Standard yes "01 02 03 04 05 06 07 08 09 10"; full $f Standard yes
  echo x >> "$d/context.md"; no "$f edit after approval" "changed after approval" run "$d"
  rm "$d/domain.md"; no "$f needs the domain" "domain.md is missing" stage "$d" 10
  make $f Critical no "01 02 03 04 05 06 08 09 10"; full $f Critical no
  no "close needs spike or hotfix" "close is only for" close "$d"
  sub stages.md 's/flow: .*/flow: other/'; no "unknown flow" "flow must be" stage "$d" 01
}
g_bugfix() {
  make bugfix Fast no "01 02 03 05 09 10"; full bugfix Fast no
  make bugfix Critical no "01 02 03 05 08 09 10"; full bugfix Critical no
  sub design.md 's/TH-01/x/'; no "bugfix Critical needs threats" "needs threats" stage "$d" 10
  make bugfix Standard yes "01 02 03 05 07 09 10"; full bugfix Standard yes
  echo x >> "$d/diagnosis.md"; no "diagnosis is approved too" "changed after approval" run "$d"
  sub diagnosis.md 's/cause: proven/cause: unknown/'; no "bugfix unknown cause" "cause must be proven" stage "$d" 03
  sub diagnosis.md 's/reproduced: yes/reproduced: no/'; no "bugfix not reproduced" "reproduced must be yes" stage "$d" 03
  sub stages.md 's/\| 03 \| done \| slot.md \| \|/| 03 | skipped | slot.md | "skip it", 2026-01-01 |/'; no "bugfix slot 03 skipped" "cannot be skipped" stage "$d" 03
}
g_refactor() {
  make refactor Fast no "01 02 03 05 09 10"; full refactor Fast no
  make refactor Critical no "01 02 03 05 08 09 10"; full refactor Critical no
  make refactor Standard no "01 02 03 05 08 09 10"; full refactor Standard no
  sub invariants.md 's/(\| I-01 .*)/$1\n| I-02 | a | b | c |/'; no "invariant without a criterion" "no criterion proves invariant I-02" stage "$d" 10
  sub invariants.md 's/\| I-02 \| a/| I-02 | /'; no "invariant with an empty column" "a column is empty" stage "$d" 03
  sub stages.md 's/ui: no/ui: yes/'; no "refactor with screens" "cannot change screens" stage "$d" 01
}
g_hotfix() {
  local o
  make hotfix Critical no "01 03 08 09 10"; full hotfix Critical no
  make hotfix Fast no "01 03 09 10"; sub diagnosis.md 's/cause: proven/cause: unknown/; s/reproduced: yes/reproduced: no/'; full hotfix Fast no
  if grep -qx "base: $sha" "$d/approval.txt"; then echo "pass  hotfix base is production"; else echo "FAILED hotfix base is not production"; fi
  no "close without a postmortem" "postmortem.md is missing" close "$d"
  { echo "cause: proven"; echo "merged: $sha -> HEAD"; echo "closed: \"fine\", $today"; for o in timeline cause missed test fix; do s $o; done; } > "$d/postmortem.md"
  ok "hotfix close" close "$d"
  sub postmortem.md 's/^merged: .*$/merged: HEAD -> HEAD~1/m'; no "hotfix not merged back" "is not in HEAD~1" close "$d"
  sub postmortem.md 's/^merged: .*$/merged: none: replaced/m; s/^closed: .*$/closed:/m'; no "hotfix closed without words" "closed:" close "$d"
  # an overdue neighbour warns and does not block
  cp -R "$d" "$d/../X-2"; rm "$d/../X-2/postmortem.md"; o=$(day -3); sub ../X-2/stages.md "s/docs-due: .*/docs-due: $o/"
  if o=$("$check" stage "$d" 01) && grep -q "WARN  hotfix X-2" <<< "$o"; then echo "pass  overdue hotfix warns"; else echo "FAILED overdue hotfix: $o"; fi
  rm -r "$d/../X-2"
  cp "$d/spec.md" "$d/spec.bak"
  sub spec.md 's/, rollback: git revert//'; no "hotfix without rollback" "how to roll back" stage "$d" 10
  cp "$d/spec.bak" "$d/spec.md"; sub spec.md 's/^base: .*$/base:/m'; no "hotfix without base" "base must be" stage "$d" 10
  o=$(day +5); sub stages.md "s/docs-due: .*/docs-due: $o/"; no "hotfix with a late due date" "more than one day" stage "$d" 01
  sub stages.md 's/mode: Fast/mode: Standard/'; no "Standard hotfix" "Fast or Critical" stage "$d" 01
}
g_spike() {
  make spike Fast no "01 02" task
  { echo "outcome: dont"; echo "confirmed: \"not worth it\", $today"; echo "knowledge: K-001"
    s questions "| Q-01 | a | b | c | d |"; s limits; s options; s experiments "none: read the docs"; s choice; } > "$d/research.md"
  echo "| K-001 | a |" > "$d/../KNOWLEDGE.md"
  ok "spike stage 02" stage "$d" 02; ok "spike close" close "$d"
  no "spike run" "a spike has no stage" run "$d"; no "spike approve" "a spike has no stage" approve "$d" "go"
  sub research.md 's/K-001/K-009/'; no "spike decision not saved" "K-009 is not in" close "$d"
  sub research.md 's/^confirmed: .*$/confirmed: -/m'; no "spike without the user" "needs the user" close "$d"
  sub stages.md 's/^question: .*$/question: -/m'; no "spike without a question" "needs question" stage "$d" 01
  sub stages.md 's/research: task/research: none: x/'; no "spike without research" "a spike needs research" stage "$d" 01
}
g_advice() {
  local n root=$root/advice   # its own directory: the groups run in parallel
  make existing Standard yes "01 02 03 04 05 06 07 08 09 10" task
  { s questions "| Q-01 | a | b | c | d |"; s limits; s options; s experiments "none: read the docs"; s choice; } > "$d/research.md"
  ok "task from before advisers" stage "$d" 10
  sub stages.md "s/^ui:/advisers: codex, agy\nui:/m"; ok "advisers not needed in 01" stage "$d" 01
  no "stage without advice" "no adviser for stage 02" stage "$d" 02
  for n in 02 03 04 05 06 07; do advice $n codex; done; ok "one adviser is enough before 08" stage "$d" 07
  advice 08 codex; no "design needs all" "stage 08 needs every adviser, agy" stage "$d" 08
  advice 08 agy "not performed: limit"; ok "not performed counts" stage "$d" 08
  no "research needs all" "no adviser for stage R" stage "$d" 09
  advice R codex; advice R agy; ok "research with advice" stage "$d" 09
  no "advisers review the document" "adviser codex is missing" stage "$d" 10
  sub spec.md "s/^reviewers: .*/reviewers: claude, codex, agy/m"; sub readiness.md "s/^claude\$/claude, codex; agy not performed: limit/m"
  full existing Standard "yes, advisers"; echo x >> "$d/advice.md"; ok "advice.md is not approved text" run "$d"
  sub advice.md "s/\\| a point \\| none \\|/| | none |/"; no "advice with an empty column" "a column is empty" stage "$d" 02
  sub stages.md "s/^advisers: .*/advisers: none: company code/m"; rm "$d/advice.md"; ok "advisers none" stage "$d" 10
  sub stages.md "s/^advisers: .*/advisers: none:/m"; no "none without a reason" "advisers:" stage "$d" 01
  sub stages.md "s/^advisers: .*/advisers: codex, gemini/m"; no "unknown adviser" "advisers:" stage "$d" 01
  make bugfix Standard no "01 02 03 05 09 10"; sub stages.md "s/^ui:/advisers: codex, agy\nui:/m"; advice 02 agy; advice 03 agy
  no "diagnosis needs all" "stage 03 needs every adviser, codex" stage "$d" 03
  make bugfix Fast no "01 02 03 05 09 10"; sub stages.md "s/^ui:/advisers: codex, agy\nui:/m"
  ok "Fast without advice before the gate" stage "$d" 09; no "Fast gate" "no adviser in aad:reviews" stage "$d" 10
  sub readiness.md "s/^claude\$/agy: nothing found/m"; ok "Fast gate with one adviser" stage "$d" 10
}
c() { git -C "$repo" add -A && git -C "$repo" -c user.name=t -c user.email=t@t commit -qm "${1:-c}"; }
# finished <flow> <mode> [stages]: an accepted, sorted task in $d, ready for archive.sh; $repo is its repo
finished() {
  make "$1" "$2" no "${3:-01 02 05 09 10}"; repo=${d%/tasks/X-1}
  mkdir -p "$d/mockups" "$repo/docs" "$d/../done"; echo m > "$d/mockups/a b.html"; echo now > "$repo/docs/now.md"
  s docs-map "| behaviour | docs/now.md |
| decisions | none |
| architecture | none |" >> "$d/../SETUP.md"
  echo "accepted: $sha; \"ok\", $today" > "$d/report.md"; echo released > "$d/release.md"
  { echo "confirmed: \"yes, clean it\", $today"; echo "cancelled: -"
    s moves "| File | Decision | What |
|---|---|---|
| mockups/ | drop: in the code | screens |
$(cd "$d" && for f in [!a]*.md; do echo "| $f | move -> docs/now.md | rules |"; done)"; s postponed nothing; } > "$d/archive.md"
  printf 'commit: x\nfull:\n' > "$d/../done/X-1.md"
}
a=${check%check.sh}archive.sh
g_archive_check() {
  local root=$root/archive repo o keep
  finished existing Fast; c; ok "archive accepted" archive "$d"
  keep=$(cat "$d/archive.md")
  back() { echo "$keep" > "$d/archive.md"; }
  sub archive.md 's/^\| spec\.md.*\n//m'; no "archive: file without a row" "no decision for spec.md" archive "$d"; back
  sub archive.md 's/\| mockups\/ /| mockup\/ /'; no "archive: row for nothing" "no such file or folder: mockup/" archive "$d"; back
  sub archive.md 's/move -> docs\/now\.md/move -> docs\/no.md/'; no "archive: missing target" "docs/no.md does not exist" archive "$d"; back
  sub archive.md 's/move -> docs\/now\.md/move -> tasks\/X-1\/spec.md/'; no "archive: target in the folder" "outside the task folder" archive "$d"; back
  sub archive.md 's/drop: in the code/drop/'; no "archive: drop without a reason" "the decision must be" archive "$d"; back
  sub archive.md 's/^confirmed: .*/confirmed:/m'; no "archive: not confirmed" "'confirmed:' needs" archive "$d"; back
  sub report.md 's/"ok", //'; no "archive: accepted without words" "'accepted:' must hold" archive "$d"
  echo "accepted:" > "$d/report.md"; no "archive: not accepted" "'accepted:' must hold" archive "$d"
  sub archive.md "s/^cancelled: -/cancelled: \"not needed\", $today/m"; ok "archive cancelled" archive "$d"; back
  git -C "$repo" checkout -q -b other; echo z > "$repo/z"; c; o=$(git -C "$repo" rev-parse HEAD); git -C "$repo" checkout -q -
  echo "accepted: $o; \"ok\", $today" > "$d/report.md"; no "archive: commit not merged" "is not in the current branch" archive "$d"
  git -C "$repo" checkout -q -- tasks
  echo "approved: x" > "$d/approval.txt"; "${check%check.sh}guard.sh" on "$d" >/dev/null
  no "archive: guard is on" "the guard is on" archive "$d"; rm -f "$repo/.git/aad-runs" "$d/approval.txt"
  echo "see tasks/X-1/spec.md" > "$repo/code.go"; no "archive: reference in the code" "code.go still refers" archive "$d"
  echo "see tasks/X-10/spec.md and tasks/done/X-1.md" > "$repo/code.go"; ok "archive: other ids are not references" archive "$d"
  echo "../X-1/" >> "$d/../KNOWLEDGE.md"; no "archive: reference in the knowledge" "KNOWLEDGE.md still refers" archive "$d"; rm "$d/../KNOWLEDGE.md"
  mkdir "$d/../X-2"; sed "s|^confirmed:.*|confirmed: yes, tasks/X-1|" "$d/stages.md" > "$d/../X-2/stages.md"
  o=$("$check" archive "$d" 2>&1) && grep -q "WARN  tasks/X-2/stages.md" <<< "$o" && echo "pass  archive: another task only warns" || printf 'FAILED another task only warns\n%s\n' "$o"
  o=$("$check" stage "$d/../X-2" 01 2>&1); grep -q "not archived: X-1\." <<< "$o" && echo "pass  not archived: warning" || printf 'FAILED not archived warning\n%s\n' "$o"
  rm -r "$d/../X-2"; c
}
g_archive_git() {
  local root=$root/removed repo o
  finished existing Fast; c
  echo x > "$d/new.txt"; sub archive.md 's/(\| mockups\/ .*\n)/$1| new.txt | drop: x | x |\n/'
  o=$("$a" "$d" 2>&1); grep -q "not committed" <<< "$o" && [ -f "$d/new.txt" ] && echo "pass  archive.sh: uncommitted file" || printf 'FAILED uncommitted file\n%s\n' "$o"
  c; echo more >> "$repo/docs/now.md"
  o=$("$a" "$d" 2>&1); grep -q "commit it first" <<< "$o" && [ -f "$d/new.txt" ] && echo "pass  archive.sh: uncommitted document" || printf 'FAILED uncommitted document\n%s\n' "$o"
  c; echo later > "$repo/later"; c; cp -R "$d" "$root/copy"; touch "$d/.DS_Store"
  o=$("$a" "$d" 2>&1); [ ! -e "$d" ] && grep -q '^full: git show' "$repo/tasks/done/X-1.md" && echo "pass  archive.sh: removed" || printf 'FAILED removed\n%s\n' "$o"
  eval "$(sed -n 's/^Commit: git/git -c user.name=t -c user.email=t@t/p' <<< "$o")" >/dev/null && [ -z "$(git -C "$repo" status --porcelain)" ] && echo "pass  archive.sh: printed commit" || echo "FAILED printed commit"
  (cd "$repo" && eval "$(sed -n 's/^full: .*; //p' tasks/done/X-1.md)"); diff -r "$root/copy" "$d" && echo "pass  archive.sh: restored from the summary" || echo "FAILED restored"
}
g_archive_ignored() {
  local root=$root/ignored repo o
  finished existing Standard; echo "/tasks/" > "$repo/.gitignore"; c; cp -R "$d" "$root/copy"
  o=$(AAD_ARCHIVE=$root/away "$a" "$d" 2>&1); [ ! -e "$d" ] && diff -r "$root/copy" "$root/away/existing-Standard-no/X-1" && grep -q "^full: $root/away" "$repo/tasks/done/X-1.md" && echo "pass  archive.sh: ignored folder is moved" || printf 'FAILED moved\n%s\n' "$o"
  cp -R "$root/copy" "$d"; o=$(AAD_ARCHIVE=$root/away "$a" "$d" 2>&1); grep -q "already exists" <<< "$o" && [ -d "$d" ] && echo "pass  archive.sh: never overwrites" || printf 'FAILED overwrites\n%s\n' "$o"
  rm "$d/release.md"; sub archive.md 's/^\| release\.md.*\n//m'
  o=$("$check" archive "$d" 2>&1) && grep -q "whether the release is still ahead" <<< "$o" && echo "pass  archive: release still ahead" || printf 'FAILED release ahead\n%s\n' "$o"
  sub ../SETUP.md 's/\| behaviour \| docs\/now\.md/| behaviour | -/'; no "archive: no docs map" "no place for behaviour" archive "$d"
}
g_archive_ended() {
  local root=$root/ended repo
  finished spike Fast; sub stages.md 's/research: .*/research: task/'
  no "archive: spike not closed" "research.md is missing" archive "$d"
  { echo "outcome: dont"; echo "confirmed: \"no\", $today"; echo "knowledge: K-001"
    s questions "| Q-01 | a | b | c | d |"; s limits; s options; s experiments "none: docs"; s choice; } > "$d/research.md"
  echo "| K-001 | a |" > "$d/../KNOWLEDGE.md"; sub archive.md 's/(\| mockups\/ .*\n)/$1| research.md | drop: K-001 | numbers |\n/'
  ok "archive spike" archive "$d"
  finished hotfix Fast "01 03 09 10"; no "archive: hotfix not closed" "postmortem.md is missing" archive "$d"
  { echo "cause: proven"; echo "merged: none: production is the main branch"; echo "closed: \"ok\", $today"; for n in timeline cause missed test fix; do s $n; done; } > "$d/postmortem.md"
  sub archive.md 's/(\| mockups\/ .*\n)/$1| postmortem.md | drop: a test covers it | history |\n/'; "$check" approve "$d" go >/dev/null
  sub archive.md 's/(\| mockups\/ .*\n)/$1| approval.txt | drop: process | hashes |\n/'; ok "archive hotfix" archive "$d"
}
for g in "old new" "old existing" bugfix refactor hotfix spike advice archive_check archive_git archive_ignored archive_ended; do g_$g > "$root/${g// /-}.out" 2>&1 & done; wait
cat "$root"/*.out
bad=$(cat "$root"/*.out | grep -vc '^pass  '); echo "$(cat "$root"/*.out | grep -c '^pass  ') passed, $bad other line(s)"
[ "$bad" -eq 0 ]
