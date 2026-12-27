#!/bin/zsh
# One prompt to agy over ACP (agy -p stops on the location check). Usage: agy-acp.sh PROJECT_DIR PROMPT [MODE] [TIMEOUT_SECONDS]
# Default mode is plan. Every permission request is refused in every mode, so agy never runs commands that need one.
W=${1:?project dir}; TEXT=${2:?prompt}; MODE=${3:-plan}; LIMIT=${4:-600}
W=${W:A}; cd "$W" || exit 1
coproc agy acp 2>/dev/null
APID=$!
trap 'kill $APID 2>/dev/null' EXIT
send() { print -r -p -- "$1"; }
wait_id() {
  local want=$1 line id method end=$((SECONDS+LIMIT))
  while (( SECONDS < end )); do
    IFS= read -r -t 5 -p line || { kill -0 $APID 2>/dev/null || { echo "agy exited" >&2; return 1; }; continue; }
    method=$(jq -r '.method // empty' <<<"$line" 2>/dev/null)
    id=$(jq -c '.id // empty' <<<"$line" 2>/dev/null)
    if [[ $method == session/request_permission ]]; then
      # Pick the "reject" option so the turn continues; "cancelled" would end it.
      echo "[refused] $(jq -r ".params.toolCall.title // \"request\"" <<<"$line" | head -c 200)" >&2
      send "$(jq -c "([.params.options[]? | select(.kind == \"reject_once\")][0].optionId) as \$o | {jsonrpc:\"2.0\", id:.id, result:{outcome:(if \$o then {outcome:\"selected\", optionId:\$o} else {outcome:\"cancelled\"} end)}}" <<<"$line")"
    elif [[ -n $method && -n $id ]]; then
      echo "[refused client request: $method]" >&2
      send "{\"jsonrpc\":\"2.0\",\"id\":$id,\"error\":{\"code\":-32601,\"message\":\"Not supported\"}}"
    elif [[ -n $method ]]; then
      jq -j 'select(.params.update.sessionUpdate=="agent_message_chunk") | .params.update.content.text // ""' <<<"$line"
    elif [[ $id == $want ]]; then
      RESP=$line
      jq -e '.error == null' <<<"$line" >/dev/null || { jq -c '.error' <<<"$line" >&2; return 1; }
      return 0
    fi
  done
  echo "timed out waiting for response $want" >&2; return 1
}
send '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1,"clientCapabilities":{"fs":{"readTextFile":false,"writeTextFile":false},"terminal":false}}}'
wait_id 1 || exit 1
send "$(jq -nc --arg c "$W" '{jsonrpc:"2.0",id:2,method:"session/new",params:{cwd:$c,mcpServers:[]}}')"
wait_id 2 || exit 1
SID=$(jq -r '.result.sessionId // empty' <<<"$RESP"); [[ -n $SID ]] || exit 1
send "$(jq -nc --arg s "$SID" --arg m "$MODE" '{jsonrpc:"2.0",id:3,method:"session/set_mode",params:{sessionId:$s,modeId:$m}}')"
wait_id 3 || exit 1
send "$(jq -nc --arg s "$SID" --arg t "$TEXT" '{jsonrpc:"2.0",id:4,method:"session/prompt",params:{sessionId:$s,prompt:[{type:"text",text:$t}]}}')"
wait_id 4 || exit 1
echo; jq -c '{stopReason:.result.stopReason, totalTokens:.result.usage.totalTokens}' <<<"$RESP" >&2
