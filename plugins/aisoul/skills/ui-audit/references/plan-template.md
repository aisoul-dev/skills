# Design plan template

One plan per chosen finding, at `design-plans/<slug>.md`. The executor has no context but this file.

```markdown
# <Outcome, in one line>

Written against: <commit, or "unavailable">

## Evidence chain

- Surface: `<route, page file or rendered state>`
- Problem: <what the code shows, observed>
- Contract: `<DESIGN.md token or rule, guideline, or theme value>` (<observed | resolved>)
- Runtime: <how the value reaches the surface: file:line chain, with Nuxt UI precedence>
- Owner: `<file that should change>`
- Affected surfaces: `<paths or routes>`
- Uncertainty: <none, or what must be checked first>

## Design decision

<The change at the right scope, and why it removes the root cause.>

## Reuse

- `<token, semantic utility, variant, component or app.config key>`
- Exemplar: `<file that already does it right>`

A new token or component only with: why the existing system cannot express this, where it lives, which consumers share it.

## Changes

1. `<exact path>`
   - Change: <ready to implement>
   - Keep: <valid behavior or identity that must survive>
   - Check: <what to observe afterwards>

## Scope

- Inherits: <consumers that get the change too>
- Check: <consumers that may be affected>
- Exclude: <deliberate exceptions and unrelated work>

## Validation

- Product: <task and expected outcome>
- Interface: <routes, states, light and dark mode, long content, viewports>
- System: <no parallel pattern introduced; the reused owner is the one used>
- Repository: `<exact command>` -> <expected result>

## Stop conditions

- Stop if the code no longer matches the evidence chain (check `git diff <commit> -- <files>` first).
- Stop if the owner changed, or the scope has to grow beyond "Affected surfaces".

## Design documentation

- After the change is accepted and validated: <the decision to record and where, e.g. a rule in DESIGN.md>, or none
```
