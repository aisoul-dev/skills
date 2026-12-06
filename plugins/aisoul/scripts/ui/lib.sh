#!/usr/bin/env bash
# Shared helpers for the ui scripts.

# Paths the ui scripts never read: dependencies, build output, caches.
UI_PRUNE_RE='(^|/)(node_modules|\.nuxt|\.output|\.data|dist|build|coverage|\.git|\.cache|\.vercel|\.netlify)(/|$)'

# Files under a directory, one per line, relative to it, pruned and sorted.
# Uses git when the directory is in a work tree, so ignored files stay out.
ui_files() {
  local dir="$1"
  if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$dir" -c core.quotePath=false ls-files --cached --others --exclude-standard . 2>/dev/null
  else
    (cd "$dir" && find . -type f | sed 's|^\./||')
  fi | grep -vE "$UI_PRUNE_RE" | LC_ALL=C sort
}

# A dependency's version range from package.json, or empty.
ui_dep() {
  local pkg="$1" json="$2/package.json"
  [ -f "$json" ] || return 0
  node -e '
    const p = require(process.argv[1]); const n = process.argv[2];
    for (const k of ["dependencies", "devDependencies", "peerDependencies"]) {
      if (p[k] && p[k][n]) { console.log(p[k][n]); break }
    }' "$json" "$pkg" 2>/dev/null || true
}
