#!/usr/bin/env bash
# Project secrets in the macOS Keychain. Agents use them by name and do not see the values.
#   secret.sh set      <project/env> <NAME> [--paste]   you type it (hidden) or take it from the clipboard
#   secret.sh generate <project/env> <NAME>             random password, e.g. for a new test user
#   secret.sh list     <project/env>                    names only
#   secret.sh has      <project/env> <NAME>...          exit 1 if any is missing
#   secret.sh run      <project/env> <NAME,NAME> -- <command...>   values as env variables, hidden in output
#   secret.sh dotenv   <project/env> <file> <NAME>...   write a git-ignored .env file for the app
#   secret.sh scan     <project/env> <repo> [base [commit]]  find stored values in files (not git-ignored) and in commits since base
#   secret.sh scan     <project/env> --files <dir>      the same in every file of a directory, ignored ones too
#   secret.sh rm       <project/env> <NAME>             asks you first
# env is local, test or prod. run and dotenv with prod ask for confirmation in a terminal, so an unattended agent cannot use them.
# This prevents accidental leaks. It is not a wall against a malicious program running as your user.
set -u
usage() { sed -n '2,13p' "$0"; exit 2; }
die() { echo "secret.sh: $*" >&2; exit 1; }
[ $# -ge 2 ] || usage
[ "$(uname)" = Darwin ] || die "needs macOS Keychain"
cmd=$1; scope=$2; shift 2
[[ $scope =~ ^[A-Za-z0-9._-]+/(local|test|prod)$ ]] || die "scope must be <project>/local, /test or /prod"
service=aad/$scope
name_ok() { [[ $1 =~ ^[A-Z][A-Z0-9_]*$ ]] || die "bad name '$1': use LIKE_THIS"; }
person() { # a real terminal is required, which an unattended agent does not have
  local answer
  { printf '%s Type "%s" to continue: ' "$1" "$scope" > /dev/tty; } 2>/dev/null || die "$1 This needs you, in a terminal."
  IFS= read -r answer < /dev/tty && [ "$answer" = "$scope" ] || die "cancelled"
}
get() { security find-generic-password -s "$service" -a "$1" -w 2>/dev/null; }
exists() { security find-generic-password -s "$service" -a "$1" >/dev/null 2>&1; }
names() { security dump-keychain 2>/dev/null | awk -F'"' -v s="$service" '
  /^keychain:/ { a = "" } /"acct"<blob>=/ { a = $4 } /"svce"<blob>=/ { if ($4 == s) print a }' | sort -u; }
store() { # value goes through stdin as hex, never in arguments
  local hex
  [ -n "$2" ] || die "empty value"
  printf '%s' "$2" | LC_ALL=C grep -q '[^ -~]' && die "only single-line printable ASCII values are supported"
  [ ${#2} -le 1500 ] || die "too long (max 1500): use a file and store its path"
  hex=$(printf '%s' "$2" | xxd -p | tr -d '\n')
  printf 'add-generic-password -U -s "%s" -a "%s" -l "%s %s" -X %s\n' "$service" "$1" "$service" "$1" "$hex" | security -i >/dev/null 2>&1
  [ "$(get "$1")" = "$2" ] || die "Keychain did not store $1 correctly"
  echo "saved $1 in $service (${#2} characters)"
}
case $cmd in
  set)
    [ $# -ge 1 ] || usage; name_ok "$1"
    if [ "${2:-}" = --paste ]; then value=$(pbpaste); store "$1" "$value"; printf '' | pbcopy; echo "clipboard cleared"
    else
      { : > /dev/tty; } 2>/dev/null || die "run this yourself in a terminal, not through an agent"
      printf '%s (hidden): ' "$1" > /dev/tty; IFS= read -rs value < /dev/tty; echo > /dev/tty; store "$1" "$value"
    fi ;;
  generate)
    [ $# -eq 1 ] || usage; name_ok "$1"; exists "$1" && die "$1 already exists"
    store "$1" "Aa1-$(openssl rand -base64 24 | tr -d '/+=\n')" ;;
  list) names ;;
  has)
    [ $# -ge 1 ] || usage; missing=0
    for n in "$@"; do name_ok "$n"; exists "$n" || { echo "missing: $n"; missing=1; }; done; exit $missing ;;
  run)
    [ $# -ge 3 ] && [ "$2" = -- ] || usage
    [[ $scope != */prod ]] || person "This command gets PRODUCTION secrets: ${*:3}."
    IFS=, read -ra list <<< "$1"; shift 2
    for n in "${list[@]}"; do
      name_ok "$n"; value=$(get "$n") || die "missing: $n (add it with: secret.sh set $scope $n)"
      export "$n=$value"
    done
    # perl gets names as arguments and values from the environment: arguments are visible in ps
    "$@" 2>&1 | perl -MMIME::Base64 -e '
      $| = 1; my @v;
      for (@ARGV) { my $s = $ENV{$_}; next if length $s < 4;
        (my $u = $s) =~ s/([^A-Za-z0-9_.~-])/sprintf "%%%02X", ord $1/ge; my $b = encode_base64($s, ""); push @v, $s, $u, $b }
      my $re = join "|", map quotemeta, sort { length $b <=> length $a } @v;
      while (<STDIN>) { s/$re/***/g if $re; print }' -- "${list[@]}"
    exit "${PIPESTATUS[0]}" ;;
  dotenv)
    [ $# -ge 2 ] || usage; file=$1; shift
    [[ $scope != */prod ]] || person "This writes PRODUCTION secrets to $file."
    dir=$(cd "$(dirname "$file")" && pwd) || die "no directory for $file"
    git -C "$dir" check-ignore -q "$dir/$(basename "$file")" || die "$file is not ignored by git: add it to .gitignore first"
    out=
    for n in "$@"; do name_ok "$n"; value=$(get "$n") || die "missing: $n"; [[ $value != *\'* ]] || die "$n contains a quote"; out+="$n='$value'"$'\n'; done
    (umask 077; printf '%s' "$out" > "$file") && chmod 600 "$file" && echo "wrote $# value(s) to $file" ;;
  scan)
    [ $# -ge 1 ] || usage; all=0; found=0
    if [ "$1" = --files ]; then all=1; shift; [ $# -eq 1 ] || usage; fi
    repo=$(cd "$1" 2>/dev/null && pwd -P) || die "no such directory: $1"
    range=
    if [ -n "${2:-}" ]; then range="$2..${3:-HEAD}"; git -C "$repo" rev-list "$range" >/dev/null 2>&1 || die "unknown commits: $range"; fi
    files() { if [ $all = 0 ] && git rev-parse --git-dir >/dev/null 2>&1; then git ls-files -co --exclude-standard -z; else find . -name .git -prune -o -type f -print0; fi; }
    for n in $(names); do
      value=$(get "$n") || { echo "cannot read $n: is the Keychain locked?"; found=1; continue; }
      [ ${#value} -ge 6 ] || { echo "not scanned (too short): $n"; continue; }
      # The value reaches every grep through its stdin: a shared pipe would be empty for the second batch of files.
      # shellcheck disable=SC2016
      hits=$(cd "$repo" && files | AAD_V=$value xargs -0 sh -c 'printf "%s\n" "$AAD_V" | grep -lF -f - -- "$@"' sh 2>/dev/null)
      [ -z "$hits" ] || { echo "LEAK $n in: $(printf '%s' "$hits" | tr '\n' ' ')"; found=1; }
      if [ -n "$range" ] && git -C "$repo" log -m -p --no-ext-diff "$range" | grep -qF -f <(printf '%s\n' "$value"); then echo "LEAK $n in commits since $2"; found=1; fi
    done
    [ $found = 0 ] && echo "no stored secrets found"; exit $found ;;
  rm) [ $# -eq 1 ] || usage; name_ok "$1"; person "Delete $1?"; security delete-generic-password -s "$service" -a "$1" >/dev/null 2>&1 && echo "deleted $1" ;;
  *) usage ;;
esac
