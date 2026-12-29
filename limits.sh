#!/usr/bin/env bash
# Who still has quota. Asks each provider without sending a prompt, so it costs nothing.
#   limits.sh [--leader <cli>]     table, the most free agent first, the leader last
#   limits.sh <cli>                one line; exit 0 may be used, 3 out of limit or not installed
#   limits.sh note <cli> <start-file> <error-file>   after a failed call: remember a quota or location error.
#                                  start-file was made just before the call, to find the new logs of agy
# Status: ok; low (80% used: expensive stages only); out (95%, or the provider says so); unknown (may be tried); missing.
# Answers are kept 5 minutes in ~/.cache/aad (AAD_CACHE). Remembered errors: <cli>.block there, delete it to try again early.
set -u
all="claude codex opencode agy"
cache=${AAD_CACHE:-$HOME/.cache/aad}; mkdir -p "$cache" || exit 2
tab=$'\t'; now=$(date +%s); tmp=$(mktemp -d) || exit 2; trap 'rm -rf "$tmp"' EXIT
usage() { sed -n '2,8p' "$0"; exit 2; }
known() { case " $all " in *" $1 "*) ;; *) echo "unknown agent: $1"; exit 2 ;; esac; }
when() { date -r "$1" '+%Y-%m-%d %H:%M' 2>/dev/null || date -d "@$1" '+%Y-%m-%d %H:%M'; }
# macOS has no timeout(1): own process group, killed on alarm.
limited() { perl -e '
  my $s = shift; my $p = fork; die unless defined $p;
  if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
  $SIG{ALRM} = sub { kill "TERM", -$p; sleep 1; kill "KILL", -$p; waitpid $p, 0; exit 124 };
  alarm $s; waitpid $p, 0; exit($? & 127 ? 1 : $? >> 8)' "${AAD_LIMITS_TIMEOUT:-20}" "$@"; }

# Each source prints its windows, the shortest first: name, percent used, reached (true/false), reset (epoch or text).
ask_codex() {
  # The server stops when stdin closes, so stdin stays open until the answer is there.
  limited bash -c '
    { printf "%s\n" "{\"id\":1,\"method\":\"initialize\",\"params\":{\"clientInfo\":{\"name\":\"aad\",\"version\":\"1\"}}}" \
        "{\"method\":\"initialized\"}" "{\"id\":2,\"method\":\"account/rateLimits/read\"}"
      while [ ! -e "$1/done" ]; do sleep 0.2; done; } |
    codex app-server 2>/dev/null | { while IFS= read -r l; do
      if [ "$(jq -r ".id // empty" <<< "$l" 2>/dev/null)" = 2 ]; then printf "%s\n" "$l"; break; fi; done; : > "$1/done"; }' _ "$tmp" |
  jq -r '.result | (.ordinaryUsageAllowed == false) as $no | .rateLimits | (.primary, .secondary) | select(. != null)
    | [(if .windowDurationMins == 300 then "5h" elif .windowDurationMins == 10080 then "week" else "\(.windowDurationMins)min" end),
       .usedPercent, $no, .resetsAt] | @tsv' 2>/dev/null
}
ask_claude() {
  (cd "$tmp" && limited claude -p "/usage" --no-session-persistence --strict-mcp-config </dev/null 2>/dev/null) |
  perl -ne 'print(($1 eq "session" ? "5h" : "week"), "\t$2\tfalse\t", (/resets (.+?)\s*(?:\(|$)/ ? $1 : "-"), "\n")
    if /^Current (session|week \(all models\)): (\d+(?:\.\d+)?)% used/'
}
ask_opencode() {
  limited opencode api get /api/experimental/usage/limits </dev/null 2>/dev/null |
  jq -r '.data.go // empty | ["5h", .rolling], ["week", .weekly], ["month", .monthly] | select(.[1] != null)
    | [.[0], .[1].percent, .[1].limited, (.[1].resetsAt / 1000 | floor)] | @tsv' 2>/dev/null
}
ask_agy() { :; }   # "agy usage" stops on the location check; only errors of real calls are known

read_one() { # prints: status, highest percent, windows, reset or reason
  local who=$1 f=$cache/$1 until why line
  command -v "$who" >/dev/null || { printf 'missing\t100\t-\tCLI is not installed\n'; return; }
  if [ -s "$f.block" ]; then
    IFS=$tab read -r until why < "$f.block"
    if [ "$until" -gt "$now" ] 2>/dev/null; then printf 'out\t100\t-\t%s, try after %s\n' "$why" "$(when "$until")"; return; fi
    rm -f "$f.block"
  fi
  if [ -s "$f" ] && [ -n "$(find "$f" -mmin -5 2>/dev/null)" ]; then cat "$f"; return; fi
  # Subscription logins only, as in review.sh.
  unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN OPENAI_API_KEY CODEX_API_KEY GEMINI_API_KEY GOOGLE_API_KEY
  "ask_$who" | while IFS=$tab read -r name pct hit reset; do
    case $reset in ''|*[!0-9]*) ;; *) reset=$(when "$reset") ;; esac
    printf '%s\t%s\t%s\t%s\n' "$name" "$pct" "$hit" "$reset"
  done > "$tmp/$who"
  line=$(awk -F"$tab" '
    $2 !~ /^[0-9]+(\.[0-9]+)?$/ { next }
    { n++; w = w (w ? ", " : "") $1 " " $2 "%"; if ($2 + 0 >= max) { max = $2 + 0; top = $4 }
      if ($2 + 0 >= 95) { out = 1; last = $4 } else if ($3 == "true") { out = 1; other = $4 } }   # the longest exhausted window decides the date; Codex refuses for all windows at once
    END { if (n) printf "%s\t%s\t%s\tresets %s\n", (out ? "out" : max >= 80 ? "low" : "ok"), max, w, (!out ? top : last ? last : other) }' "$tmp/$who")
  if [ -n "$line" ]; then printf '%s\n' "$line" > "$f.$$" && mv "$f.$$" "$f"; printf '%s\n' "$line"
  else printf 'unknown\t79\t-\tthe provider did not tell; a failed call will be remembered\n'; fi
}

case ${1:-} in
  note)
    [ $# -eq 4 ] || usage; who=$2; known "$who"
    tail -c 3000 "$4" > "$tmp/why" 2>/dev/null   # agy writes the reason only to its own log
    [ "$who" != agy ] || find "${AAD_AGY_LOGS:-$HOME/.gemini/antigravity-cli/log}" -name "acp-server-*" -newer "$3" -exec grep -hE "RESOURCE_EXHAUSTED|not eligible" {} + 2>/dev/null | tail -2 >> "$tmp/why"
    # The last error counts. Read only error output here: an answer may talk about limits in somebody's code.
    perl -e '
      my ($now, $why, $sec) = (shift);
      while (<>) {
        if (/not eligible|not (?:currently )?available in your location|location is not supported/i) { ($why, $sec) = ("location check", 3600) }
        elsif (/RESOURCE_EXHAUSTED|QuotaExceeded|quota reached|usage limit reached|hit your [\w -]*limit/i) {
          ($why, $sec) = ("limit reached", 3600);
          if (/resets in ((?:\d+\s*[dhms]\s*)+)/i) { my $t = $1; my %u = (d => 86400, h => 3600, m => 60, s => 1); $sec = 0; $sec += $1 * $u{lc $2} while $t =~ /(\d+)\s*([dhms])/gi }
        } }
      print $now + $sec, "\t$why\n" if $why' "$now" "$tmp/why" > "$tmp/block"
    [ ! -s "$tmp/block" ] || { mv "$tmp/block" "$cache/$who.block"; rm -f "$cache/$who"; } ;;
  ''|--leader)
    lead=${2:-}; [ -z "$lead" ] || known "$lead"; [ "${1:-}" != --leader ] || [ -n "$lead" ] || usage
    for who in $all; do (tmp=$tmp/$who.d; mkdir "$tmp"; trap - EXIT; read_one "$who" > "$tmp.row") & done; wait
    { echo "agent${tab}status${tab}used${tab}details"
      for who in $all; do
        IFS=$tab read -r st max win why < "$tmp/$who.d.row"
        r=0; [ "$who" != "$lead" ] || r=1
        case $st in ok|unknown) s=0 ;; low) s=1 ;; *) s=2 ;; esac
        printf '%s\t%s\t%s\t%s%s\t%s\t%s\t%s\n' "$r" "$s" "$max" "$who" "$([ $r = 0 ] || echo ' (leader)')" "$st" "$win" "$why"
      done | sort -t"$tab" -k1,1n -k2,2n -k3,3n | cut -f4-; } | awk -F"$tab" '{ printf "%-18s %-8s %-30s %s\n", $1, $2, $3, $4 }' ;;
  -*) usage ;;
  *) [ $# -eq 1 ] || usage; known "$1"
     IFS=$tab read -r st _ win why <<< "$(read_one "$1")"
     echo "$1: $st, $win, $why"
     case $st in out|missing) exit 3 ;; esac ;;
esac
