# Implementation Plan: Reply-Language Guardrails Beyond the Final Reply, and a Lock File Report

**Branch**: `006-reply-language-guards` | **Date**: 2026-11-23 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/006-reply-language-guards/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Extends the 004 development guardrails so that every text the assistant shows the owner is checked, not
only the final reply, and adds a report of unintended dependency lock changes:

1. **Questions and command descriptions (US1, US4)**: a `PreToolUse` hook on `AskUserQuestion|Bash`
   denies a question whose joined texts, or a command whose description, is English prose (004 judgment;
   minimum 30 letters for questions, 10 for descriptions, from measured data), once per identical input.
2. **Messages between steps (US2)**: a `PostToolUse` hook on all tools reads the transcript incrementally
   (byte offset per session in `.dev/hooks/`) and feeds back English text blocks written since the last
   step; the Stop hook judges every text block of the turn and sends the turn back once, quoting them,
   falling back to the 004 final-reply check when the transcript is unreadable.
3. **Lock file report (US3)**: `tool/lock_report.dart` compares `pubspec.lock` with `HEAD` by package
   version and says whether `pubspec.yaml` changed; `scripts/check.sh` prints it as a report-only line.
4. **Visible thinking**: the transcript holds thinking text for 43 of 232 blocks; the per-step check also
   reports readable English thinking (owner decision, research Decision 7, spec FR-008), never stopping a
   step or sending a turn back; `CLAUDE.md` states the rule for the rest (best effort).

## Technical Context

**Language/Version**: Dart 3 (development tools in `tool/`, run by `dart`), bash (hook wrappers, scripts)

**Primary Dependencies**: none new: `dart:convert` and `dart:io` only. The once-only hash is a 64-bit
FNV-1a over the canonical JSON of the tool input, written in `tool/` (the SDK has no SHA-1 without
`package:crypto`; Constitution IV)

**Storage**: `.dev/hooks/<session_id>.json` (git-ignored); no app storage

**Testing**: `flutter test` via `scripts/test.sh` (`test/tool/`), throwaway git repositories for the lock
report as in 004; `scripts/check.sh`

**Target Platform**: the WSL development environment (Claude Code 2.1.330, VS Code); the app is unchanged

**Project Type**: development tooling inside the Flutter project

**Performance Goals**: each hook run ≤ 0.5 s on a long session (measured `dart` start 0.18–0.20 s; the
per-step check reads only new transcript bytes)

**Constraints**: hooks never block the session permanently (once-only, pass on errors); no real session
data in test fixtures; hook feedback texts in English (read by the assistant)

**Scale/Scope**: 3 hook entry points (one new `PreToolUse`, one new `PostToolUse`, the extended `Stop`),
2 new Dart files in `tool/`, 1 new script, `scripts/check.sh`, `dev_config/claude/settings.json`,
`CLAUDE.md`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `006-reply-language-guards`; Design Delta below is complete; design confirmed by the user before implementation | pass: design summarized to the owner on 2026-11-23 (six points: pre-step deny for questions and descriptions, per-step transcript report incl. thinking, Stop over the turn with fallback, lock report, Dart in `tool/` without new packages, probe first); research Decision 7 decided by the owner; the owner confirmed by starting `/speckit-tasks` without changes |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: all logic in pure Dart functions over strings / files, tested with synthetic transcripts and throwaway repositories; the hook mechanism itself is probed once (quickstart section 3) and checked by hand (section 2) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: 004 tests keep their assertions (the Stop hook keeps the 004 behavior as fallback and for a final-reply-only failure); new checks are added; the lock report never changes the check result |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package (no `package:yaml`, no `package:crypto`) |

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (development checks subgraph, decision log),
`specs/004-dev-guardrails/` (spec, contract `guardrails.md`, data model), `CLAUDE.md` ("Development
Workflow" hooks paragraph, "Response Language", "Common Commands", logs list)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Hooks: `UserPromptSubmit` reminder, `Stop` final-reply check, `PostToolUse` analyzer for `Edit|Write`; `scripts/check.sh` ends with the assertion report | + `PreToolUse` language check (`AskUserQuestion|Bash`), + `PostToolUse` language check (all tools); `Stop` judges the whole turn; `scripts/check.sh` ends with assertion and lock reports | add `dev_config/claude/hooks/pre_tool_language.sh`, `post_tool_language.sh`, `tool/transcript.dart`, `tool/lock_report.dart`, `scripts/lock_report.sh`; change `tool/reply_language.dart`, `dev_config/claude/settings.json`, `scripts/check.sh` |
| Flows | Stop: `last_assistant_message` → verdict → block once | Pre-tool deny once; per-step incremental transcript judgment; Stop over the turn with fallback (flow diagrams in data-model.md) | architecture.md development checks subgraph gains the three hook paths and the lock report |
| Classes | `ReplyVerdict`, `replyVerdict()`, `hookVerdict()`, `stopHookOutput()` | `replyVerdict(text, {minLatin})`; new `AssistantBlock`, `TranscriptChunk`, `readTranscript()`, `currentTurnTexts()`, pre-tool / post-tool output functions, hook state; `LockChange`, `lockVersions()`, `lockChanges()`, `runLockReport()` | as listed in data-model.md |
| Stored data | none for hooks | `.dev/hooks/<session_id>.json` (offset, denied hashes) | git-ignored; `.dev/logs/lock-latest.log` |

**Conflicts with the current design**:

- 004 contract: "Messages between tool calls and sub-agent reports are covered only by the reminder"
  (`CLAUDE.md`): messages between tool calls become checked; sub-agent reports stay unchecked (spec FR-007).
  `CLAUDE.md` is updated.
- Spec FR-008 assumed thinking cannot be checked; research Decision 7 showed it partly can; the owner adopted
  the report on 2026-11-23 and the spec was updated.

**`specs/architecture.md` update required**: yes: development checks subgraph (pre-tool, per-step, Stop
over the turn, lock report), decision log.

## Project Structure

### Documentation (this feature)

```text
specs/006-reply-language-guards/
├── spec.md
├── plan.md              # This file
├── research.md          # Decisions 1–9
├── data-model.md        # judgment, transcript, hook state, flows, lock report
├── quickstart.md        # automated and manual validation, the hook probe
├── contracts/guardrails.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Transition period (owner kept both formats)
└── format-comparison.md # Transition period
```

### Source Code (repository root)

```text
tool/
├── reply_language.dart   # + --hook pre-tool / post-tool, Stop over the turn, --min
├── transcript.dart       # new: transcript reading, current turn
└── lock_report.dart      # new: lock file report
dev_config/claude/
├── settings.json         # + PreToolUse, + second PostToolUse entry
└── hooks/
    ├── pre_tool_language.sh    # new
    ├── post_tool_language.sh   # new
    └── stop_reply_language.sh  # unchanged
scripts/
├── lock_report.sh        # new
└── check.sh              # + lock report line
test/tool/
├── reply_language_test.dart    # extended
├── transcript_test.dart        # new
└── lock_report_test.dart       # new
CLAUDE.md                 # hooks paragraph, Response Language (thinking rule), commands, logs
```

**Structure Decision**: the 004 layout: logic in `tool/` as testable Dart, thin bash wrappers installed
from `dev_config/claude/hooks/` into `.claude/hooks/` by `scripts/install_dev_config.sh`.

## Complexity Tracking

No constitution violations.
