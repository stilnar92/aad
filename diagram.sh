#!/usr/bin/env bash
# Excalidraw diagrams for /aad. The .excalidraw file is the source; the user may edit it, so read it before changing it.
#   diagram.sh new   <description.json> <out.excalidraw>   build a diagram (refuses to overwrite; --force to replace)
#   diagram.sh text  <file.excalidraw>...                  what the picture says, as text: for agents and reviewers
#   diagram.sh check <file.excalidraw>...                  a valid file with shapes and connected arrows
#   diagram.sh view  <out.html> <file.excalidraw>...       one page with all pictures for the user (loads Excalidraw from esm.sh; the diagrams stay here)
# Description: references/diagrams.md
set -u
here=$(cd "$(dirname "$0")" && pwd)
usage() { sed -n '2,7p' "$0"; exit 2; }
[ $# -ge 2 ] || usage
cmd=$1; shift
read_file='[.elements[] | select(.isDeleted != true)] as $all | ($all | INDEX(.id)) as $by
  | def said: . as $e | ([$all[] | select(.type == "text" and .containerId == $e.id) | .text] | join(" ") | gsub("\\s+"; " "));
    def name: if . == null then "?" else (said | if . == "" then "(no text)" else . end) end;
    [$all[] | select(.type == "rectangle" or .type == "ellipse" or .type == "diamond")] as $shapes
  | [$all[] | select(.customData.lifeline)] as $life
  | def near($x): $life | min_by(.x - $x | if . < 0 then -. else . end) | $by[.customData.lifeline];
    [$all[] | select(.type == "arrow")] as $arrows
  | [$arrows[] | . as $a | (.points[-1]) as $p | {y: .y, text: said,
      from: (if .startBinding then $by[.startBinding.elementId] elif $life != [] then near(.x) else null end),
      to: (if .endBinding then $by[.endBinding.elementId] elif $life != [] then near(.x + $p[0]) else null end)}
      | if $life != [] then . else del(.y) end] as $links
  | (if $life != [] then $links | sort_by(.y) else $links end) as $links'
case $cmd in
  new)
    [ $# -ge 2 ] || usage
    [ ! -e "$2" ] || [ "${3:-}" = --force ] || { echo "exists: $2 (the user may have edited it; read it with: diagram.sh text; then --force)"; exit 1; }
    mkdir -p "$(dirname "$2")"; t=$(mktemp) || exit 1
    jq -f "$here/diagram.jq" "$1" > "$t" || { rm -f "$t"; exit 1; }
    cat "$t" > "$2"; rm -f "$t"; echo "OK $2" ;;
  text)
    for f in "$@"; do
      echo "# $(basename "$f")"
      jq -r "$read_file"' | ($shapes[] | "- [\(.type)] \(name)"), ($links[] | "\(.from | name) -> \(.to | name)" + (if .text == "" then "" else ": \(.text)" end)),
        ($all[] | select(.type == "text" and .containerId == null) | "text: \(.text | gsub("\\s+"; " "))")' "$f" || exit 1
    done ;;
  check)
    bad=0
    for f in "$@"; do
      out=$(jq -r "$read_file"' | if .type != "excalidraw" then "not an Excalidraw file" elif ($shapes | length) < 2 then "fewer than 2 shapes" elif $arrows == [] then "no arrows"
        elif any($links[]; .from == null or .to == null) then "an arrow is not attached at both ends: " + ([$links[] | select(.from == null or .to == null) | "\(.from | name) -> \(.to | name)"] | join("; ")) else empty end' "$f" 2>/dev/null) || out="not readable"
      [ -z "$out" ] || { echo "$f: $out"; bad=1; }
    done
    exit $bad ;;
  view)
    [ $# -ge 2 ] || usage
    out=$1; shift
    for f in "$@"; do jq -e ".type == \"excalidraw\"" "$f" >/dev/null || { echo "not an Excalidraw file: $f"; exit 1; }; done
    { cat <<'HTML'
<!DOCTYPE html><html><head><meta charset="utf-8"><title>Diagrams</title><style>body{font:16px system-ui;margin:24px;background:#fff;color:#1e1e1e}section{margin-bottom:48px}svg{max-width:100%;height:auto}</style></head><body><p id="state">Loading Excalidraw...</p>
HTML
      for f in "$@"; do
        printf '<script type="application/json" data-name="%s">' "$(basename "$f" | sed 's/[&<>"]/_/g')"; jq -c . "$f" | sed 's/</\\u003c/g'; echo '</script>'
      done
      cat <<'HTML'
<script type="module">
const state = document.getElementById("state");
try {
  const { exportToSvg, restore } = await import("https://esm.sh/@excalidraw/excalidraw@0.18.1");
  for (const s of document.querySelectorAll("script[data-name]")) {
    const d = restore(JSON.parse(s.textContent), null, null), box = document.createElement("section"), h = document.createElement("h2");
    h.textContent = s.dataset.name; box.append(h, await exportToSvg({ elements: d.elements, appState: { ...d.appState, exportBackground: true }, files: d.files, exportPadding: 20 }));
    document.body.append(box);
  }
  state.remove(); document.body.dataset.ready = "yes";
} catch (e) { state.textContent = "Could not draw (" + e.message + "). Open the .excalidraw files at excalidraw.com instead."; }
</script></body></html>
HTML
    } > "$out" && echo "OK $out" ;;
  *) usage ;;
esac
