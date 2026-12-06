---
name: ui-audit
description: Use when asked to review, refine or clean up the UI of a Nuxt UI or Tailwind v4 product without replacing its identity, to find design-system drift on a page or flow, or to prepare a design handoff. Read-only on source: proves at most three findings against the product's own design contract and writes plans for another agent.
argument-hint: "[route, page or flow] [--plan <finding #>]"
disable-model-invocation: true
---

# UI audit

Audit one coherent surface against the design system that actually governs it. Keep the product's identity, reuse what exists, and prefer no finding to an unsupported one. Plans are written only for findings the user picks; another agent carries them out.

## Boundaries

- Never change product source. Create or edit files only under `design-plans/` (or the folder the repo already uses for plans).
- Install nothing, run no formatter, commit and push nothing.
- Do not edit `DESIGN.md` or other design docs. An accepted documentation change goes into the plan for its executor.
- Look at rendered pages only when the user gives screenshots or asks for a visual check.
- Every plan stands alone: its executor has none of this conversation.

## 1. Pick the surface

Take the user's scope. When it is broad, pick one deployable app and one surface family that serves a primary task (a page and its states, a flow), and say which.

Trace from the route, not from a repository-wide search:

1. the page in `pages/` (or `app/pages/`) and its layout;
2. the components it renders: in Nuxt, an auto-imported name resolves to a file under `components/` by its path (`<SettingsProfileCard>` is `components/settings/ProfileCard.vue` or `components/SettingsProfileCard.vue`), or to an explicit import;
3. the Nuxt UI components inside them (`U*`) and what styles each instance, in the order that wins: the component's theme, then `ui.<component>` in `app.config`, then an enclosing `UTheme`, then its own `ui` and `class` props;
4. the theme values those reach: `ui.colors`, `--ui-*` overrides, `@theme` tokens.

A connection exists only when rendering, an import, a prop, resolved config, CSS inheritance or a loaded generated file proves it. A shared name, a similar token or a nearby folder proves nothing. Keep other apps, previews, playgrounds and legacy code out unless the trace reaches them.

Write the traced files down; the next steps read only those.

## 2. Reconstruct the contract

Use, in this order, a source only after checking it is current and governs this surface:

1. `DESIGN.md` of the product or of the design system it depends on (made by `/aisoul:ui-design-md`);
2. written design guidance in the repo, and the design tool's variables when the user names a file;
3. the theme itself, located with:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/ui/theme-sources.sh" <app dir>
```

Drafts, proposals, migrations and task lists describe intent, not the contract, unless marked accepted. No design doc is not a finding.

Record before looking for problems:

```markdown
## Design language
- Audited surface:
- Design sources:
- Documented decisions:
- Governing owners and consumers:
- Explicit exceptions:
```

`Explicit exceptions` is `None documented` unless a cited source names one.

## 3. Collect candidates

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/ui/drift-candidates.sh" <traced files...>
```

It lists raw colors, arbitrary Tailwind values, raw palette shades where Nuxt UI has semantic utilities (`text-gray-500` against `text-muted`), `dark:` classes (semantic utilities already follow the color mode), inline styles, `:ui` props and important utilities. Add what reading the traced files shows: contradictions between sibling variants, labels and states that disagree within one task, responsive branches that diverge.

Every line is a candidate. A search hit, a repetition or a difference between two implementations is never a finding by itself.

## 4. Prove findings

A candidate is in scope only when fixing it mainly changes presentation: color, typography, spacing, layout, radius, component variant, copy, or conformance to a written design rule. If the fix mainly changes whether something works, it is not a design finding.

Keep a candidate only with all three proofs, each labeled **observed** (read in a source as is), **resolved** (followed through config or aliases to the value that renders) or **inferred** (from usage or recurrence only). An inferred proof does not count.

1. **Contract**: a binding decision for this property and scope (a `DESIGN.md` token or rule, a written guideline, the theme's semantic layer), or a direct contradiction in what users see within the same task. "Prefer", "generally", names, omissions and repetition are not contracts.
2. **Runtime**: the cited value or owner reaches this surface through the traced path, with Nuxt UI's precedence followed (a `:ui` prop beats `app.config`; a `UTheme` wrapper beats `app.config` but not the prop). Do not compare two different layers or lifecycle states.
3. **Correction**: exactly one change the evidence demands, naming the existing token, semantic utility, variant or component it uses (`text-muted` instead of `text-gray-500`; drop the `:ui` override so the `app.config` default applies). If the evidence allows several fixes, or the fix needs a product decision nobody made, drop the candidate.

Source alone can prove token, typography, color, spacing, layout, copy, variant, responsive-presentation and written-rule violations. Hierarchy, prominence, density, clarity and discoverability need screenshots or user evidence.

Drop accessibility and HTML/ARIA findings unless the user asked for them (then hand them to an accessibility review skill). Drop broken routes, data wiring, failing actions, metadata, performance, architecture and code quality unless the user asked or a design contract covers them.

Set confidence only after all three proofs pass. Reuse an existing owner when the evidence allows; never create a shared component or token from repetition alone.

## 5. Try to break each finding

Reopen every cited file and try to falsify the finding. Delete it when:

- the problem does not match the code exactly;
- the rule does not govern that property on that surface;
- other evidence shows the difference is deliberate (an explicit exception, a variant made for it);
- the evidence supports more than one fix;
- the fix invents product intent;
- another finding has the same root cause.

## 6. Report

Order the survivors by confidence, user impact, reach and cost of the fix. Stop at three.

```markdown
## Design language
<as recorded in step 2>

## Findings
| # | Problem | Evidence | Proposed change | Scope | Confidence |
|---|---------|----------|-----------------|-------|------------|

## Improve first
<one finding and why, or "No supported recommendation.">

## Verdict
<READY / READY WITH GAPS / UNVERIFIED, see below>
```

Evidence cites the contract, the runtime path and the visible consequence, each with `file:line` and its label. Proposed change holds one correction. A row missing any column, Confidence included, is deleted.

With no survivor: `No supported findings were found.` and `No supported recommendation.`

Verdict, exactly one:

- **READY**: the trace covered the surface and every finding passed all three proofs;
- **READY WITH GAPS**: as READY, and these parts were not traced or not checked: <list>;
- **UNVERIFIED**: there is no usable contract (no `DESIGN.md`, no written guidance, a theme too thin to judge against), or the trace could not be completed. Findings may still be listed, marked as resting on the theme alone.

When findings survive, stop and ask which ones to turn into plans, unless the user already chose. Asked to fix directly: offer a plan, never implement.

## 7. Plans for the chosen findings

Read `${CLAUDE_PLUGIN_ROOT}/skills/ui-audit/references/plan-template.md`. One plan per chosen change, never one per symptom, at `design-plans/<slug>.md`.

Before writing: reopen every cited source, record the current commit (`git rev-parse --short HEAD`), name the exact tokens, utilities, variants and exemplar files to reuse, and trace every surface the change reaches. Update an existing plan instead of writing a second one.

No invented values where the theme has a token or the component a variant. A new token or component only after showing why the existing system cannot express the decision, and which consumers share it.

Asked to reconcile: recheck existing plans against current source and the contract; update stale evidence, affected surfaces and status.

## Shortcuts that make false findings

| The thought | What to do instead |
|-------------|-------------------|
| "Twelve hex colors in one file, that is drift" | Candidates until a contract names the token they should be |
| "Grep the whole repo for gray classes" | Trace the surface first; scan only the traced files |
| "The `app.config` says outline, so this solid button is wrong" | Check the instance's `ui` and `color`/`variant` props and any `UTheme` above it first |
| "It looks cramped" | Density needs screenshots or user evidence; source cannot prove it |
| "Both `text-muted` and `text-toned` would work" | Two fixes means no finding |
| "These three cards repeat, make a shared component" | Repetition is not a contract; reuse an owner that exists |
| "No DESIGN.md, so everything is unregulated" | Use the theme's semantic layer as the contract and say UNVERIFIED |

Based on `improve-ui` from [ibelick/skills](https://github.com/ibelick/skills) (MIT); the Nuxt UI trace and precedence, labels, verdict and scripts are this plugin's.
