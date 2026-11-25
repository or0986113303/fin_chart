# Implementation Plan: Dart Edit Order Guard and Port Forwarding Cleanup

**Branch**: `010-dart-edit-order-guard` | **Date**: 2026-11-25 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/010-dart-edit-order-guard/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Development tooling only; the app does not change.

- A new `PreToolUse` hook on `Edit|Write` refuses a change of a `.dart` file when an earlier `tool_use` of the same
  assistant message (same `message.id` in the transcript, research D1) changes the same file; stateless, passes on any
  unreadable input (D2, D3).
- The `PostToolUse` analyzer hook passes with additional context instead of blocking when every reported issue is one
  of five "not used yet" warnings (D4, D5); `scripts/check.sh` is unchanged.
- Both decisions live in a new tested program `tool/edit_guard.dart` with thin wrappers (D6).
- `CLAUDE.md` Development Workflow item 6 states the enforced rule.
- `"remote.restoreForwardedPorts": false` in the VS Code workspace settings clears forwarded ports on a window reload
  (D7).

## Technical Context

**Language/Version**: Dart 3 (the `tool/` programs run with `dart`), Bash wrappers; Flutter app unchanged

**Primary Dependencies**: none new (`dart:io`, `dart:convert` only, like `tool/reply_language.dart`)

**Storage**: N/A (the guard keeps no state, FR-003)

**Testing**: `flutter test` via `scripts/test.sh` (`test/tool/edit_guard_test.dart`: unit tests and end-to-end runs of
both wrappers on fake transcripts and recorded analyzer output); `scripts/check.sh`; manual checks in a new session
(quickstart)

**Target Platform**: the development environment (WSL, VS Code Remote - WSL, Claude Code)

**Project Type**: development tooling of the Flutter project

**Performance Goals**: the pre-edit check under 0.5 s per call on a multi-MB transcript (SC-003); the post-edit hook adds
nothing when the analyzer reports no issue and at most 0.5 s when it reports issues (the verdict program)

**Constraints**: hooks never block the session permanently (unreadable input passes); sub-agent calls are out of scope;
hooks load at session start

**Scale/Scope**: new `tool/edit_guard.dart`, `dev_config/claude/hooks/pre_edit_guard.sh`,
`test/tool/edit_guard_test.dart`; changed `dev_config/claude/hooks/post_edit_analyze.sh`,
`dev_config/claude/settings.json`, `dev_config/vscode/settings.json`, `CLAUDE.md`, `specs/architecture.md`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec on `010-dart-edit-order-guard`, Design Delta below; confirmation pending (workflow step 5) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: both decisions are functions of `tool/edit_guard.dart` tested with fake transcripts and recorded analyzer output; wrappers tested end to end; the live hook behaviour and the VS Code setting by hand (quickstart) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass, with a note: the post-edit hook stops blocking on five warning codes, but only between two edits; `scripts/check.sh`, the pre-commit and merge hooks and `analysis_options.yaml` are unchanged, so every such warning still fails the full check. The owner asked for this (2026-11-25) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no package |

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (development checks subgraph), `specs/004-dev-guardrails/`
(post-edit analysis), `specs/006-reply-language-guards/` (PreToolUse hooks, transcript reading)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `post_edit_analyze.sh` blocks on any analyzer issue; `PreToolUse` only for `AskUserQuestion|Bash` (language) | new `PreToolUse` for `Edit|Write` (`pre_edit_guard.sh` → `tool/edit_guard.dart --hook pre-edit`); `post_edit_analyze.sh` asks `tool/edit_guard.dart --analyzer-verdict` when there are issues | new `tool/edit_guard.dart`, `dev_config/claude/hooks/pre_edit_guard.sh`, `test/tool/edit_guard_test.dart`; changed `post_edit_analyze.sh`, `dev_config/claude/settings.json` |
| Flows | Edit → format → analyze → block on issues | Edit → (pre) same-message check → edit → format → analyze → classify → pass / information / block | development-checks part of `architecture.md` |
| Classes | `tool/reply_language.dart`, `tool/transcript.dart` (text and thinking blocks only) | `tool/edit_guard.dart` with its own `tool_use` reader (the 006 reader skips tool calls) | none in `lib/` |
| Stored data | `.dev/hooks/<session>.json` (006) | nothing new | none |
| VS Code | workspace settings without port settings | `remote.restoreForwardedPorts: false` | `dev_config/vscode/settings.json` |

**Conflicts with the current design**: none. The 004 rule "every analyzer warning is reported and fixed at once" is
narrowed for five codes between two edits; the full check keeps the zero-issue rule.

**`specs/architecture.md` update required**: yes: development checks subgraph (new hook and program), Decision Log entry.

## Project Structure

### Documentation (this feature)

```text
specs/010-dart-edit-order-guard/
├── plan.md
├── research.md          # D1–D8
├── data-model.md
├── quickstart.md
├── contracts/edit-guard.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md
└── format-comparison.md
```

### Source Code (repository root)

```text
tool/
└── edit_guard.dart                 # new: --hook pre-edit, --analyzer-verdict <file>

dev_config/claude/hooks/
├── pre_edit_guard.sh               # new wrapper
└── post_edit_analyze.sh            # changed: verdict on issues

dev_config/claude/settings.json     # PreToolUse Edit|Write entry
dev_config/vscode/settings.json     # remote.restoreForwardedPorts: false

test/tool/
└── edit_guard_test.dart            # new

CLAUDE.md                           # Development Workflow item 6, hooks, commands, tree
specs/architecture.md               # development checks, Decision Log
```

**Structure Decision**: same layout as 004 / 006: logic in a `tool/` Dart program, thin Bash wrappers in
`dev_config/claude/hooks/` mirrored to `.claude/hooks/` by `scripts/install_dev_config.sh`.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations.
