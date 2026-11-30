# Implementation Plan: README Says WSL Cannot Use an Android Emulator (documentation fix)

**Branch**: `019-fix-readme-emulator` | **Date**: 2026-11-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/019-fix-readme-emulator/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

README section 3 says WSL cannot use an Android emulator and names a launch configuration that no longer exists;
other sections describe the app before 005–018. README is rewritten where it is outdated (owner's scope answer):
section 3 describes the emulator inside WSL first and the real phone second with the project's scripts and launch
configurations (research D1); sections 1, 2, 4 and 5 are brought up to date (D4, D5). A new test,
`test/tool/readme_test.dart`, checks README's mechanical claims against the launch and task files, the scripts'
usage texts and `MarketSource` (D2, D3), so the next rename fails `scripts/check.sh` instead of leaving README wrong.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`; Markdown for README

**Primary Dependencies**: Flutter SDK (`flutter_test`, `dart:io`, `dart:convert`); no new package

**Storage**: N/A

**Testing**: `flutter test` via `scripts/test.sh` (new `test/tool/readme_test.dart`); `scripts/check.sh`

**Target Platform**: developer machines (WSL + VS Code); the app's platforms are unaffected

**Project Type**: mobile-app (Flutter, single project); this fix touches documentation and one test

**Performance Goals**: N/A (the test reads a handful of small files)

**Constraints**: README stays English (language check); no change to app code, scripts, launch or task settings,
`bootstrap.sh`; CLAUDE.md only gains the test list line

**Scale/Scope**: `README.md` (all five sections), one new test file

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass (spec on `019-fix-readme-emulator`; Design Delta below; confirmation pending before implementation) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); manual checks only supplement | pass: FR-001–FR-007 and SC-001, SC-002 by `readme_test.dart` (R1–R9), FR-008 / SC-005 by `scripts/check.sh` (language check R10); SC-003 / SC-004 (clarity, prose agreement) by the owner's review as a supplement, with their mechanical parts in R2–R9; no new wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass (only a test is added) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A (no new package; a Markdown checker package was rejected, research D2) |

Post-design re-check (after Phase 1): unchanged, all gates pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `CLAUDE.md` ("Common Commands", the VS Code paragraph, "Market
Data", "Roadmap"), `specs/005-live-updates/` (US5 `contracts/emulator-script.md`, `contracts/android-device-script.md`),
`specs/014-integration-tests/` (emulator use), `specs/018-more-market-sources/` (markets), `specs/README.md`

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | README describes the skeleton era: phone-only Android, "fin_chart: Android", Binance only, no live data | README matches `develop` (research D1, D4, D5); a README test joins the `test/tool/` tests that read repository documents | `README.md` changed; `test/tool/readme_test.dart` added |
| Flows | Developer flow for Android: manual `adb pair` / `adb connect`, F5 on a missing configuration | Emulator: `scripts/emulator.sh --dry-run` once, F5 on "fin_chart: Android emulator (debug)"; phone: `scripts/android_device.sh`, F5 on the device configuration (as 005 US5 designed them) | none in code; the scripts and configurations exist |
| Classes | — | No class added; the test imports `MarketSource` read-only | none |
| Stored data | — | — | none |

**Conflicts with the current design**: none. README contradicted CLAUDE.md and 005; this fix removes the
contradiction. The spec's first assumption ("no automated test") conflicted with Constitution II and was amended in
the spec during planning (research D2).

**`specs/architecture.md` update required**: no for the app architecture; the test list in CLAUDE.md "Architecture"
(`test/` → `tool/`) gains "README rules (019)", and `specs/README.md` gains the 019 entry.

## Project Structure

### Documentation (this feature)

```text
specs/019-fix-readme-emulator/
├── plan.md              # This file
├── research.md          # D1-D5
├── data-model.md        # README parts and their sources of truth
├── quickstart.md        # test commands and the owner review
├── contracts/readme.md  # rules R1-R10
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
README.md                       # sections 1-5 updated
test/
└── tool/
    └── readme_test.dart        # new: rules R1-R9
CLAUDE.md                       # Architecture test list: one line for readme_test (019)
specs/README.md                 # index entry for 019
docs/SESSION_LOG.md             # handoff note before the merge
```

**Structure Decision**: one documentation file rewritten and one test added under `test/tool/`, next to the other
tests that check repository documents (`integration_manifest_test.dart`). Test first: `readme_test.dart` is written
against the current README and fails on R1, R4, R6, R7, R8, R9; README is then rewritten until it passes.

## Complexity Tracking

No violations.
