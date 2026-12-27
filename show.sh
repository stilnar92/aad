#!/usr/bin/env bash
# Opens the files of a stage on the user's screen, so that they read the documents and not only the chat.
#   show.sh <file>...
# .md: in Herdr the viewer pane beside this terminal (mod doc-viewer), so documents of different projects do not mix. Elsewhere, or if
# that fails, a page in the browser made by pandoc (AAD_MD_APP=<name>: that app instead, or browser; no pandoc: VS Code or
# TextEdit; never the system default, which may be an app that imports the file). .excalidraw: the ExcalidrawZ app (AAD_DRAW_APP=<name> or browser);
# not installed: all of them on one page in the browser. .html, pictures, PDF: the usual app.
# Exit: 0 opened, 1 something was not opened (the paths are printed: give them to the user), 2 usage.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 1 ] || { sed -n '2,8p' "$0"; exit 2; }
bad=0; md=(); draw=(); rest=()
for f in "$@"; do
  [ -f "$f" ] || { echo "NOT OPENED: no such file: $f"; bad=1; continue; }
  f=$(cd "$(dirname "$f")" && pwd)/$(basename "$f")
  case $f in
    *.md) md+=("$f") ;;
    *.excalidraw) draw+=("$f") ;;
    *.html|*.png|*.jpg|*.jpeg|*.gif|*.svg|*.webp|*.pdf) rest+=("$f") ;;
    *) echo "NOT OPENED: unknown type: $f"; bad=1 ;;
  esac
done
run() { # files are the last arguments
  if [ -n "${AAD_SHOW_DRY:-}" ]; then echo "would run: $*"; elif "$@"; then return 0; else echo "NOT OPENED: $*"; bad=1; fi
}
if ! command -v open >/dev/null && [ -z "${AAD_SHOW_DRY:-}" ]; then
  printf 'NOT OPENED: no "open" on this system: %s\n' "$@"; exit 1
fi
page_of() { # <file.md> <out.html>: a page to read; nothing in the document can run there or load from the network
  { cat <<'HTML'
<!DOCTYPE html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src file: data:">
<style>body{font:16px/1.55 system-ui;max-width:1000px;margin:32px auto;padding:0 24px;color:#1e1e1e;background:#fff}table{border-collapse:collapse;margin:16px 0}td,th{border:1px solid #ccc;padding:6px 10px;text-align:left;vertical-align:top}th{background:#f3f3f3}code{background:#f3f3f3;padding:1px 4px;border-radius:3px;overflow-wrap:anywhere}pre{background:#f3f3f3;padding:12px;overflow:auto}.path{color:#666;font-size:13px}@media(prefers-color-scheme:dark){body{background:#1b1b1b;color:#e8e8e8}td,th{border-color:#444}th,code,pre{background:#2a2a2a}a{color:#8ab4f8}}</style>
HTML
    p=$(printf %s "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/"/\&quot;/g')
    printf '<title>%s</title><base href="file://%s/"></head><body><p class="path">%s</p>\n' "$(basename "$p")" "$(dirname "$p" | sed 's/ /%20/g')" "$p"
    pandoc -f gfm+hard_line_breaks -t html --wrap=none "$1" && echo '</body></html>'
  } > "$2"
}
herdr=${HERDR_APP_HOME:-$HOME/.config/herdr-app}/mods/doc-viewer/open.sh; app=
if [ ${#md[@]} -gt 0 ] && [ -z "${AAD_MD_APP:-}" ] && [ -n "${HC_TERMINAL_ID:-}" ] && [ -f "$herdr" ]; then
  if [ -n "${AAD_SHOW_DRY:-}" ]; then echo "would run: $herdr ${md[*]}"; app="Herdr viewer"
  elif why=$(bash "$herdr" "${md[@]}" 2>&1); then app="Herdr viewer"
  else echo "Herdr viewer: $why. Using the browser."; fi
fi
if [ ${#md[@]} -gt 0 ] && [ -z "$app" ]; then
  for a in "${AAD_MD_APP:-}" $(command -v pandoc >/dev/null && echo browser) "Visual Studio Code" "TextEdit"; do
    [ -n "$a" ] || continue
    [ "$a" != browser ] || { app=browser; break; }
    for d in /Applications "$HOME/Applications" /System/Applications; do [ ! -d "$d/$a.app" ] || { app=$a; break 2; }; done
  done
  if [ "$app" = browser ]; then
    box=$(mktemp -d "${TMPDIR:-/tmp}/aad-show.XXXXXX"); n=0
    for f in "${md[@]}"; do
      n=$((n+1)); page=$box/$n-$(basename "$f" .md).html
      if page_of "$f" "$page"; then run open "$page"; else echo "NOT OPENED: $f"; bad=1; fi
    done
  elif [ -n "$app" ]; then run open -a "$app" "${md[@]}"
  else printf 'NOT OPENED: no Markdown app: %s\n' "${md[@]}"; bad=1; fi
fi
if [ ${#draw[@]} -gt 0 ]; then
  draw_app=
  for a in "${AAD_DRAW_APP:-}" "ExcalidrawZ" "Excalidraw"; do
    [ -n "$a" ] || continue
    [ "$a" != browser ] || break
    for d in /Applications "$HOME/Applications"; do [ ! -d "$d/$a.app" ] || { draw_app=$a; break 2; }; done
  done
  if [ -n "$draw_app" ]; then run open -a "$draw_app" "${draw[@]}"; else
  page=$(mktemp -d "${TMPDIR:-/tmp}/aad-show.XXXXXX")/diagrams.html
  if "$here/diagram.sh" view "$page" "${draw[@]}" >/dev/null; then run open "$page"; else printf 'NOT OPENED: %s\n' "${draw[@]}"; bad=1; fi
  fi
fi
[ ${#rest[@]} -eq 0 ] || run open "${rest[@]}"
[ $bad = 0 ] && echo "OK opened $((${#md[@]} + ${#draw[@]} + ${#rest[@]})) file(s)${app:+, Markdown: $app}${draw_app:+, diagrams: $draw_app}"
exit $bad
