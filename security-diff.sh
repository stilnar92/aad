#!/usr/bin/env bash
# Security review of one change with Cloudflare's diff review (vendor/security-audit): packet -> reviewer -> gate.
#   security-diff.sh <claude|codex|opencode|agy> <repo> <base> <commit> <output-dir> [task-dir]
# output-dir must be outside the repo. task-dir: where usage.tsv records the tokens. Result: review-comment.md, review-result.json. Limits: see review.sh.
# Exit: 0 nothing blocking, 1 blocking findings, 3 not performed, 4 only part of the change was reviewed, 2 usage.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 5 ] || [ $# -eq 6 ] || { sed -n '2,5p' "$0"; exit 2; }
who=$1; repo=$(cd "$2" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) || { echo "not a repository: $2"; exit 2; }
mkdir -p "$5" && out=$(cd "$5" && pwd -P) || exit 2
case $out/ in "$(cd "$repo" && pwd -P)"/*) echo "output-dir must be outside the repo"; exit 2 ;; esac
none() { echo "NOT PERFORMED (security-diff, $who): $*" | tee "$out/review-comment.md"; exit 3; }
command -v node >/dev/null || none "Node.js 18+ is needed"
base=$(git -C "$repo" rev-parse --verify "$3^{commit}" 2>/dev/null) || none "unknown base $3"
sha=$(git -C "$repo" rev-parse --verify "$4^{commit}" 2>/dev/null) || none "unknown commit $4"
v=$here/vendor/security-audit/diff-review
rm -f "$out"/review-{packet,comment}.md "$out"/review-{meta,result}.json "$out/review-output.txt"
node "$v/build-packet.cjs" --repo "$repo" --base "$base" --head "$sha" --out "$out/review-packet.md" --meta "$out/review-meta.json"
case $? in 0) ;; 10) echo "nothing to review: only documentation, tests, lockfiles or generated files" | tee "$out/review-comment.md"; exit 0 ;; *) none "the packet was not built" ;; esac
AAD_USAGE=${6:--} "$here/review.sh" "$who" "$repo" "$sha" "$out/review-packet.md" "$out/review-output.txt" || none "$(tail -c 400 "$out/review-output.txt" 2>/dev/null)"
node "$v/gate.cjs" --input "$out/review-output.txt" --meta "$out/review-meta.json" --repo "$repo" --markdown "$out/review-comment.md" --json "$out/review-result.json"
code=$?
case $code in 0|1|4) echo "-> $out/review-comment.md"; exit $code ;; *) none "the reviewer's answer could not be read (gate exit $code), see $out/review-output.txt" ;; esac
