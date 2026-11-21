# Implementation Plan: Development Guardrails

**Branch**: `004-dev-guardrails` | **Date**: 2026-11-21 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/004-dev-guardrails/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Three guardrails for the development process; the app does not change.

1. **Reply language (US1)**: a `UserPromptSubmit` hook prints a one-line reminder that Claude Code adds
   to the context of every turn. A `Stop` hook passes the final reply (`last_assistant_message` of the
   hook input) to `tool/reply_language.dart`, which strips code and path-like tokens, then sends the turn
   back with `{"decision": "block", "reason": ...}` when the remaining prose has no Han character and at
   least 30 Latin letters. `stop_hook_active` (the turn is already continuing because of a stop hook)
   always passes, so a turn is sent back at most once; any unreadable input passes.
2. **Assertion change report (US2)**: `tool/assertion_report.dart` compares the working tree with
   `git merge-base HEAD develop` (`git diff -M --unified=0 -- test/`), finds the `expect`-family calls and
   `test` / `testWidgets` declarations of the old file versions with a small Dart-aware scanner, and lists
   every removed line that lies in one of them, as `changed` (its hunk adds lines) or `removed`; in the new
   file versions it also lists added `skip:` arguments of `test` / `testWidgets` / `group` calls as
   `skip added` (research Decision 11, added at plan review).
   `scripts/assertion_report.sh` saves it to `.dev/logs/assertions-latest.log`; `scripts/check.sh` prints
   it and ignores its exit code.
3. **Written conventions (US3)**: `CLAUDE.md` gains the rules for analyzable intermediate edits, the own
   check run of a check task, and the temporary file locations, each with its reason, plus a description of
   the new hooks and the report.

Decisions and alternatives: [research.md](research.md). Entities: [data-model.md](data-model.md).
Interfaces: [contracts/guardrails.md](contracts/guardrails.md). Validation: [quickstart.md](quickstart.md).

## Technical Context

**Language/Version**: Dart 3 (development tools in `tool/`, run with `dart`), Bash (hook and script
wrappers); the Flutter app is unchanged

**Primary Dependencies**: Dart SDK only (`dart:io`, `dart:convert`); `git`; no new packages

**Storage**: N/A (no settings keys); the report is written to `.dev/logs/assertions-latest.log`

**Testing**: `flutter test` via `scripts/test.sh` (`test/tool/`), including end-to-end cases in throwaway git
repositories under the system temporary folder, created and deleted by the tests; `scripts/check.sh`

**Target Platform**: the WSL development environment (Claude Code 2.1.x hooks, Bash, git)

**Project Type**: mobile-app (Flutter, single project); this feature touches only development tooling

**Performance Goals**: the Stop hook finishes in well under 1 s (`dart tool/language_scan.dart` starts in
0.2 s here); the report adds at most 2 s to `scripts/check.sh` (SC-005)

**Constraints**: hooks never block the session on their own failure (missing `dart`, bad input); the report
never changes the result of the full check; every repository file stays English (FR-013)

**Scale/Scope**: 2 Dart tools, 2 test files, 3 shell scripts (2 hooks, 1 report wrapper), `check.sh`,
`dev_config/claude/settings.json`, `CLAUDE.md`, `specs/architecture.md`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `004-dev-guardrails`; Design Delta below is complete; design confirmed by the user before implementation | pass (confirmation pending, step 5 of the workflow) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: the reply decision and the report are pure functions in `tool/` with unit tests; the CLIs are tested end to end in throwaway repositories; the hook wrappers are run by tests with sample input; the `CLAUDE.md` rules are verified by reading (SC-006) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: nothing removed or relaxed; the report adds visibility and never fails the check by design (spec FR-006), so it cannot be used to pass a failing check |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new packages |

Post-design re-check (after Phase 1): unchanged, all gates pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` ("development checks" in the component diagram, Decision
Log), `specs/003-i18n-language-setting/contracts/language-selector.md` (language check contract, unchanged),
`specs/001-spec-kit-integration/design.md` (dev config mirroring and hooks), `CLAUDE.md`

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Development checks: `tool/language_scan.dart` + `scripts/check_language.sh`; Claude hooks: `session_start.sh`, `session_end.py`, `post_edit_analyze.sh` | Adds `tool/reply_language.dart` (Stop hook logic), `tool/assertion_report.dart` (report); hooks `prompt_language_reminder.sh`, `stop_reply_language.sh`; `scripts/assertion_report.sh` | New: `tool/reply_language.dart`, `tool/assertion_report.dart`, `dev_config/claude/hooks/prompt_language_reminder.sh`, `dev_config/claude/hooks/stop_reply_language.sh`, `scripts/assertion_report.sh`, `test/tool/reply_language_test.dart`, `test/tool/assertion_report_test.dart`. Changed: `dev_config/claude/settings.json`, `scripts/check.sh` |
| Flows | `scripts/check.sh`: analyzer → tests → language check → language check tests; pass only if all pass. Turn: prompt → work → end | `check.sh` additionally runs the report last and prints it; the result is still decided by the four checks. Turn: prompt (+ reminder) → work → Stop hook → end, or one send-back → rewrite → end | `scripts/check.sh` (one extra step, exit code ignored, one extra result line) |
| Classes | `CjkKind`, `CjkHit`, `scanCjk()`, `runLanguageScan()` | Adds `ReplyVerdict`, `ReplyReason`, `replyVerdict()`, `replyProse()`, `stopHookOutput()`, `runReplyLanguage()`; `CallRange`, `CallKind`, `TestSourceScan`, `scanTestSource()`, `DiffFile`, `DiffHunk`, `parseUnifiedDiff()`, `ChangeKind`, `AssertionChange`, `findChanges()`, `ReportOutcome` (sealed), `formatReport()`, `runAssertionReport()` | No change to existing classes; `language_scan.dart` is not imported (the reply check counts Han ideographs only, research Decision 3) |
| Stored data | Logs in `.dev/logs/` | Adds `.dev/logs/assertions-latest.log` | Ignored folder; no app settings keys |

**Conflicts with the current design**: none. `specs/001-spec-kit-integration/design.md` describes hooks
installed from `dev_config/claude/` by `scripts/install_dev_config.sh`; the new hooks follow that mechanism.
Spec Kit skills prescribe English hook blocks ("Extension Hooks"); with the Stop hook such a block alone is
sent back once, so the assistant writes Chinese around it (spec edge case), no skill is edited.

**`specs/architecture.md` update required**: yes: "development checks" subgraph of the component diagram
(the two new tools and `scripts/check.sh`), and a Decision Log entry. The app sections are unchanged.

## Project Structure

### Documentation (this feature)

```text
specs/004-dev-guardrails/
├── plan.md              # This file
├── research.md          # Phase 0: decisions 1-11
├── data-model.md        # Phase 1: reply verdict, call ranges, diff, assertion change
├── quickstart.md        # Phase 1: validation scenarios per user story
├── contracts/
│   └── guardrails.md    # hook input/output, CLI interfaces, report format
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # transition feature 3 of 3
└── format-comparison.md # transition feature 3 of 3
```

### Source Code (repository root)

```text
tool/
├── language_scan.dart              # unchanged
├── reply_language.dart             # NEW: reply decision + Stop hook entry point
└── assertion_report.dart           # NEW: call ranges, diff parsing, report CLI

test/tool/
├── language_scan_test.dart         # unchanged
├── reply_language_test.dart        # NEW: sample replies, hook input/output, hook wrappers
└── assertion_report_test.dart      # NEW: scanner, diff parser, end-to-end in throwaway repositories

scripts/
├── check.sh                        # CHANGED: runs the report last, exit code ignored
└── assertion_report.sh             # NEW: wrapper, writes .dev/logs/assertions-latest.log

dev_config/claude/
├── settings.json                   # CHANGED: UserPromptSubmit and Stop hooks
└── hooks/
    ├── prompt_language_reminder.sh # NEW: prints the reminder line
    └── stop_reply_language.sh      # NEW: runs tool/reply_language.dart, always exits 0

CLAUDE.md                           # CHANGED: conventions (US3), hooks, commands, logs, tree
specs/architecture.md               # CHANGED: development checks, Decision Log
specs/README.md                     # CHANGED: status of 004
docs/SESSION_LOG.md                 # CHANGED: handoff note before the merge
```

**Structure Decision**: the logic lives in Dart files under `tool/`, next to `language_scan.dart`, so it is
tested by the existing `flutter test` suite (no new test runner) and checked by the analyzer; the shell
scripts only wire inputs and outputs. `.claude/` is updated by `scripts/install_dev_config.sh` from
`dev_config/claude/` after the change.

## Complexity Tracking

No violations.
