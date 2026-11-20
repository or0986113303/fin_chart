# Spec Kit Integration

- Date: 2026-11-20
- Branch: `001-spec-kit-integration`
- Status: Implemented (awaiting commit and merge)
- Format note: this feature installs Spec Kit, so it cannot be specified with Spec Kit itself.
  It is written in the legacy design format and is the only feature exempt from the
  dual-format transition rule (see D1).

## Background and Goals

The project already has a "design first" rule: every structural change starts with a design
document in `docs/design/` (requirements, at least two options, three Mermaid diagrams).
GitHub Spec Kit (`specify` CLI 1.4.3, already installed at `~/.local/bin/specify`) provides a
spec-driven workflow for Claude Code: `spec.md` → `plan.md` → `tasks.md` → implementation,
plus consistency checks.

Goals:

1. Adopt Spec Kit as the authoritative design and implementation workflow.
2. Keep the legacy design format alive during a transition period, written side by side with
   the Spec Kit artifacts, and record how the two formats differ in the implementation they lead to.
3. Resolve the overlaps between Spec Kit and the existing rules (`CLAUDE.md`, git hooks,
   `dev_config/`) so there is exactly one source of truth for each rule.
4. Make every file in the repository English; only conversation with the user stays in
   Traditional Chinese.

## Confirmed Decisions

| ID | Topic | Decision |
| --- | --- | --- |
| D1 | Two design workflows | Spec Kit is authoritative. During the transition every feature also gets `legacy-design.md` (legacy format) and `format-comparison.md` (implementation differences between the two). The transition ends after 3 features; then the comparisons decide whether the legacy format is dropped. |
| D2 | Plan template | Add only a mandatory `Design Delta` section (comparison with the current architecture). Do not add the legacy requirements (two options, Mermaid diagrams) so the format comparison stays meaningful. |
| D3 | Document location | Move everything into `specs/`: `specs/architecture.md`, legacy documents into `specs/legacy/`. Delete `docs/design/`; `docs/` keeps only `SESSION_LOG.md`. |
| D4 | Constitution scope | Four principles only: Design First, Testability First, Never Weaken Checks, Minimal Dependencies. Architecture conventions (pure indicator functions, `MarketRepository`, no provider) stay in `CLAUDE.md`. |
| D5 | Testability First | "Code that can be tested" takes priority over "code that merely runs". Decide how a change is verified before implementing it. This refines, and does not conflict with, Design First. |
| D6 | Branch naming | Follow Spec Kit: install the `git` extension; branches are `NNN-slug`, sharing the number with `specs/NNN-slug/`. Every change, including bug fixes, goes through `/speckit-specify` (a bug-fix spec may be short but must contain reproduction steps and acceptance criteria). This branch is named manually. |
| D7 | `.claude/` and `.vscode/` | Skills are stored in `dev_config/claude/skills/`. `install_dev_config.sh` compares `dev_config/` with the installed copies, deletes extra files, and makes both directories identical to `dev_config/` (with a small preserve list for `.claude/`). |
| D8 | Language | All files in English (docs, rules, script output, comments, test names, history in `SESSION_LOG.md`). Conversation with the user stays in Traditional Chinese. App UI text is handled by i18n (feature 003). |
| D9 | `/speckit-implement` | Must follow the development workflow: `.dart` edits via Edit/Write only, `scripts/check.sh` after each phase, read `.dev/logs/` on failure, stop after three failed rounds on the same problem. |
| D10 | Work split | `001-spec-kit-integration` (this), `002-english-source-text`, `003-i18n-language-setting`. |
| D11 | i18n defaults (for 003) | Default language Traditional Chinese; the setting applies inside the app only (no system-locale following); the selector lives in the watchlist app bar menu. |

## Requirements and Constraints

Functional:

- `/speckit-*` skills are available in Claude Code sessions in this project.
- `/speckit-specify` creates the branch `NNN-slug` and `specs/NNN-slug/spec.md`.
- `plan.md` always contains `Design Delta`; `tasks.md` always ends each phase with `scripts/check.sh`.
- During the transition, each feature directory contains `legacy-design.md` and `format-comparison.md`.
- `scripts/install_dev_config.sh` leaves `.claude/` and `.vscode/` identical to `dev_config/`
  (except the preserve list) and shows the changes before applying them.

Constraints:

- Spec Kit upgrades regenerate `.claude/skills/speckit-*/SKILL.md` and the built-in templates.
  Project rules therefore must not live in those files; they go into the constitution,
  `.specify/templates/overrides/`, and `CLAUDE.md`, which upgrades do not overwrite
  (template resolution order: `overrides/` → presets → built-in, see `.specify/scripts/bash/common.sh`).
- The `git` extension creates the feature branch from the current `HEAD`, so `/speckit-specify`
  must start on `develop`.
- `.claude/settings.local.json` is personal and git-ignored; it must survive the sync.
- Existing git hooks (`check.sh` on commit/merge, session-log check on merge into `develop`,
  `develop` fast-forward after merge into `main`) stay unchanged; they do not inspect branch names.
- The project lives on a 9p mount (`/mnt/e`); `.dart` files are only changed through Edit/Write
  (not relevant to this branch, which changes no `.dart` files).

## Options

### Where project rules live

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Edit `.claude/skills/speckit-*/SKILL.md` and built-in templates directly | Rules sit exactly where the skill reads them | Overwritten or flagged as modified on every `specify` upgrade; rules scattered over 14 files |
| B | Constitution + `.specify/templates/overrides/` + `CLAUDE.md` | Upgrade-safe; the skills already read the constitution and resolve overrides; one place per rule | Rules are one indirection away from the skill text |

**Choice**: B, because upgrades must not silently drop project rules.

### Syncing `dev_config/` into `.claude/` and `.vscode/`

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Keep `cp -r` | Simple | Never removes stale files, so installed copies drift from `dev_config/` |
| B | `rsync -r -l --checksum --delete` with a preserve list (content comparison, so timestamps and permissions on the 9p mount never show as changes), preceded by `--dry-run --itemize-changes` to show the plan | Exact mirror; the dry run is the requested "compare first" step; `rsync` is available | Deleting is destructive, so the preserve list and confirmation prompt matter |
| C | Hand-written `diff -rq` + `rm` loop in Bash | No `rsync` dependency | More code to get right; reimplements rsync |

**Choice**: B. The dry-run output is shown and confirmed (unless `-y`) before anything is deleted.

### Where Spec Kit skills are owned

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Commit `.claude/skills/` directly | No extra step after `specify` upgrades | Breaks the rule that `.claude/` is a copy of `dev_config/`; the new `--delete` sync would remove them |
| B | Store in `dev_config/claude/skills/`; `scripts/speckit_sync.sh` pulls `.claude/skills/speckit-*` back into `dev_config/` after `specify init` / upgrade | Keeps `dev_config/` the single source; matches D7 | One extra command after upgrades (documented, and the install script warns if `.claude/skills/speckit-*` differs from `dev_config/`) |

**Choice**: B (decided in D7).

## Design

### Target layout

```text
.specify/                         Spec Kit (managed by specify CLI, committed)
  memory/constitution.md          four principles + development workflow
  templates/overrides/
    plan-template.md              built-in plan + mandatory "Design Delta"
    tasks-template.md             built-in tasks + phase rules (tests first, check.sh)
    legacy-design-template.md     legacy format (translated from docs/design/_template.md)
    format-comparison-template.md transition comparison
  extensions/git/                 branch creation (auto-commit stays disabled)
  extensions.yml
dev_config/
  claude/skills/speckit-*/        source of truth for the Spec Kit skills
  speckit-version                 Spec Kit version the skills were synced from (written by speckit_sync.sh)
  claude/settings.json            + allow .specify scripts
specs/
  README.md                       index (replaces docs/design/README.md)
  architecture.md                 whole-app architecture of develop
  legacy/                         pre-Spec Kit design documents (unnumbered)
    volume-delta-cvd.md  pane-order.md  web-route-restore.md
  001-spec-kit-integration/design.md   this document
  NNN-slug/                       spec.md plan.md research.md data-model.md tasks.md
                                  legacy-design.md format-comparison.md (transition only)
docs/SESSION_LOG.md               unchanged location, translated
scripts/
  install_dev_config.sh           changed: dry-run diff, then rsync --delete
  speckit_sync.sh                 new: .claude/skills/speckit-* -> dev_config/claude/skills/
```

`specs/legacy/` and `specs/architecture.md` do not start with digits, so the numbering scripts
ignore them (verified: with `specs/architecture.md` and `specs/architecture/` present, the next
feature after `001-*` is `002`).

### Component diagram

```mermaid
flowchart TB
  subgraph agent["Claude Code"]
    CM["CLAUDE.md"]:::changed
    SK["/speckit-* skills"]:::new
  end
  subgraph speckit[".specify/"]
    CON["constitution.md"]:::new
    OVR["templates/overrides/"]:::new
    GIT["git extension"]:::new
  end
  subgraph devcfg["dev_config/"]
    DCS["claude/skills/"]:::new
    DCC["claude/settings.json + hooks"]:::changed
    DCV["vscode/"]
  end
  subgraph scripts["scripts/"]
    INS["install_dev_config.sh"]:::changed
    SYN["speckit_sync.sh"]:::new
    CHK["check.sh"]
  end
  subgraph docs["specs/ + docs/"]
    ARCH["specs/architecture.md"]:::changed
    FEAT["specs/NNN-slug/"]:::new
    LOG["docs/SESSION_LOG.md"]:::changed
  end
  SK --> CON
  SK --> OVR
  SK --> GIT
  SK --> FEAT
  CM --> CON
  OVR --> ARCH
  INS --> DCS
  INS --> DCC
  INS --> DCV
  SYN --> DCS
  SK --> CHK
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Feature workflow (transition period)

```mermaid
flowchart TD
  A["Start on develop"] --> B["/speckit-specify"]
  B --> C["git extension: create branch NNN-slug<br/>and specs/NNN-slug/spec.md"]
  C --> D{"Ambiguities?"}
  D -- yes --> E["/speckit-clarify"] --> F
  D -- no --> F["/speckit-plan<br/>plan.md with Design Delta"]
  F --> G["Write legacy-design.md<br/>from legacy template, independently"]
  G --> H["Write format-comparison.md"]
  H --> I["Summarize design to user and wait"]
  I --> J["/speckit-tasks"]
  J --> K["/speckit-analyze"]
  K --> L{"Issues?"}
  L -- yes --> F
  L -- no --> M["/speckit-implement<br/>tests first; check.sh per phase"]
  M --> N["Update specs/architecture.md;<br/>update format-comparison.md with findings"]
  N --> O["SESSION_LOG.md note, commit"]
  O --> P["Merge into develop (--no-ff, hooks)"]
```

`legacy-design.md` is written after `plan.md` but without copying from it: it follows its own
template (two options, three diagrams). `format-comparison.md` records, per item: requirements
one format caught and the other missed, decisions that differ, files/classes one format names
and the other does not, and — after implementation — which document predicted the actual
changes better.

### Install sync flow

```mermaid
flowchart TD
  A["install_dev_config.sh [-y]"] --> D{"speckit-* skill in .claude missing from dev_config,<br/>or .specify/init-options.json version ≠ dev_config/speckit-version?"}
  D -- yes --> E["Warn: run scripts/speckit_sync.sh first; abort"]
  D -- no --> B["For each pair:<br/>dev_config/claude -> .claude<br/>dev_config/vscode -> .vscode"]
  B --> C["rsync -r -l --checksum --delete --dry-run --itemize-changes<br/>(.claude excludes: settings.local.json, worktrees/)"]
  C --> F["Print planned add / update / delete"]
  F --> G{"-y or user confirms?"}
  G -- no --> H["Cancel"]
  G -- yes --> I["rsync -r -l --checksum --delete (same options)"]
  I --> J["chmod hooks; git config hooksPath and --no-ff"]
```

### Class diagram

Not applicable: this branch changes no Dart classes.

### Constitution (draft)

```markdown
# fin_chart Constitution

## Core Principles

### I. Design First
Every change, including bug fixes, starts with `/speckit-specify` on `develop`. `plan.md`
must contain a Design Delta against `specs/architecture.md` and related specs. Implementation
starts only after the design is summarized to and confirmed by the user. When implementation
diverges from the design, update the design first and record why.

### II. Testability First
Code that can be tested takes priority over code that merely runs. Decide how each change is
verified before writing it, write or update the tests first, and structure code so the logic
is testable without the UI or the network.

### III. Never Weaken Checks
Do not delete or skip failing tests, loosen assertions, add `// ignore:`, change
`analysis_options.yaml`, or bypass hooks (`--no-verify`, `-n`) to make checks pass.
Any exception requires the user's explicit approval first.

### IV. Minimal Dependencies
Add a package only with a stated reason (what it solves, why the SDK is not enough),
and prefer official Dart/Flutter packages.

## Development Workflow
- Edit `.dart` files only with the Edit/Write tools (9p mount; analyzer and hooks depend on it).
- Run `scripts/check.sh` at the end of every task phase; on failure read
  `.dev/logs/analyze-latest.log` and `.dev/logs/test-latest.log`, explain the root cause, then fix.
- Stop and report after three failed rounds on the same problem.
- Before merging into `develop`: update `specs/architecture.md` if affected and add a
  `docs/SESSION_LOG.md` note on the branch.
- All repository text is English; conversation with the user is Traditional Chinese.

## Governance
The constitution overrides other guidance; `CLAUDE.md` holds the operational details and
architecture conventions. Amendments are made with `/speckit-constitution` and require user approval.
```

### Template overrides

- `plan-template.md`: the built-in template plus, after the Constitution Check:

  ```markdown
  ## Design Delta
  Compared documents: specs/architecture.md, <related specs/NNN-*, specs/legacy/*>
  | Area | Current design | This plan | Implementation impact |
  | Components / Flows / Classes / Stored data | ... | ... | files/classes added, changed, removed |
  Conflicts with the current design: <none | list + justification>
  architecture.md update required: <yes: sections | no>
  ```

- `tasks-template.md`: the built-in template with these rules added to every phase:
  test tasks precede implementation tasks; the last task of each phase is
  "Run `scripts/check.sh`; fix until zero analyzer issues and all tests pass";
  the final phase includes "Update `specs/architecture.md`" and "Add `docs/SESSION_LOG.md` note".
- `legacy-design-template.md`: English translation of `docs/design/_template.md`.
- `format-comparison-template.md`: sections Requirements, Decisions, Implementation Scope
  (predicted files/classes per format vs. actual), Verdict.

The two overrides are copied from the 1.4.3 built-ins and then extended, so a later Spec Kit
upgrade needs a manual merge of upstream template changes into the overrides (noted in `CLAUDE.md`).

### `CLAUDE.md` changes (rewritten in English)

- Response Language: reply in Traditional Chinese; every file is written in English.
- "Design First" section replaced by the Spec Kit workflow (command table, transition rule,
  `Design Delta`, where artifacts live); principles referenced from the constitution, not repeated.
- Git branches: `NNN-slug` created by `/speckit-specify` from `develop`; `fix/` and `feature/` removed.
- Dev config: skills in `dev_config/claude/skills/`; `install_dev_config.sh` mirrors with deletion;
  `speckit_sync.sh` after `specify` upgrades; overrides need a manual merge after upgrades.
- Architecture, conventions, market data, roadmap: translated; paths `docs/design/` → `specs/`.

### Settings

`dev_config/claude/settings.json` allow list gains the Spec Kit scripts the skills run
(`.specify/scripts/bash/{check-prerequisites,create-new-feature,setup-plan,setup-tasks}.sh`,
`.specify/extensions/git/scripts/bash/create-new-feature-branch.sh`),
`scripts/check_language.sh`, `scripts/speckit_sync.sh`, and the read-only `specify` subcommands
(`check`, `version`, `preset resolve`, `integration status`). `specify` as a whole is not
allowed because `extension add` / `init` download or overwrite files, and
`install_dev_config.sh` is not allowed because it deletes files.
Hooks are unchanged except their messages are translated.

## Impact on Existing Files

| File | Change |
| --- | --- |
| `CLAUDE.md`, `README.md` | Rewritten in English; new workflow and paths |
| `docs/design/*` | Moved to `specs/` (`architecture.md`, `legacy/*`, `README.md`), translated; `_template.md` becomes `legacy-design-template.md` |
| `docs/SESSION_LOG.md` | Translated in full (commit hashes and paths kept, old paths left as historical) |
| `scripts/install_dev_config.sh` | rsync mirror with dry run, preserve list, speckit skill guard; English output |
| `scripts/speckit_sync.sh` | New |
| `scripts/*.sh`, `bootstrap.sh`, `dev_config/claude/hooks/*`, `dev_config/git/hooks/*` | Comments and messages translated; no logic change |
| `dev_config/claude/settings.json` | Allow list additions |
| `.specify/`, `dev_config/claude/skills/`, `.claude/skills/` | New (Spec Kit) |
| `lib/`, `test/` | None in this branch (feature 002) |

No stored app data is affected.

## Test Plan

- `scripts/check.sh` passes (no Dart changes expected; confirms nothing broke).
- `install_dev_config.sh`, in a scratch copy of the repo:
  1. an extra file in `.claude/` and `.vscode/` is listed and then deleted;
  2. `.claude/settings.local.json` and `.claude/worktrees/` survive;
  3. answering "no" changes nothing;
  4. a second run reports no changes (idempotent);
  5. a `speckit-*` skill present only in `.claude/skills/` aborts with the sync hint.
- `speckit_sync.sh`: after a fresh `specify init` in a scratch copy, `dev_config/claude/skills/`
  matches `.claude/skills/speckit-*`, and stale `speckit-*` directories are removed.
- Spec Kit: `specify preset resolve plan-template` (and tasks) resolves to the override;
  `create-new-feature.sh --dry-run` on this repo proposes `002-*`.
- Language: `scripts/check_language.sh` passes on the branch, and fails when a CJK character
  is added to a scanned file (verified once, then reverted).
- Mermaid: diagrams in moved and new documents are checked in the VS Code Mermaid preview
  (no CLI renderer is installed; listed as a manual step).

## Follow-up Features

- `002-english-source-text`: translate Chinese comments and test names in 18 `.dart` files.
  UI strings stay until 003. First feature under the dual-format transition.
- `003-i18n-language-setting`: `flutter_localizations` (Flutter SDK) + `intl` (Dart team) with
  `gen-l10n` ARB files for zh-Hant and en; language stored in `AppState`/`SettingsStore`,
  default zh-Hant, applied inside the app only; selector in the watchlist app bar menu;
  widget tests find elements by `Key` or by localized strings.

### Language check

`scripts/check_language.sh` (run by `scripts/check.sh`) lists tracked text files
(`git grep -I`, binaries skipped) that contain CJK characters and fails if any are found.
Scope by feature:

| Feature | Scanned | Excluded |
| --- | --- | --- |
| 001 (this) | all tracked files | `lib/`, `test/` |
| 002 | adds `lib/`, `test/` | `scripts/language_allowlist.txt` (the allow list file itself); user-visible lines tolerated line by line through it until 003 (changed from "files listed", see Decision Log) |
| 003 | everything | `lib/l10n/*.arb` (localized UI text) |

Files generated and upgraded by the `specify` CLI stay excluded in every feature:
`.specify/scripts/`, `.specify/extensions/`, `.claude/skills/speckit-*`,
`dev_config/claude/skills/speckit-*` (found during implementation:
`.specify/scripts/bash/create-new-feature.sh` contains CJK punctuation to probe the locale).
Project-owned Spec Kit files (`.specify/memory/`, `.specify/templates/overrides/`) are scanned.

The exclusions live in one array at the top of the script, so each feature narrows them.

## Open Items

None.

## Decision Log

- 2026-11-20: Decisions D1–D11 confirmed with the user before writing this document.
- 2026-11-20: D12 — 002 (pure translation) counts toward the three transition features;
  its format comparison may be brief.
- 2026-11-20: D13 — add an automated CJK check to `scripts/check.sh`; the exclusions narrow
  feature by feature until only ARB files remain (see Language check).
- 2026-11-20: the install guard compares `.specify/init-options.json` `speckit_version` with
  `dev_config/speckit-version` (written by `speckit_sync.sh`) and checks for `speckit-*` skills missing
  from `dev_config/`. The Spec Kit manifests were considered but do not list the `git` extension skills.
- 2026-11-20: `bootstrap.sh` installs uv and `specify-cli==<dev_config/speckit-version>` (the CLI
  was installed from PyPI as `specify-cli`); `.gitignore` adds `.claude/worktrees/` and
  `.specify/extensions/.cache/`.
- 2026-11-20: Spec Kit generated files are excluded from the language check permanently, because
  the upstream `create-new-feature.sh` contains CJK punctuation and those files must not be edited
  (upgrades regenerate them).
- 2026-11-20 (feature 002): the planned file-level allow list for UI strings became a line-level allow
  list, `scripts/language_allowlist.txt` (path + trimmed line, stale / malformed / duplicate entries fail),
  because a file-level one would let a new CJK comment pass in any file that contains UI text. See
  `specs/002-english-source-text/research.md` Decision 1.
