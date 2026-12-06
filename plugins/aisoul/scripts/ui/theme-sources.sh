#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2001  # literal backticks in Markdown output; sed is clearer for multi-line prefixes
# Where a Nuxt UI (or plain Tailwind v4) project keeps its design decisions.
# Lists, mechanically, with file:line:
#   1. the stack: @nuxt/ui, tailwindcss, nuxt or vue versions from package.json
#   2. design documents already there (DESIGN.md, token files)
#   3. CSS entry files (@import "tailwindcss" / "@nuxt/ui") and every
#      theme variable they define: @theme tokens and --ui-* overrides, with
#      the selector they sit in (:root, .dark, ...)
#   4. runtime config: ui.colors and component overrides in app.config,
#      the ui block of nuxt.config or the ui() plugin in vite.config
#   5. where the theme is overridden locally: UTheme wrappers and :ui props
# It judges nothing: a value listed here is a candidate until a skill proves
# it governs the product.
#
#   theme-sources.sh [<project dir>]
#
# Exit: 0 when the project uses Nuxt UI or Tailwind, 1 when it uses neither,
#       2 when the directory does not exist.
set -euo pipefail
# shellcheck source=SCRIPTDIR/lib.sh
source "$(dirname "$0")/lib.sh"

dir="${1:-.}"
[ -d "$dir" ] || { echo "ui-theme-sources: no such directory: $dir" >&2; exit 2; }
dir="$(cd "$dir" && pwd)"
files="$(ui_files "$dir")"

pick() { grep -E "$1" <<<"$files" || true; }

ui_ver="$(ui_dep @nuxt/ui "$dir")"
tw_ver="$(ui_dep tailwindcss "$dir")"
nuxt_ver="$(ui_dep nuxt "$dir")"
vue_ver="$(ui_dep vue "$dir")"

echo "# Theme sources: $dir"
echo
echo "## Stack"
echo
echo "- @nuxt/ui: ${ui_ver:-not a dependency}"
echo "- tailwindcss: ${tw_ver:-not a direct dependency}"
[ -n "$nuxt_ver" ] && echo "- nuxt: $nuxt_ver"
[ -z "$nuxt_ver" ] && [ -n "$vue_ver" ] && echo "- vue: $vue_ver (no nuxt: Nuxt UI config lives in vite.config)"

echo
echo "## Design documents"
echo
docs="$(pick '(^|/)DESIGN\.md$|(^|/)[^/]*tokens?[^/]*\.json$|(^|/)docs/[^/]*design[^/]*\.md$')"
if [ -n "$docs" ]; then sed 's/^/- `/; s/$/`/' <<<"$docs"; else echo "- none"; fi

# CSS files that load Tailwind or Nuxt UI, plus any other CSS with @theme or --ui-*.
css_all="$(pick '\.(css|pcss|postcss)$')"
entries=""
themed=""
while IFS= read -r f; do
  [ -n "$f" ] || continue
  if grep -qE '@import[[:space:]]+["'"'"'](tailwindcss|@nuxt/ui)' "$dir/$f"; then
    entries+="$f"$'\n'
  elif grep -qE '@theme|--ui-[a-z]' "$dir/$f"; then
    themed+="$f"$'\n'
  fi
done <<<"$css_all"

echo
echo "## CSS entry files"
echo
if [ -n "$entries" ]; then
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    echo "- \`$f\`"
    grep -nE '@import[[:space:]]+["'"'"'](tailwindcss|@nuxt/ui)|@theme|@source|@plugin|@custom-variant' "$dir/$f" | sed 's/^/  - line /'
  done <<<"$entries"
else
  echo "- none (no @import \"tailwindcss\" or \"@nuxt/ui\")"
fi

# Theme variables with their selector. Braces are counted per line, which is
# enough for hand-written theme CSS; a minified file gives one selector.
vars() {
  awk -v file="$1" '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    {
      line = $0
      if (index(line, "{")) {
        sel = trim(substr(line, 1, index(line, "{") - 1))
        prev = depth ? stack[depth] : "top level"
        stack[++depth] = (sel != "" ? sel : prev)
      }
      if (match(line, /--[a-zA-Z0-9_-]+[[:space:]]*:[^;]*/)) {
        decl = trim(substr(line, RSTART, RLENGTH))
        name = decl; sub(/[[:space:]]*:.*/, "", name)
        if (name ~ /^--(color|font|text|leading|tracking|font-weight|radius|spacing|shadow|inset-shadow|drop-shadow|blur|breakpoint|container|ease|animate|ui)-/ || name == "--spacing" || name == "--ui-radius")
          printf "%s:%d [%s] %s\n", file, NR, (depth ? stack[depth] : "top level"), decl
      }
      n = gsub(/}/, "}", line)
      while (n-- > 0 && depth > 0) delete stack[depth--]
    }
  ' "$2"
}

echo
echo "## Theme variables"
echo
found=0
while IFS= read -r f; do
  [ -n "$f" ] || continue
  out="$(vars "$f" "$dir/$f")"
  [ -n "$out" ] || continue
  found=1
  echo "### \`$f\`"
  echo
  # Palettes: a custom color needs all 11 shades (50..950) to work as a Nuxt UI color.
  palettes="$(grep -oE -- '--color-[a-zA-Z0-9_-]+-(50|[1-9]00|950)[[:space:]]*:' <<<"$out" \
    | sed -E 's/^--color-//; s/-(50|[1-9]00|950)[[:space:]]*:$//' | sort | uniq -c | awk '{ printf "%s (%d of 11 shades)\n", $2, $1 }' || true)"
  if [ -n "$palettes" ]; then
    echo "Palettes:"
    sed 's/^/- /' <<<"$palettes"
    echo
  fi
  echo '```text'
  # Shades of a palette are summarised above; everything else line by line.
  grep -vE -- '--color-[a-zA-Z0-9_-]+-(50|[1-9]00|950)[[:space:]]*:' <<<"$out" || true
  echo '```'
  echo
done <<<"$entries$themed"
[ "$found" = 1 ] || { echo "- none: the defaults of Nuxt UI and Tailwind apply"; echo; }

echo "## Runtime config"
echo

# The lines of a JS/TS object block starting at the first line matching $2,
# up to where indentation returns to that line's level. Shown with numbers.
block() {
  awk -v re="$2" -v max="${3:-60}" '
    function ind(s) { match(s, /^[[:space:]]*/); return RLENGTH }
    !on && $0 ~ re { on = 1; base = ind($0); print NR ": " $0; shown = 1; next }
    on {
      if ($0 ~ /^[[:space:]]*$/) next
      if (ind($0) <= base) { if ($0 ~ /^[[:space:]]*[}\])]/) print NR ": " $0; exit }
      if (shown++ < max) print NR ": " $0; else if (shown == max + 1) print "   ..."
    }
  ' "$1"
}

appcfg="$(pick '(^|/)app\.config\.(ts|js|mjs)$' | grep -vE '(^|/)(test|tests|e2e|playground)/' || true)"
if [ -n "$appcfg" ]; then
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    echo "### \`$f\`"
    echo
    if grep -qE '^[[:space:]]*ui[[:space:]]*:' "$dir/$f"; then
      echo '```text'
      block "$dir/$f" '^[[:space:]]*ui[[:space:]]*:' 80
      echo '```'
    else
      echo "- no ui block"
    fi
    echo
  done <<<"$appcfg"
else
  echo "- no app.config"
  echo
fi

for cfg in $(pick '(^|/)(nuxt|vite)\.config\.(ts|js|mjs|mts)$' | grep -vE '(^|/)(test|tests|e2e|playground)/' || true); do
  if grep -qE '^[[:space:]]*ui[[:space:]]*:|@nuxt/ui' "$dir/$cfg"; then
    echo "### \`$cfg\`"
    echo
    grep -nE "['\"]@nuxt/ui(/vite)?['\"]" "$dir/$cfg" | sed 's/^/- line /' || true
    if grep -qE '^[[:space:]]*ui[[:space:]]*:' "$dir/$cfg"; then
      echo '```text'
      block "$dir/$cfg" '^[[:space:]]*ui[[:space:]]*:' 40
      echo '```'
    fi
    echo
  fi
done

echo "## Local overrides"
echo
vuefiles="$(pick '\.vue$')"
if [ -n "$vuefiles" ]; then
  themes="$(cd "$dir" && tr '\n' '\0' <<<"$vuefiles" | xargs -0 grep -lE '<UTheme([[:space:]>]|$)' 2>/dev/null || true)"
  uiprops="$(cd "$dir" && tr '\n' '\0' <<<"$vuefiles" | xargs -0 grep -HcE ':ui="' 2>/dev/null | awk -F: '$NF > 0 { c = $NF; sub(/:[0-9]+$/, ""); print c " " $0 }' | sort -rn || true)"
  if [ -n "$themes" ]; then echo "UTheme wrappers:"; sed 's/^/- `/; s/$/`/' <<<"$themes"; else echo "- no UTheme wrappers"; fi
  echo
  if [ -n "$uiprops" ]; then
    echo ":ui props, by file (count path):"
    head -n 15 <<<"$uiprops" | sed 's/^/- /'
    total="$(wc -l <<<"$uiprops" | tr -d ' ')"
    [ "$total" -gt 15 ] && echo "- ... $((total - 15)) more files"
  else
    echo "- no :ui props"
  fi
else
  echo "- no .vue files"
fi

[ -n "$ui_ver$tw_ver$entries" ] || exit 1
