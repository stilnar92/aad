#!/usr/bin/env bash
# Removes the folder of a finished task after check.sh archive passes (references/archive-guide.md).
#   archive.sh <task-dir>
# Folder in git: everything must be committed; then git rm, and the summary names the commit that still has it.
# Folder ignored by git: moved to ~/.claude/aad-archive/<repo>/<ID>/ (AAD_ARCHIVE replaces the first part), never deleted.
# Does not commit: prints the command.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 1 ] || { sed -n '2,6p' "$0"; exit 2; }
dir=$(cd "$1" 2>/dev/null && pwd -P) || { echo "no such directory: $1"; exit 2; }
stop() { echo "NOT ARCHIVED: $*"; exit 1; }
"$here/check.sh" archive "$dir" || stop "check.sh archive failed"

id=${dir##*/}; summary=$(dirname "$dir")/done/$id.md
top=$(git -C "$dir" rev-parse --show-toplevel); rel=$(git -C "$dir" rev-parse --show-prefix); rel=${rel%/}
cd "$top" || exit 2
full() { V=$1 perl -pi -e 's/^full:.*/full: $ENV{V}/' "$summary" && grep -qF "full: $1" "$summary" || stop "cannot write 'full:' in $summary"; }

if [ -n "$(git ls-files -- "$rel" | head -1)" ]; then
  # .DS_Store is the only file that may be lost
  left=$(git status --porcelain --ignored --untracked-files=all -- "$rel" | grep -v '\.DS_Store$')
  [ -z "$left" ] || stop "not committed or ignored by git, would be lost:"$'\n'"$left"
  # The new documents must be in git before the old ones leave it
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    left=$(git status --porcelain --ignored -- "$f")
    [ -z "$left" ] || stop "commit it first: $left"
  done < <(echo "${rel%/*}/done/$id.md"
    sed -nE 's/^\|[^|]*\|[ `]*move -> ([^|]*)\|.*/\1/p' "$dir/archive.md" | tr "," "\n" | sed -E 's/^[ `]+|[ `]+$//g' | sort -u)
  commit=$(git log -1 --format=%h --abbrev=12 -- "$rel")
  full "git show $commit:$rel/spec.md; git restore --source=$commit -- $rel"
  git rm -rq -- "$rel" || stop "git rm failed"
  [ ! -d "$rel" ] || { find "$rel" -name .DS_Store -delete; find "$rel" -depth -type d -empty -delete; }
  echo "REMOVED $rel (still in $commit)"
  echo "Commit: git -C '$top' commit -m 'Archive $id' -- '$rel' '${rel%/*}/done/$id.md'"
elif git check-ignore -q "$rel/stages.md"; then
  to=${AAD_ARCHIVE:-$HOME/.claude/aad-archive}/$(basename "$top")/$id
  [ ! -e "$to" ] || stop "$to already exists"
  mkdir -p "$(dirname "$to")" && mv "$dir" "$to" || stop "cannot move to $to"
  full "$to"
  echo "MOVED $rel -> $to"
else stop "$rel is not in git. Commit it first (or ignore tasks/, then it is moved to a local archive)"; fi
