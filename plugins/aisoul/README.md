# aisoul

Grygorii Liashenko's skill set for Claude Code. Every skill is invoked as `/aisoul:<skill>`.

The `pr` and `retro` skills work on any stack: they take gates from the overlay, CI, the project's own instructions or its build files (`package.json`, `Makefile`, `pyproject.toml`, `go.mod`, `Cargo.toml`, `Gemfile`, `composer.json`), and their risk signals know JS/TS, Python, Go, Ruby, Rust, Java and shell. The `untangle` skills work on any stack too: git history and the patch census need no adapter, and a stack adapter adds the dependency graph, dead code and stack examples. Nuxt / Vue / TypeScript has one built in; other stacks run on the core and say which measurements are unverified. The `ui` skills are for Nuxt UI (v3, v4) and other Tailwind v4 projects: they read the theme where Nuxt UI keeps it.

## Skills

| Skill | Group | Stack | What it does |
|-------|-------|-------|--------------|
| `/aisoul:untangle-audit [path or concern]` | untangle | any (adapter: Nuxt) | Read-only. Measures change locality and patches, finds causes, writes a decision log of PR-sized fixes to `docs/untangle/`. Changes no code. |
| `/aisoul:untangle-fix <log path> <fix id>` | untangle | any (adapter: Nuxt) | Applies one fix from the log as one branch and one PR: re-verify, pin behavior with tests, implement, separate review, update the log. |
| `/aisoul:pr-describe [branch \| --squash <sha>]` | pr | any | Writes a short, evidence-first PR description whose length follows the diff. Also triggers when you ask for a PR description. |
| `/aisoul:pr-review [PR \| branch] [--own]` | pr | any | Reviews a branch for approval: scope, bug hunt, context checks, gates, merge risk, triage with proof, a ledger of every finding and paste-ready comments. `--own` returns a fix list instead. |
| `/aisoul:pr-risk [PR \| branch \| --squash <sha>]` | pr | any | Assesses merge risk in five dimensions with evidence and one risk-lowering action each. Read-only; posts a PR comment only when asked. Also triggers when you ask how risky a PR is. |
| `/aisoul:retro-audit [session \| --queue \| --last <n>]` | retro | any | Read-only. Reads agent session transcripts, finds the friction (corrections, failed attempts, long searches, costly calls) and writes a decision log of PR-sized fixes to the agent's environment to `docs/retro/`. Changes nothing. |
| `/aisoul:retro-fix <log path> <fix id>` | retro | any | Applies one fix from a retro log as one branch and one PR, after proving it would have caught the session's case; separate review, log update. |
| `/aisoul:retro-curate [--days <n>]` | retro | any | Read-only. Periodic pruning of unused or overlapping skills, bloated skills, noisy checks and steering lines a check now covers. Writes a log for `retro-fix`. |
| `/aisoul:ui-design-md [path \| URL] [--figma <url>]` | ui | Nuxt UI / Tailwind v4 | Writes a `DESIGN.md` from the decisions the theme, design guidance or a design file make: every token labeled observed or resolved, nothing inferred in YAML, dark values in a Themes table. Validated with a check stricter than the design.md CLI; ends with READY, READY WITH GAPS or UNVERIFIED. Changes nothing else. |
| `/aisoul:ui-audit [route \| page \| flow]` | ui | Nuxt UI / Tailwind v4 | Read-only. Traces one surface from its route through components and Nuxt UI's override order, keeps only findings with a contract, a runtime path and one correction, reports at most three, and writes plans to `design-plans/` for the ones you pick. |

Skills are named `<group>-<action>` so related ones sort together in `/` completion. Heavy workflows run only when you call them (`disable-model-invocation: true`).

## Project overlays

A skill that needs project facts (where files go, what CI already checks, which environment is "real") reads them from `.claude/aisoul/<skill>.md` in the project, if it exists, and falls back to its defaults otherwise. Project specifics stay in the project; this plugin stays general. Each such skill ships an `overlay-template.md` next to its `SKILL.md`.

## pr

`/aisoul:pr-describe` treats a PR description as evidence a reviewer can check, ordered so the reader can stop at any point.

- **Size follows the diff.** Up to ~50 changed lines (tests count, `docs/` and lockfiles do not): title, one paragraph, the evidence, a **Not checked:** line, ~150 words, no headings. Larger: `What`, an optional `Why <the hard part>`, `Evidence`, `Review notes`, `Follow-ups`, ~400 words outside `<details>`.
- **Evidence by change type**: captures for UI, the failing test for a bug fix, a table for performance, real output for tooling, the literal shape for API contracts.
- **Nothing the Checks tab already shows**, unless it is what the change is about.
- **Long proof goes in `<details>`**, so it stays in the PR without costing the reader.

Scripts in `scripts/pr/`:

| Script | What it does |
|--------|--------------|
| `size.sh [branch \| --squash <sha>]` | changed lines without excluded paths, and the shape (`PR_BASE`, `PR_EXCLUDE`, `PR_SMALL_MAX`); exit 2 on an empty range |
| `check.sh <file> <small\|large>` | word budget, Not checked line, no headings in small, no bare `#<number>` outside code, no em dash |
| `risk-facts.sh [branch \| --squash <sha>]` | changed files, sensitive paths by category, signals in changed lines (`PR_BASE`, `PR_RISK_*`); exit 2 on an empty range |
| `risk-check.sh <file>` | a pr-risk assessment against its output format |
| `overlay-env.sh <overlay.md>` | an overlay's base, paths and API lists as environment variables for the scripts |

Overlay: copy `skills/pr-describe/overlay-template.md` to `.claude/aisoul/pr-describe.md` in the project and fill in location, title format, excluded paths, what the Checks tab shows, the live environment, screenshot widths, an optional disclosure line and an optional house example.

`/aisoul:pr-risk` answers the reviewer's real question: what happens if this is merged and it is wrong.

| Dimension | Asks |
|-----------|------|
| Scope fit | does the change do what it says, and only that? |
| Blast radius | if it is wrong, how much breaks, for whom? Sensitive paths raise it |
| Verification | is it proven at the level the change needs? |
| Reversibility | does a revert undo it, or is it a one-way door? |
| Observability | if it breaks in production, does someone find out first? |

Overall risk comes from explicit rules (a one-way door on anything but an isolated change is high; a large blast radius without proof is high; two high dimensions are high), not an average that would hide them. `scripts/pr/risk-facts.sh` collects the mechanical facts first: sensitive paths by category and signals in the changed lines. Overlay: `skills/pr-risk/overlay-template.md` to `.claude/aisoul/pr-risk.md` (extra sensitive paths, error reporting and flag APIs, how rollback works).

Use it as a review aid (chat, or a PR comment when asked) or as a self-check before asking for review: pair it with `pr-describe`, whose Evidence section is what Verification reads.

`/aisoul:pr-review` turns a review into a decision. It works in its own worktree of the reviewed commit, where the gates run and where the bug hunt (the built-in `/code-review`) runs as a separate headless `claude -p` session, because a `/code-review` called from the session itself sees the start directory's empty diff. Its cost, which the session's `/cost` does not show, is reported with the gates. It checks the change against its spec (found by `spec-find.sh`: ticket references, spec files the branch changes or names, then the user), takes findings from the bug hunt and, when installed, a standards review, and rates none of them until context checks have run on them: verified in the code, checked against stacked branches, against the base (pre-existing, reachable), against feature flags and the contract source, against changed test expectations and duplication. A finding is a Blocker only if this branch introduced it, nothing stacked handles it, it is a broken valid-input flow, data loss, a security issue, a red gate or an architectural violation, and it can be shown to fail. The reply is a verdict with the merge risk from `pr-risk`, gate results, a ledger of every finding with its status, and paste-ready comments whose links and placement lines come from `comment-link.sh`.

| Script | What it does |
|--------|--------------|
| `scope.sh [branch]` | ahead/behind the remote base, merge state and conflicting files (exit 3: stop), commits, diffstat |
| `stacked.sh [branch] [-- paths]` | branches built on this one, counted from the merge base, with merge states and their diff for given paths |
| `ratchet.sh [--code] '<ERE>' [branch] [-- pathspec]` | a pattern added vs removed (`--code`: comments left out); exit 0 down, 1 even, 2 up |
| `changed-expects.sh [branch]` | test assertions the branch changed or removed, not just added |
| `comment-link.sh <path> <line> [end] [branch]` | link at the pushed commit and the placement line GitHub will accept |
| `spec-find.sh [branch]` | ticket and issue references, and candidate spec files: changed by the branch, naming a ticket, sharing words with the branch name (`PR_SPEC_DIRS`, `PR_TICKET_RE`); exit 1 with none |

Overlay: `skills/pr-review/overlay-template.md` to `.claude/aisoul/pr-review.md`: gates, ratchets, constraints, feature flags, where the API contract lives, the own-branch handoff, comment language and a disclosure line.

## untangle

Measure how expensive change is in a codebase, log the causes, and fix them one small PR at a time.

### Finding kinds

| ID | Kind | Question |
|----|------|----------|
| C | Change coupling | does one change silently require edits elsewhere? |
| D | Dependency direction | does stable code depend on more volatile code? |
| M | Shallow modules | does the interface cost as much as it saves? |
| W | Dead weight | does it exist without a current reason? |
| P | Patches | is this code hiding a gap in the design? |

Headline metrics: **change locality** (median and p90 files per commit) and **patch count**.

### Scripts

`scripts/untangle/` holds the measurements the audit runs. They also work standalone from any repo root:

```bash
bash plugins/aisoul/scripts/untangle/measure.sh                  # all measurements
bash plugins/aisoul/scripts/untangle/measure.sh app/features/x   # scoped
UNTANGLE_SKIP_NET=1 bash plugins/aisoul/scripts/untangle/measure.sh   # git and grep only
```

| Script | Needs | Output in `$UNTANGLE_OUT` (default `/tmp/untangle`) |
|--------|-------|------|
| `adapter.sh` | | the adapter in use and its reference, or `none` |
| `locality.sh` | git history | `locality.txt` |
| `churn.sh` | git history | `churn.txt` |
| `cochange.sh` | git history | `cochange.txt` |
| `patches.sh` | ripgrep or grep | `patches.txt` + counts; core patterns know JS/TS, Python, PHP, Ruby, Go, Java, plus the adapter's own |
| `deps.sh` | the adapter's deps step | `deps.txt`, or an `UNVERIFIED` line |
| `deadweight.sh` | the adapter's deadweight step | `deadweight.txt`, or an `UNVERIFIED` line |
| `surface.sh` | the adapter's surface step | `surface/` |

The history scripts refuse a shallow clone (exit 3), because cut history looks like a quiet, well-factored codebase. In GitHub Actions use `fetch-depth: 0`; `UNTANGLE_ALLOW_SHALLOW=1` overrides.

Env: `UNTANGLE_SINCE` (default `6 months ago`), `UNTANGLE_OUT`, `UNTANGLE_TOP`, `UNTANGLE_MAX_FILES` (co-change skips bigger commits, default 25), `UNTANGLE_ADAPTER` (force one, or `none`), plus the adapter's own (Nuxt: `UNTANGLE_APP_PREFIX`, `UNTANGLE_TSCONFIG`).

Nothing is installed into the audited project and no config is written there.

### Stack adapters

`scripts/untangle/adapters/<name>/` holds everything stack-specific: detection, source folders and file types, the dependency, dead code and surface steps, and a `reference.md` the skills read for commands, tool caveats and what each finding kind looks like in that stack. The contract and how to add one: [`adapters/README.md`](scripts/untangle/adapters/README.md).

| Adapter | Detected by | deps | deadweight | surface |
|---------|-------------|------|------------|---------|
| `nuxt` | `nuxt.config.*` or `nuxt` in `package.json` | dependency-cruiser with Nuxt layout rules | knip | vue-tsc declarations |


## retro

Turn friction in coding-agent sessions into changes to what the next session starts with, so it cannot happen again. Not a memory system: it does not record what happened, it changes checks, review standards, skills and pointers.

### Finding kinds

| ID | Kind | Default fix |
|----|------|-------------|
| G | Guardrail gap: a check could have caught it, or one exists but is not wired | lint rule, type, test, hook, CI job |
| S | Standard missed: a judgement call review did not catch | a rule in the reviewer's standards |
| P | Procedure: found only after failed attempts, or a skill misled or did not load | a skill patch |
| N | Navigation: a long search for a file or a fact | a pointer in a file the agent already reads |
| A | Access: information the agent could not reach | a log file, a script, read-only access |
| T | Tool economy: expensive calls that returned little | a narrower call or a cheaper tool |
| X | Steering debt: steering lines that change nothing or belong in a check | delete or move |

Every finding is routed down one ladder: a deterministic check first, then a reviewer standard, then a skill patch, then a pointer, and an always-loaded steering line only with a reason the others fail. Every finding cites the transcript line it comes from (`<session>:L<n>`), and an independent pass confirms each one before it reaches the log. `retro-fix` proves a fix against the session's case before it lands: a new check must fail on the old mistake, a reordered skill is replayed in a headless session.

### Collecting sessions

The plugin registers a `SessionEnd` hook (`scripts/retro/collect.mjs`) that does nothing until you opt in, per Claude Code config directory:

```bash
mkdir -p "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/aisoul"
touch "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/aisoul/retro-collect"
```

From then on, a session with friction (15+ tool calls, 2+ tool errors, 4+ messages from you, or any interruption) is appended to `${CLAUDE_CONFIG_DIR}/aisoul/retro-queue.tsv`. The hook runs no model and touches no project; `/aisoul:retro-audit --queue` picks the queue up for the current project and removes what it handled. Separate config directories keep separate queues and see only their own sessions. Opt out by deleting the file. Where an organization's policy turns off plugin hooks, the queue stays empty; `--last <n>` works without it. Env: `RETRO_MIN_TOOLS`, `RETRO_MIN_ERRORS`, `RETRO_MIN_HUMAN`, `RETRO_IGNORE` (regex on the session directory), `AISOUL_RETRO_SKIP=1` for headless runs that should never be queued.

### Scripts

`scripts/retro/` reads Claude Code transcripts (`$CLAUDE_CONFIG_DIR/projects/**/*.jsonl`). It needs Node 18+ and nothing else. The transcript format is not a public contract, so the reader skips anything it does not recognise instead of failing.

| Script | What it does |
|--------|--------------|
| `sessions.mjs [--cwd <dir>] [--all] [--limit <n>]` | newest sessions of a project: last activity, tool calls, tool errors, human messages, path |
| `sessions.mjs --queue` / `--drop <transcript>` | the collector's queue for this project, and removing handled sessions |
| `signals.mjs <transcript> [...]` | human messages, interruptions, tool errors, repeated commands, reads before the first edit, re-reads, edit churn, large results, compactions and skill use, each with its line (`RETRO_LARGE`, `RETRO_REPEAT`, `RETRO_REREAD`, `RETRO_CHURN`) |
| `usage.mjs [--days <n>] [name ...]` | uses, sessions and last use per skill and slash command; named skills with no use are listed as 0 |
| `collect.mjs` | the `SessionEnd` hook above |

Overlay: `skills/retro-audit/overlay-template.md` to `.claude/aisoul/retro-audit.md`: log folder, standards file, where skills are maintained, extra steering files, guardrail commands. All three retro skills read it.

Transcripts hold private code and messages. The skills quote at most one short line per evidence point, never secrets, and a fix aimed at a shared skills repo carries no project specifics.

## ui

`/aisoul:ui-design-md` and `/aisoul:ui-audit` work as a pair: the first writes the contract, the second audits a surface against it. Without a `DESIGN.md`, the audit falls back to the theme's semantic layer and says UNVERIFIED.

### Scripts

| Script | What it does |
|--------|--------------|
| `ui/theme-sources.sh [dir]` | stack versions, design docs, CSS entry files, every `@theme` and `--ui-*` variable with its selector (`:root`, `.dark`), palettes with their shade count, the `ui` blocks of `app.config` and `nuxt.config`, `UTheme` wrappers and `:ui` props; exit 1 without Nuxt UI or Tailwind |
| `ui/drift-candidates.sh <files or dirs>` | candidates in the traced files: raw colors, arbitrary Tailwind values, raw palette shades, `dark:` variants, inline styles, `:ui` props and important utilities; skips the theme files |
| `ui/design-md-check.sh [DESIGN.md] [format]` | runs `@google/design.md` lint and export and fails on what the CLI lets through: schema warnings (it exits 0 on them) and populated categories missing from the export (it drops them silently); exit 2 when the CLI cannot run |

## Credits

- **untangle**: inspired by [caldoai/skills `untangle-codebase`](https://github.com/caldoai/skills) (MIT). The taxonomy, metrics, scripts and workflow here are independent. Background reading is listed at the end of the audit skill.
- **pr-describe**: ideas taken from Hugo RCD's [What my pull requests look like now](https://hugorcd.com/writing/what-my-pull-requests-look-like-now): evidence chosen by change type, an order the reader can stop at, "before" from the base branch, demo data only, one line on what was not checked. The size rule, word budgets, scripts and overlay are ours.
- **pr-review**: generalised from the author's own project review skill; every project-specific value moved to the overlay. The Spec check's search order and its three kinds of spec findings come from Matt Pocock's [`code-review`](https://github.com/mattpocock/skills) (MIT), which `pr-review` can also run as its standards review.
- **pr-risk**: inspired by Warp's [`merge-risk`](https://github.com/warpdotdev/common-skills) (MIT), which credits Matt Pocock's `pr` skill. The idea of rating alignment, impact, verification, rollback cost and error detection comes from there; the wording, the rule-based overall risk, the "Lower it" actions, the self-check mode, the facts script and the overlay are ours.
- **retro**: the environment-over-memory idea, the categories behind G, S, N, A, T and X, and the mechanical-versus-judgement split come from Matt Pocock's [`retro`](https://github.com/mattpocock/skills) (MIT). The skill patch order, never keeping environment failures or one-off details, and periodic curation come from the learning loop in Nous Research's [Hermes Agent](https://github.com/NousResearch/hermes-agent) (MIT). The routing ladder, evidence rule, proofs, scripts, collector and audit/fix split are ours, the last after `untangle`.
- **ui**: `ui-design-md` is based on `create-design-md` and `ui-audit` on `improve-ui`, both from [ibelick/skills](https://github.com/ibelick/skills) (MIT, Julien Thibeaut): the evidence pipeline, the three proofs, the falsification pass, the three-finding cap and the plan template come from there. The Nuxt UI mapping and override order, the observed/resolved/inferred labels, the READY / READY WITH GAPS / UNVERIFIED verdict and the shortcuts tables (ideas from [Atharvsinh-codez/skills](https://github.com/Atharvsinh-codez/skills) `design-to-code`, MIT), the scripts and the stricter DESIGN.md check are ours. The format and its CLI are Google's [design.md](https://github.com/google-labs-code/design.md).
