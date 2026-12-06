#!/usr/bin/env bash
# shellcheck disable=SC2016  # the node program is single-quoted on purpose
# Validates a DESIGN.md with Google's design.md CLI, stricter than the CLI.
# `design.md lint` exits 0 on schema warnings, and `export` silently drops a
# category it cannot read (a typography scale written as a scalar, for one),
# so neither exit code proves the file is usable. This script fails when:
#   - lint reports an error;
#   - lint reports a schema warning: one without a rule, or the rules
#     unknown-key, broken-ref, token-like-ignored, section-order;
#   - a populated frontmatter category is missing from the export
#     (css-tailwind: colors -> --color-*, typography -> --font-* or --text-*,
#     rounded -> --radius-*, spacing -> --spacing-*).
# Other findings (orphaned tokens, contrast, missing sections) are printed
# and do not fail. Nothing is written next to DESIGN.md.
#
#   design-md-check.sh [<path to DESIGN.md>] [<export format>]
#
# Env: DESIGN_MD_VERSION  design.md CLI version for npx (default 0.4.0, the
#      version these rules were checked against).
# Exit: 0 valid, 1 invalid, 2 when the file or the CLI is not available
#       (then the document is UNVERIFIED, not valid).
set -euo pipefail

doc="${1:-DESIGN.md}"
format="${2:-css-tailwind}"
ver="${DESIGN_MD_VERSION:-0.4.0}"
[ -f "$doc" ] || { echo "ui-design-md-check: no such file: $doc" >&2; exit 2; }
if ! command -v npx >/dev/null || ! command -v node >/dev/null; then
  echo "ui-design-md-check: needs node and npx; DESIGN.md is UNVERIFIED" >&2; exit 2
fi

cli() { npx -y "@google/design.md@$ver" "$@"; }

lint="$(cli lint --format json "$doc" 2>/dev/null)" \
  || { echo "ui-design-md-check: design.md $ver did not run (network or registry?); DESIGN.md is UNVERIFIED" >&2; exit 2; }
exported="$(cli export --format "$format" "$doc" 2>/dev/null)" \
  || { echo "ui-design-md-check: export --format $format failed" >&2; exit 1; }

status=0
echo "# DESIGN.md check: $doc (design.md $ver, $format)"
echo
echo "## Lint"
echo
summary="$(node -e '
  const r = JSON.parse(process.argv[1]);
  const hard = new Set(["unknown-key", "broken-ref", "token-like-ignored", "section-order"]);
  let bad = 0;
  for (const f of r.findings || []) {
    const fatal = f.severity === "error" || (f.severity === "warning" && (!f.rule || hard.has(f.rule)));
    if (fatal) bad++;
    console.log(`- ${fatal ? "FAIL" : f.severity}${f.rule ? " " + f.rule : ""}${f.path ? " at " + f.path : ""}: ${f.message}`);
  }
  console.log(`BAD=${bad}`);
' "$lint")"
grep -v '^BAD=' <<<"$summary" || echo "- no findings"
bad="$(grep '^BAD=' <<<"$summary" | cut -d= -f2)"
[ "$bad" = 0 ] || status=1

# Top-level frontmatter categories that have at least one child line.
cats="$(awk '
  NR == 1 && $0 != "---" { exit }
  NR > 1 && $0 == "---" { exit }
  /^[a-z]+:[[:space:]]*$/ { cur = $1; sub(/:$/, "", cur); next }
  /^[a-z]/ { cur = "" }
  /^[[:space:]]+[^[:space:]#]/ && cur != "" { seen[cur] = 1 }
  END { for (c in seen) print c }
' "$doc" | sort)"

echo
echo "## Export ($format)"
echo
if [ "$format" = css-tailwind ]; then
  for c in colors typography rounded spacing; do
    grep -qx "$c" <<<"$cats" || continue
    case "$c" in
      colors) re='--color-' ;;
      typography) re='--(font|text)-' ;;
      rounded) re='--radius-' ;;
      spacing) re='--spacing-' ;;
    esac
    if grep -qE -- "$re" <<<"$exported"; then
      echo "- $c: exported ($(grep -cE -- "$re" <<<"$exported") variables)"
    else
      echo "- FAIL $c: populated in the frontmatter, missing from the export"
      status=1
    fi
  done
else
  echo "- category check runs for css-tailwind only; $format exported $(wc -l <<<"$exported" | tr -d ' ') lines"
fi

echo
if [ "$status" = 0 ]; then echo "Result: valid"; else echo "Result: invalid"; fi
exit "$status"
