#!/usr/bin/env bash
# Tokens per launch, in <task-dir>/usage.tsv. review.sh and delegate.sh write it themselves.
#   usage.sh note <task-dir> <step> <role> <agent> <model> <total-tokens|unknown> <result>   an agent started inside your own client
#   usage.sh sum  <task-dir>                                              per role and model, for "Расход" in run.md
#   usage.sh add  <task-dir|-> <step> <role> <cli> <model> <effort> <seconds> <result> <raw-output>   for the scripts
# Columns: time, step, role, agent, model, effort, total, cached (part of total), output (part of total), seconds, result.
# total counts input with cache and output. Cached tokens are much cheaper, so compare totals only within one agent.
set -u
row() { # dir, then the columns after the time
  local d=$1 IFS=$'\t'; shift
  printf '%s\n' "$(date '+%Y-%m-%d %H:%M')"$'\t'"$*" >> "$d/usage.tsv"
}
case ${1:-} in
  note) [ $# -eq 8 ] && [ -d "$2" ] || { sed -n '2,8p' "$0"; exit 2; }
    case $7 in unknown) ;; ''|*[!0-9]*) echo "tokens must be a number or unknown: $7"; exit 2 ;; esac
    row "$2" "$3" "$4" "$5" "$6" - "$7" unknown unknown unknown "$8" ;;
  add) [ $# -eq 10 ] || { sed -n '2,8p' "$0"; exit 2; }
    dir=$2 cli=$5 model=$6 raw=${10} got=
    case $cli in
      claude) got=$(jq -rs 'last | select(.usage != null) | .usage as $u
          | (($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0)) as $in
          | [$in + ($u.output_tokens // 0), ($u.cache_read_input_tokens // 0), ($u.output_tokens // 0), ((.modelUsage // {}) | keys | join("+"))] | @tsv' "$raw" 2>/dev/null) ;;
      codex) got=$(jq -Rrs 'split("\n") | map(fromjson? | select(.type == "turn.completed") | .usage) | last | select(. != null)
          | [(.input_tokens // 0) + (.output_tokens // 0), (.cached_input_tokens // 0), (.output_tokens // 0), ""] | @tsv' "$raw" 2>/dev/null) ;;
      agy) got=$(jq -Rrs 'split("\n") | map(fromjson? | objects | .totalTokens | numbers) | last | select(. != null) | [., "unknown", "unknown", ""] | @tsv' "$raw" 2>/dev/null) ;;
    esac
    IFS=$'\t' read -r total cached output real <<< "${got:-unknown$'\t'unknown$'\t'unknown$'\t'}"
    model=${real:-$model}
    [ "$dir" = - ] || row "$dir" "$3" "$4" "$cli" "$model" "$7" "$total" "$cached" "$output" "$8" "$9"
    echo "usage: $4, $model, effort $7, $total tokens (cached $cached), $8 s$([ "$dir" != - ] || echo ', not recorded: no task directory')" ;;
  sum) [ $# -eq 2 ] || { sed -n '2,8p' "$0"; exit 2; }
    [ -s "$2/usage.tsv" ] || { echo "no launches recorded"; exit 0; }
    awk -F'\t' '{ k = $3 "\t" $4 "\t" $5; n[k]++; if ($7 ~ /^[0-9]+$/) { t[k] += $7; c[k] += $8 } else u[k]++; if ($11 != "ok") f[k]++ }
      END { for (k in n) printf "%s\t%d\t%.0f\t%.0f\t%d\t%d\n", k, n[k], t[k], c[k], u[k], f[k] }' "$2/usage.tsv" | sort |
    awk -F'\t' 'BEGIN { print "| Роль | Агент | Модель | Запусков | Токенов | из них кэш | без данных | неудачных |\n|---|---|---|---|---|---|---|---|" }
      { printf "| %s | %s | %s | %s | %s | %s | %s | %s |\n", $1, $2, $3, $4, $5, $6, $7, $8 }' ;;
  *) sed -n '2,8p' "$0"; exit 2 ;;
esac
