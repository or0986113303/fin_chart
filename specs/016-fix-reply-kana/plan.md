# Implementation Plan: Reply-Language Hooks Let Japanese and Mostly English Text Through (bug fix)

**Branch**: `016-fix-reply-kana` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/016-fix-reply-kana/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The shared judgement of the reply-language hooks (`replyVerdict()` in `tool/reply_language.dart`) passes any prose
with a Han ideograph. Two new send-back reasons close the gaps: `japanese` for prose with a kana letter (checked
first), and `mostlyEnglish` for prose whose Latin letters reach the guard's minimum, are at least 5 times its Han
ideographs, and include at least 3 English function words. The thresholds come from a calibration on the 15 local
session transcripts (2 211 assistant blocks, 3 240 tool texts): both rules catch every recorded drift (3 Japanese
thinking blocks, 2 mostly English messages) with 0 false send-backs. Every guard uses the verdict already, so the hooks
only gain cause-specific wording; English cases keep their texts exactly. A calibration mode (`--calibrate`) makes the
measurement repeatable and tested (research D8). Research: [research.md](research.md);
rules: [contracts/verdict.md](contracts/verdict.md).

## Technical Context

**Language/Version**: Dart 3 (the `tool/` scripts run with `dart`), see `pubspec.yaml`

**Primary Dependencies**: Dart SDK only (`dart:io`, `dart:convert`); no new package

**Storage**: N/A (hook state format unchanged)

**Testing**: `flutter test` via `scripts/test.sh test/tool`; `scripts/check.sh`

**Target Platform**: the development machine (WSL), Claude Code hooks; not part of the app

**Project Type**: development tooling inside the Flutter project

**Performance Goals**: one verdict stays a single linear pass over the prose (hooks run after every tool)

**Constraints**: no CJK in repository files outside the text resource (samples as escapes); hooks never block the
session; the owner's transcripts are read only for calibration and never copied

**Scale/Scope**: `tool/reply_language.dart` (verdict, reasons, texts, manual output) and its test file; documents

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `016-fix-reply-kana`; Design Delta below is complete; design confirmed by the user before implementation | pass (confirmation pending) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper is listed with its integration group; manual checks only supplement | pass: pure verdict plus the existing end-to-end hook tests (quickstart step 1); SC-006 by tests of every legitimate pattern and the calibration mode `--calibrate` (research D8, unit-tested on fixture transcripts, run on the owner's transcripts after implementation), after `/speckit-analyze` C1; wrappers: no new wrapper (research D7) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing tests unchanged (SC-003), the language check untouched (FR-007); the change makes a check stricter |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A (language-detection packages rejected, research D2) |

Post-design re-check: unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram "development checks": `replyTool`, the hooks;
Decision Log entries of 004 and 006), `specs/004-dev-guardrails/` (research Decisions 3 and 4: Han ranges, 30 letters;
contract), `specs/006-reply-language-guards/` (contract: pre-tool, post-tool, Stop texts and once-only rules),
`CLAUDE.md` (the four-hooks paragraph)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `tool/reply_language.dart` judges prose: English = no Han and at least 30 (10) letters; modes: hooks, `--file` | same component; two more send-back causes; a third mode `--calibrate <transcript>...` (counts and locations only, research D8) | `tool/reply_language.dart` changed |
| Flows | each hook: input → `replyVerdict()` → deny / report / send back once | unchanged; only the verdict and the texts differ | none outside the tool |
| Classes | `ReplyReason` (5 values), `ReplyVerdict` (`hanCount`, `latinCount`) | `ReplyReason.japanese`, `.mostlyEnglish`; `ReplyVerdict.kanaCount`, `.functionWordCount`; constants `kanaRanges`, `englishFunctionWords`, `mostlyEnglishRatio`, `mostlyEnglishMinWords` | enum, class, texts, `runReplyLanguage()` output |
| Stored data | `.dev/hooks/<session_id>.json` | unchanged | none |

**Conflicts with the current design**: none. 004 Decision 3 ("Han ideographs only count as Chinese") is refined, not
reversed: Han ideographs still make prose Chinese unless kana or the mostly-English rule says otherwise.

**`specs/architecture.md` update required**: yes: the `replyTool` node label (Japanese, mostly English) and a 016
entry in the Decision Log. `CLAUDE.md`: the four-hooks paragraph ("English when it has no Han ideograph …") and the
`tool/reply_language.dart` line. `specs/README.md`: index entry for 016.

## Project Structure

### Documentation (this feature)

```text
specs/016-fix-reply-kana/
├── plan.md              # This file
├── research.md          # calibration, D1–D7
├── data-model.md        # enum / class / constants
├── quickstart.md        # verification
├── contracts/
│   └── verdict.md       # rules, texts, manual output
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
tool/
└── reply_language.dart          # verdict reasons, counts, texts, manual output

test/
└── tool/
    └── reply_language_test.dart # new verdict cases and hook cases with escaped samples
```

**Structure Decision**: one tool file and its test file change; documents as listed in the Design Delta.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations.
