---
name: ui-design-md
description: Use when asked to create or update a DESIGN.md for a Nuxt UI or Tailwind v4 product, to document its design language or tokens for coding agents, or to turn a design system repo's theme into a contract other apps can follow. Records only decisions a governing source makes, validates with Google's design.md CLI. Changes nothing but DESIGN.md.
argument-hint: "[product path | URL] [--figma <file url>]"
disable-model-invocation: true
---

# DESIGN.md for a Nuxt UI product

Write a `DESIGN.md` ([Google's format](https://github.com/google-labs-code/design.md)) that records the design language governing one product: the decisions, not every value that happens to exist. Coding agents read it as persistent UI context; `/aisoul:ui-audit` uses it as the contract it audits against.

## Boundaries

- Write only `DESIGN.md`. Change no source, dependency, config or generated file.
- Use the DESIGN.md schema below. Never invent a second token schema.
- Never turn repetition, local styling or taste into product intent.
- Keep the evidence ledger, conflicts and rejected candidates out of `DESIGN.md`; they go in the report.

## 1. Pick the product and the mode

- **Repository mode** (source available, the default): the product is one deployable app, or a design system package or Nuxt layer the apps consume. With several apps and no name from the user, ask. `DESIGN.md` goes in the product's root, next to its `nuxt.config` or `package.json`.
- **URL mode** (a public site, no source): needs a browser that reads computed styles (Claude in Chrome or the built-in browser). Without one, ask for source or screenshots; never write a DESIGN.md from copy or HTML alone. The result is a draft and says so in its Overview.
- **Design source** (`--figma`, or the user names one): a design tool's variables, read through its tools (the Figma MCP's variable definitions), are explicit design guidance. They join either mode as a governing source.

## 2. Find the sources

Repository mode:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/ui/theme-sources.sh" <product dir>
```

It lists, with `file:line`, the stack, existing design documents, the CSS entry files, every theme variable with the selector it sits in (`@theme`, `:root`, `.dark`), the `ui` blocks of `app.config` and `nuxt.config` (or `vite.config` for Vue), and local overrides (`UTheme`, `:ui` props). Exit 1: the project uses neither Nuxt UI nor Tailwind, and this skill does not fit.

Read in this order; a source counts only when the product imports, extends or renders it (a design system package counts in an app that depends on it):

1. an existing `DESIGN.md` and written design guidance (design docs, the design tool's variables);
2. `@theme` in the CSS entry file: `--color-*` palettes, `--font-*`, `--text-*`, `--radius-*`, `--breakpoint-*`, `--ease-*`, `--container-*`;
3. Nuxt UI's semantic layer: `ui.colors` in `app.config` (which palette each of `primary`, `secondary`, `success`, `info`, `warning`, `error`, `neutral` and any extra color from `nuxt.config` `ui.theme.colors` points to), and `--ui-*` overrides in `:root` and `.dark` (`--ui-primary`, `--ui-text-*`, `--ui-bg-*`, `--ui-border-*`, `--ui-radius`, `--ui-container`, `--ui-header-height`);
4. component defaults: `ui.<component>` in `app.config` (slots, variants, `defaultVariants`) and `ui.theme.defaultVariants` in `nuxt.config`;
5. representative pages and layouts, only to confirm that a source above reaches what users see.

Leave out proposals, migrations, playgrounds, docs sites, previews, legacy code and packages with a similar name unless the product uses them.

## 3. Ledger every candidate

Before writing anything, keep a private ledger, one row per candidate:

`role | value | source file:line | scope | recurrence | label`

Every row gets one label:

| Label | Meaning | May go in YAML |
|-------|---------|----------------|
| **observed** | written in a governing source as is (`--font-sans: 'Public Sans'`) | yes |
| **resolved** | followed through aliases to a value (`primary` -> `brand` in `app.config` -> `--color-brand-500` -> `#ef4444`; a Tailwind default palette -> its value in `node_modules/tailwindcss/theme.css`) | yes, the final value, with the chain in the ledger |
| **inferred** | seen in usage or recurrence only, with no source deciding it | no: prose at most, scoped to where it was seen, and only if it changes an implementation choice |

URL mode has no observed rows for token names: a value is resolved when the computed style and a loaded CSS declaration agree, or when the same computed value recurs for the same role across the sampled templates (up to three pages, desktop and mobile).

## 4. Map Nuxt UI onto the schema

The frontmatter keys are `version: alpha`, `name` (required), `description`, `colors`, `typography`, `rounded`, `spacing`, `components`. Token names match `^[a-zA-Z0-9][a-zA-Z0-9-]*$`. References are `{path.to.token}`.

- **colors**: a flat map.
  - Semantic roles the product sets (`primary`, `neutral`, ...): the resolved light-mode value of the shade Nuxt UI uses, `500` by default, or the shade a `:root` `--ui-primary` override names.
  - Custom palettes from `@theme`: their source names (`brand-50` ... `brand-950`), every shade the source defines. A custom palette needs all 11 shades to work as a Nuxt UI color: report a palette with fewer as a conflict, do not fill it in.
  - `--ui-text-*`, `--ui-bg-*`, `--ui-border-*`: only when the product overrides them, named after their utility (`text-muted`, `bg-elevated`). The defaults derive from `neutral`; name the utilities in prose instead of copying values.
- **Themes (dark mode)**: the format has no theme syntax yet. Put light values in YAML. Add a `## Themes` section after Colors with a table `Token | Light | Dark` for each token whose dark value differs (`.dark` overrides, Nuxt UI's `400` shade for semantic colors). Never create `-light` and `-dark` token names.
- **typography**: a map of named scales whose children are `fontFamily`, `fontSize`, `fontWeight`, `lineHeight`, `letterSpacing`. `--font-sans` becomes `typography.sans.fontFamily`. Add sizes only from `--text-*` or written guidance. Never a scalar (`sans: Inter`).
- **rounded**: `--ui-radius` becomes `rounded.base`. Keep `--radius-*` names only where the product defines them; never derive `sm` to `3xl` from the multiplier.
- **spacing**: only what a source defines: a `--spacing` override, `--ui-container`, `--ui-header-height`, `--container-*`, under their source names (`ui-container`).
- **components**: YAML only for properties the format knows (`backgroundColor`, `textColor`, `typography`, `rounded`, `padding`, `size`, `height`, `width`) that resolve to tokens. A Nuxt UI default set in config (`defaultVariants: { color: 'neutral', variant: 'outline' }`) is a decision: one line of prose in `## Components`, never class strings.

If a mapping needs a token name, field, scale or relationship that no source states, leave the candidate out.

## 5. Write

Smallest valid frontmatter first, categories only when a source defines that system. Then the body, sections in this order and only those with supported content: Overview, Colors, Themes, Typography, Layout, Elevation & Depth, Shapes, Components, Do's and Don'ts.

- **Overview**: the product's purpose and its evidenced design direction. No invented personality or audience. URL mode: "Reconstructed from the public site on <date>; a draft."
- Every other sentence changes an implementation choice ("Body text uses `text-default`; secondary text `text-muted`, never a gray shade"). Cut inventories, generic advice and prose that restates YAML.
- Exact values live in YAML (and the Themes table), nowhere else.
- A Don't only when a source states the prohibition.
- When code and written guidance disagree, the document states the guidance; the conflict goes in the report.
- Updating: keep accepted decisions unless current evidence or the user replaces them; check with `npx -y @google/design.md@0.4.0 diff <old copy> DESIGN.md`.

## 6. Validate

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/ui/design-md-check.sh" <path>/DESIGN.md css-tailwind
```

`css-tailwind` because Nuxt UI v3 and v4 run on Tailwind v4 (use `json-tailwind` for a Tailwind v3 product, `dtcg` otherwise). The CLI's own lint exits 0 on schema warnings and its export drops what it cannot read, so the script fails on errors, schema warnings and any populated category missing from the export. Exit 1: fix the frontmatter and rerun; never report a document that fails. Exit 2: the CLI could not run; the verdict is UNVERIFIED.

## 7. Report

- product, mode, and the path of `DESIGN.md`
- sources used, each with `file:line`
- conflicts found and left out (code against guidance, a palette short of shades, a dark value with no light one)
- the check's result
- **verdict**, exactly one:
  - **READY**: the check passed and every YAML value is observed or resolved
  - **READY WITH GAPS**: as READY, and these categories or roles were left out: <list>
  - **UNVERIFIED**: the check could not run, or a value could not be traced to a source. Never report READY without a passing check.

## Shortcuts that break the document

| The thought | What to do instead |
|-------------|-------------------|
| "Lint passed, so it is valid" | Lint passes on a broken schema; run `design-md-check.sh` and read its export check |
| "This gray appears everywhere, it must be the text color" | Inferred: it stays out of YAML until a source names it |
| "I will fill in the missing shades so the palette is complete" | Report the gap; invented values become the contract |
| "Copy all the Nuxt UI defaults so agents have everything" | Only what the product decides; name default utilities in prose |
| "`sm` to `3xl` are easy to compute from `--ui-radius`" | Record `rounded.base` only; derived steps are not decisions |
| "The brand feels playful" | No source, no personality; describe what is evidenced |
| "Code says rounded-full, the design file says 8px; I will pick one" | The document follows the guidance; report the conflict |

Based on `create-design-md` from [ibelick/skills](https://github.com/ibelick/skills) (MIT); the Nuxt UI mapping, labels, verdict, scripts and check are this plugin's.
