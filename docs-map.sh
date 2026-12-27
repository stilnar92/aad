#!/usr/bin/env bash
# Where lasting documents of the project live: section aad:docs-map of SETUP.md.
#   docs-map.sh <tasks-dir> <behaviour|decisions|architecture>
# Prints the path from the repo root or "none"; nothing if it is not filled.
set -u
[ $# -eq 2 ] || { sed -n '2,4p' "$0"; exit 2; }
[ -f "$1/SETUP.md" ] || exit 0
awk -F"|" -v k="$2" '
  index($0, "<!-- aad:docs-map -->") { on = 1; next }
  on && (/<!-- aad:/ || /^##? /) { exit }
  on && /^\|/ { for (i = 2; i <= 3; i++) gsub(/^[ \t`]+|[ \t`]+$/, "", $i); if ($2 == k) { if ($3 != "-") print $3; exit } }' "$1/SETUP.md"
