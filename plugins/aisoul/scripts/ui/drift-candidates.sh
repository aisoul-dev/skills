#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal backticks in Markdown output
# Places in the given files where styling bypasses the theme. Candidates
# only: each one needs a design contract, a runtime path and one correction
# before it is a finding (see /aisoul:ui-audit). Pass the files of the
# surface you traced, not the whole repository.
#
#   drift-candidates.sh <file or dir>...
#
# Groups, each capped at UI_DRIFT_MAX lines (default 25):
#   raw colors        hex, rgb(), hsl(), oklch() literals in templates,
#                     scripts and component CSS
#   arbitrary values  Tailwind [..] values for color, size, space, radius
#   raw palette       palette shades (text-gray-500, bg-blue-600) where
#                     Nuxt UI has semantic utilities (text-muted, bg-primary)
#   dark variants     dark: classes; Nuxt UI's semantic utilities switch
#                     with the color mode on their own
#   inline styles     style="..." and :style bindings
#   overrides         :ui props and important (!) utilities
# Theme files (CSS with @theme or --ui-* declarations, app.config) are
# skipped: values there define the theme rather than bypass it.
# Exit: 0 (also with no candidates), 2 when an argument does not exist.
set -euo pipefail
# shellcheck source=SCRIPTDIR/lib.sh
source "$(dirname "$0")/lib.sh"

[ $# -gt 0 ] || { echo "usage: drift-candidates.sh <file or dir>..." >&2; exit 2; }
max="${UI_DRIFT_MAX:-25}"

list=""
for arg in "$@"; do
  if [ -d "$arg" ]; then
    while IFS= read -r f; do [ -n "$f" ] && list+="${arg%/}/$f"$'\n'; done < <(ui_files "$arg")
  elif [ -f "$arg" ]; then
    list+="$arg"$'\n'
  else
    echo "ui-drift-candidates: no such file or directory: $arg" >&2; exit 2
  fi
done

files=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  case "$f" in *.vue|*.ts|*.tsx|*.js|*.jsx|*.css|*.scss|*.pcss) ;; *) continue ;; esac
  case "$f" in */app.config.*|app.config.*) continue ;; esac
  if [[ "$f" == *.css || "$f" == *.scss || "$f" == *.pcss ]] && grep -qE '@theme|^[[:space:]]*--ui-[a-z-]+[[:space:]]*:' "$f"; then continue; fi
  files+="$f"$'\n'
done <<<"$(sort -u <<<"$list")"

echo "# Drift candidates"
echo
n="$(grep -c . <<<"$files" || true)"
echo "$n files scanned. Every line is a candidate, not a finding."

section() {
  local title="$1" re="$2" hits
  hits="$(tr '\n' '\0' <<<"$files" | xargs -0 grep -nHE -- "$re" 2>/dev/null || true)"
  echo
  echo "## $title"
  echo
  if [ -z "$hits" ]; then echo "- none"; return; fi
  local count; count="$(wc -l <<<"$hits" | tr -d ' ')"
  echo '```text'
  head -n "$max" <<<"$hits" | cut -c1-220
  echo '```'
  [ "$count" -gt "$max" ] && echo "- ... $((count - max)) more (set UI_DRIFT_MAX to see them)"
  true
}

[ -n "$files" ] || exit 0

section "Raw colors" '#[0-9a-fA-F]{3}([0-9a-fA-F]{3}([0-9a-fA-F]{2})?)?\b|\b(rgba?|hsla?|oklch|oklab)\('
section "Arbitrary values" '\b(bg|text|border|ring|outline|fill|stroke|from|via|to|shadow|decoration|divide|accent|caret|p|px|py|pt|pr|pb|pl|m|mx|my|mt|mr|mb|ml|gap|gap-x|gap-y|space-x|space-y|w|h|min-w|min-h|max-w|max-h|size|rounded|rounded-[trbl]{1,2}|leading|tracking|top|right|bottom|left|inset|z)-\[[^]]+\]'
section "Raw palette shades" '\b(bg|text|border|ring|outline|fill|stroke|divide|decoration|from|via|to)-(slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose)-(50|[1-9]00|950)\b'
section "Dark variants" '\bdark:[a-z]'
section "Inline styles" '(^|[[:space:]])(:style|v-bind:style|style)="'
section "Overrides" ':ui="|[[:space:]"'"'"'`]![a-z]+-[a-z0-9-]+|[a-z]+-[a-z0-9-]+![[:space:]"'"'"'`]'
