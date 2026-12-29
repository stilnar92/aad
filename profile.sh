#!/usr/bin/env bash
# Which profile (profiles/<name>.md) belongs to this directory?
#   profile.sh [dir]   prints the path of the profile, or nothing. Exit 1: several match, exit 2: no such directory.
# The origin remote decides. The path counts only where there is no origin (a parent folder of repos, a new repo).
set -u
here=$(cd "$(dirname "$0")" && pwd)
dir=$(cd "${1:-$PWD}" 2>/dev/null && pwd -P) || { echo "no such directory: ${1:-}" >&2; exit 2; }
origin=$(git -C "$dir" remote get-url origin 2>/dev/null)
found=''; n=0
for p in "$here"/profiles/*.md; do
  case ${p##*/} in _*|'*.md') continue ;; esac
  if [ -n "$origin" ]; then
    want=$(sed -n 's/^match-remote:[[:space:]]*//p' "$p" | head -1)
    [ -n "$want" ] || continue
    case $origin in *"$want"*) ;; *) continue ;; esac
  else
    want=$(sed -n 's/^match-path:[[:space:]]*//p' "$p" | head -1)
    [ -n "$want" ] || continue
    case $want in "~"*) want=$HOME${want#\~} ;; esac
    want=$(cd "$want" 2>/dev/null && pwd -P) || continue
    case $dir/ in "$want"/*) ;; *) continue ;; esac
  fi
  found=$found$p$'\n'; n=$((n + 1))
done
[ -n "${AAD_NO_BEGIN:-}" ] || "$here/time.sh" begin "$dir" >/dev/null 2>&1   # work on a task starts here
[ $n -le 1 ] || { printf 'several profiles match %s:\n%s' "$dir" "$found" >&2; exit 1; }
printf '%s' "$found"
