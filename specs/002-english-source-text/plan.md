# Implementation Plan: English Source Text

**Branch**: `002-english-source-text` | **Date**: 2026-11-20 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/002-english-source-text/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Translate the 75 CJK lines of comments, test names and developer-only messages in `lib/` and `test/`
to English without touching the 81 lines of user-visible text, then bring `lib/` and `test/` into the
language check. The remaining user-visible text is tolerated through a line-level allow list
(`scripts/language_allowlist.txt`: path + exact trimmed line) that fails on unlisted CJK lines, on
edited tolerated lines and on stale entries, so it can only shrink until feature 003 removes it.
A new script, `scripts/test_check_language.sh`, tests the guard in throwaway repositories and runs
as part of `scripts/check.sh`.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable) for the translated sources; Bash for the language check

**Primary Dependencies**: none new (bash, git, mktemp, python3 already used by the hooks)

**Storage**: N/A for the app; the allow list is a text file in `scripts/`

**Testing**: `flutter test` via `scripts/test.sh` (117 tests, names translated); new `scripts/test_check_language.sh`; `scripts/check.sh`

**Target Platform**: Android and Web (no runtime change)

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: language check plus its tests add under 5 seconds to `scripts/check.sh`

**Constraints**: `.dart` files change only through Edit/Write; user-visible strings must stay byte-for-byte identical (SC-003)

**Scale/Scope**: 18 files with CJK (14 in `lib/`, 4 in `test/`); 75 lines translated, 81 lines allow-listed as 78 entries

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `002-english-source-text`; Design Delta below is complete; design confirmed by the user before implementation | pass (design confirmed by the user on 2026-11-20, together with the `/speckit-analyze` remediation) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: translations verified by the unchanged 117 tests and the analyzer; the new guard logic gets `scripts/test_check_language.sh` (research Decision 4) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: the scan scope grows (`lib/`, `test/` added); the only new exclusion is the allow list file itself, and the allow list fails on stale entries; no assertion changes (user-visible text unchanged); test names change wording only, not behavior |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no packages |

Post-design re-check (after Phase 1): unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/001-spec-kit-integration/design.md`
("Language check"), `CLAUDE.md` ("Response Language", "Implementation Conventions")

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | App: unchanged. Tooling: `check_language.sh` excludes `lib/`, `test/` and Spec Kit generated paths | App: unchanged. Tooling: `lib/`, `test/` scanned; allow list file; guard tests | Changed: `scripts/check_language.sh`, `scripts/check.sh`. Added: `scripts/language_allowlist.txt`, `scripts/test_check_language.sh` |
| Flows | `check.sh` → analyze → test → language | `check.sh` → analyze → test → language (with allow list) → language-check tests | `scripts/check.sh` summary gains one line; pre-commit hook unchanged (it calls `check.sh`) |
| Classes | — | No class, member or signature changes | Comments and two `ArgumentError` messages in `lib/indicators/moving_average.dart`; comments in 10 other `lib/` files; test names in 4 test files |
| Stored data | — | None | None |

**Conflicts with the current design**: one, with `specs/001-spec-kit-integration/design.md`
("Language check" table, row 002), which planned a *file-level* allow list for UI strings. This plan
uses a *line-level* allow list because a file-level one cannot satisfy FR-006 (a CJK comment added to a
file with UI text would pass); see research Decision 1. The 001 design gets a decision log entry
pointing here.

**`specs/architecture.md` update required**: no (no app component, flow, class or stored data changes;
the document does not describe the tooling).

## Project Structure

### Documentation (this feature)

```text
specs/002-english-source-text/
├── spec.md
├── plan.md                   # this file
├── research.md               # inventory and decisions
├── data-model.md             # allow list entry
├── quickstart.md             # validation guide
├── contracts/
│   └── language-check.md     # interface of scripts/check_language.sh
├── checklists/
│   └── requirements.md
├── tasks.md                  # /speckit-tasks
├── legacy-design.md          # transition period
└── format-comparison.md      # transition period
```

### Source Code (repository root)

```text
lib/
├── data/            binance_repository.dart, market_repository.dart, settings_store.dart   (comments)
├── indicators/      moving_average.dart                                                    (comments, ArgumentError messages)
├── models/          candle.dart, indicator_config.dart                                     (comments)
├── screens/         chart_screen.dart, symbol_search_screen.dart, watchlist_screen.dart    (comments)
├── util/            format.dart                                                            (comments)
└── widgets/         candle_chart.dart                                                      (comments)

test/
├── data/            binance_repository_test.dart                                           (test names)
├── indicators/      moving_average_test.dart                                               (test names, comments)
├── state/           app_state_test.dart                                                    (test names)
└── widget/          app_flow_test.dart                                                     (test names)

scripts/
├── check_language.sh          changed: scan lib/ and test/, allow list, stale entries
├── language_allowlist.txt     new: 78 entries covering the 81 tolerated user-visible lines
├── test_check_language.sh     new: guard tests in throwaway repositories
└── check.sh                   changed: runs the guard tests

CLAUDE.md                      changed: language check scope ("Response Language", conventions)
specs/001-spec-kit-integration/design.md   changed: decision log entry (line-level allow list)
specs/README.md                changed: status of 002
```

Files with only user-visible CJK text (`lib/models/cvd_config.dart`, `lib/models/pane_order.dart`,
`lib/widgets/indicator_sheet.dart`) change only through allow list entries, not in source.

**Structure Decision**: no new Dart files; the tooling stays in `scripts/` next to the existing checks.
Fixtures with CJK characters in `test_check_language.sh` are generated at run time
(`python3 -c 'print(chr(0x6e2c))'`), so the script itself stays English and passes the check it tests.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations.
