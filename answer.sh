#!/usr/bin/env bash
# For review.sh and delegate.sh: takes the answer out of the JSON of a CLI, and puts its errors where limits.sh note looks.
#   answer.sh <cli> <raw-output> <answer-file> <error-file>
# Claude: the answer is in the JSON; output that is not JSON is kept as it is. Codex writes the answer itself (-o).
set -u
case $1 in
  claude)
    if jq -es 'last | type == "object" and has("result")' "$2" >/dev/null 2>&1; then
      jq -rs 'last | .result // ""' "$2" > "$3"
      jq -rs 'last | select(.is_error == true) | .result // .subtype // "error"' "$2" >> "$4"
    else cat "$2" > "$3" 2>/dev/null; fi ;;
  codex) jq -Rrs 'split("\n")[] | fromjson? | select(.type == "error" or .type == "turn.failed") | .message // .error.message // empty' "$2" >> "$4" 2>/dev/null ;;
esac
exit 0
