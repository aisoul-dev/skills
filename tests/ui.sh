#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks in expected output are literal
# Tests for the ui scripts: theme-sources.sh, drift-candidates.sh,
# design-md-check.sh, on a small Nuxt UI project.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
S="$ROOT/plugins/aisoul/scripts/ui"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
has() { grep -qF -- "$2" <<<"$1" || fail "expected: $2"$'\n'"in: $1"; }
hasnt() { grep -qF -- "$2" <<<"$1" && fail "unexpected: $2"; true; }

P="$WORK/app"
mkdir -p "$P/app/assets/css" "$P/app/pages" "$P/app/components/settings" "$P/node_modules/pkg" "$P/.nuxt"
cd "$P"
git init -q
cat > package.json <<'EOF'
{ "dependencies": { "@nuxt/ui": "^4.2.0", "nuxt": "^4.1.0" }, "devDependencies": { "tailwindcss": "^4.1.0" } }
EOF
cat > app/assets/css/main.css <<'EOF'
@import "tailwindcss";
@import "@nuxt/ui";

@theme static {
  --font-sans: 'Public Sans', system-ui, sans-serif;
  --color-brand-50: #fef2f2;
  --color-brand-100: #fee2e2;
  --color-brand-500: #ef4444;
}

:root {
  --ui-radius: 0.375rem;
  --ui-primary: var(--ui-color-primary-700);
}

.dark {
  --ui-primary: var(--ui-color-primary-200);
}
EOF
cat > app/app.config.ts <<'EOF'
export default defineAppConfig({
  ui: {
    colors: {
      primary: 'brand',
      neutral: 'zinc'
    },
    button: {
      defaultVariants: {
        variant: 'outline'
      }
    }
  }
})
EOF
cat > nuxt.config.ts <<'EOF'
export default defineNuxtConfig({
  modules: ['@nuxt/ui'],
  ui: {
    theme: {
      colors: ['primary', 'secondary', 'tertiary', 'info', 'success', 'warning', 'error']
    }
  }
})
EOF
cat > app/pages/settings.vue <<'EOF'
<template>
  <UTheme :ui="{ button: { base: 'rounded-full' } }">
    <SettingsProfileCard />
    <UButton :ui="{ base: 'px-6' }" class="bg-[#ff0000] text-gray-500">Save</UButton>
  </UTheme>
</template>
EOF
cat > app/components/settings/ProfileCard.vue <<'EOF'
<template>
  <div v-if="!isOpen" class="p-[13px] dark:bg-zinc-900 !text-red-500 bg-primary/10" :style="{ color: 'rgb(1,2,3)' }">
    <a href="#feed">feed</a> <span class="text-muted">ok</span> <span class="px-4! rounded-md">x</span>
  </div>
</template>
<style scoped>
.x { color: #123abc; }
</style>
EOF
printf '# not ours\n' > node_modules/pkg/DESIGN.md
printf '@import "tailwindcss";\n@theme { --color-x-500: #000; }\n' > .nuxt/generated.css
git add -A

# --- theme-sources.sh ----------------------------------------------------------
out="$(bash "$S/theme-sources.sh" "$P")"
has "$out" '- @nuxt/ui: ^4.2.0'
has "$out" '- tailwindcss: ^4.1.0'
has "$out" '- nuxt: ^4.1.0'
has "$out" '- `app/assets/css/main.css`'
has "$out" '- brand (3 of 11 shades)'
has "$out" "app/assets/css/main.css:5 [@theme static] --font-sans: 'Public Sans', system-ui, sans-serif"
has "$out" 'app/assets/css/main.css:12 [:root] --ui-radius: 0.375rem'
has "$out" 'app/assets/css/main.css:17 [.dark] --ui-primary: var(--ui-color-primary-200)'
has "$out" "4:       primary: 'brand',"
has "$out" "9:         variant: 'outline'"
has "$out" "5:       colors: ['primary', 'secondary', 'tertiary', 'info', 'success', 'warning', 'error']"
has "$out" '- `app/pages/settings.vue`'
has "$out" '- 2 app/pages/settings.vue'
hasnt "$out" 'node_modules'
hasnt "$out" '.nuxt/generated.css'
hasnt "$out" 'brand-500'                  # shades are summarised, not listed

# A project with neither Nuxt UI nor Tailwind: exit 1. A missing dir: exit 2.
mkdir -p "$WORK/plain" && printf '{ "dependencies": { "vue": "^3.5.0" } }\n' > "$WORK/plain/package.json"
set +e; bash "$S/theme-sources.sh" "$WORK/plain" >/dev/null; code=$?; set -e
[ "$code" = 1 ] || fail "no Nuxt UI or Tailwind: exit 1, got $code"
set +e; bash "$S/theme-sources.sh" "$WORK/missing" >/dev/null 2>&1; code=$?; set -e
[ "$code" = 2 ] || fail "missing dir: exit 2, got $code"

# --- drift-candidates.sh -------------------------------------------------------
out="$(bash "$S/drift-candidates.sh" app/pages/settings.vue app/components/settings app/app.config.ts app/assets/css/main.css)"
has "$out" '2 files scanned.'             # app.config and the theme CSS are skipped
sec() { awk -v h="## $2" '$0 == h { on = 1; next } /^## / { on = 0 } on' <<<"$1"; }
raw="$(sec "$out" 'Raw colors')"
has "$raw" "ProfileCard.vue:7:.x { color: #123abc; }"
has "$raw" "rgb(1,2,3)"
has "$raw" "bg-[#ff0000]"
hasnt "$raw" '#feed'                      # an anchor, not a color
arb="$(sec "$out" 'Arbitrary values')"
has "$arb" 'p-[13px]'
pal="$(sec "$out" 'Raw palette shades')"
has "$pal" 'text-gray-500'
has "$pal" 'dark:bg-zinc-900'
hasnt "$pal" 'ProfileCard.vue:3:'        # only semantic utilities there: text-muted, rounded-md
has "$(sec "$out" 'Dark variants')" 'dark:bg-zinc-900'
has "$(sec "$out" 'Inline styles')" ':style="{ color'
ovr="$(sec "$out" 'Overrides')"
has "$ovr" ":ui=\"{ base: 'px-6' }\""
has "$ovr" '!text-red-500'
has "$ovr" 'px-4!'
[ "$(grep -c 'ProfileCard.vue:2:' <<<"$ovr")" = 1 ] || fail "!isOpen is not an important utility"
capped="$(UI_DRIFT_MAX=1 bash "$S/drift-candidates.sh" app)"
has "$capped" '- ... 2 more (set UI_DRIFT_MAX to see them)'
set +e; bash "$S/drift-candidates.sh" nope.vue >/dev/null 2>&1; code=$?; set -e
[ "$code" = 2 ] || fail "missing file: exit 2, got $code"

# --- design-md-check.sh --------------------------------------------------------
cat > DESIGN.md <<'EOF'
---
version: alpha
name: Shop
colors:
  primary: "#ef4444"
  brand-500: "#ef4444"
typography:
  sans:
    fontFamily: Public Sans
rounded:
  base: 0.375rem
---

## Overview

A shop.

## Colors

Primary actions use `primary`.

## Themes

| Token | Light | Dark |
|-------|-------|------|
| primary | brand-700 | brand-200 |
EOF
sed 's/^  sans:$/  sans: Public Sans/; /^    fontFamily: Public Sans$/d' DESIGN.md > BROKEN.md

set +e; bash "$S/design-md-check.sh" nope.md >/dev/null 2>&1; code=$?; set -e
[ "$code" = 2 ] || fail "missing DESIGN.md: exit 2, got $code"

if command -v npx >/dev/null && [ "${UI_TESTS_OFFLINE:-0}" != 1 ]; then
  set +e; out="$(bash "$S/design-md-check.sh" DESIGN.md)"; code=$?; set -e
  if [ "$code" = 2 ]; then
    echo "ui: design.md CLI unavailable, skipped its checks"
  else
    [ "$code" = 0 ] || fail "valid DESIGN.md: exit 0, got $code"$'\n'"$out"
    has "$out" '- typography: exported'
    has "$out" 'Result: valid'
    set +e; out="$(bash "$S/design-md-check.sh" BROKEN.md)"; code=$?; set -e
    [ "$code" = 1 ] || fail "scalar typography: exit 1, got $code"$'\n'"$out"
    has "$out" '- FAIL typography: populated in the frontmatter, missing from the export'
    has "$out" 'Result: invalid'
  fi
else
  echo "ui: no npx or UI_TESTS_OFFLINE=1, skipped the design.md CLI checks"
fi

echo "ui: OK"
