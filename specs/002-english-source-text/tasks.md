---

description: "Task list for 002-english-source-text"
---

# Tasks: English Source Text

**Input**: Design documents from `/specs/002-english-source-text/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/language-check.md, quickstart.md

**Tests**: REQUIRED (Constitution II). US1 and US2 change no behavior: they are verified by the unchanged
117 tests, the analyzer and the baseline comparison of user-visible lines (SC-003). US3 adds logic, so its
guard tests are written first and must fail before the language check is changed.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)
- Translation rules and terminology: research.md Decision 5 ("Translation rules") and Decision 6

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.
- User-visible text (research.md inventory, rows "User-visible text" and "Test assertions") is never
  edited in this feature (FR-004).

---

## Phase 1: Setup (Baseline)

**Purpose**: Record the starting state so SC-002 and SC-003 can be verified at the end

- [X] T001 Save the baseline of user-visible CJK lines to `.dev/002-baseline-ui-lines.txt` (git-ignored): every CJK line in `lib/` and `test/` that is not a comment, not a `test(`/`testWidgets(`/`group(` line and not an `ArgumentError` line, as `path<TAB>trimmed line`, one output line per source line in `git grep` order (duplicates kept); confirm the file has 81 lines and 78 distinct lines (research.md Inventory)
- [X] T002 Run `scripts/check.sh`; confirm zero analyzer issues and `+117: All tests passed!` as the baseline

---

## Phase 2: Foundational

No blocking prerequisites: the three stories touch disjoint concerns (comments; test names and messages;
the check). US3 only depends on US1 and US2 being complete (see Dependencies).

---

## Phase 3: User Story 1 - Read every code comment in English (Priority: P1) 🎯 MVP

**Goal**: Every comment and documentation comment in `lib/` and `test/` is English (FR-001, FR-009)

**Independent Test**: No CJK character remains in any comment line of `lib/` or `test/`; `scripts/check.sh`
passes; the user-visible lines still equal the T001 baseline

### Verification for User Story 1

> No new tests: comments do not change behavior. The checks are the existing suite, the analyzer and T016.

### Implementation for User Story 1

Translate only comment lines; keep code and user-visible strings byte-for-byte. Apply the translation rules
of research.md Decision 5 and the glossary of Decision 6 (period for indicators, interval for the chart timeframe).

- [X] T003 [P] [US1] Translate the comments in `lib/indicators/moving_average.dart` (comments only; the `ArgumentError` messages are T019)
- [X] T004 [P] [US1] Translate the comments in `lib/models/candle.dart`
- [X] T005 [P] [US1] Translate the comments in `lib/models/indicator_config.dart`
- [X] T006 [P] [US1] Translate the comments in `lib/data/market_repository.dart`
- [X] T007 [P] [US1] Translate the comments in `lib/data/binance_repository.dart` (the `MarketDataException` messages are user-visible and stay)
- [X] T008 [P] [US1] Translate the comments in `lib/data/settings_store.dart`
- [X] T009 [P] [US1] Translate the comments in `lib/util/format.dart`
- [X] T010 [P] [US1] Translate the comments in `lib/screens/chart_screen.dart`
- [X] T011 [P] [US1] Translate the comments in `lib/screens/symbol_search_screen.dart`
- [X] T012 [P] [US1] Translate the comments in `lib/screens/watchlist_screen.dart`
- [X] T013 [P] [US1] Translate the comments in `lib/widgets/candle_chart.dart` (15 comment lines; legend strings stay)
- [X] T014 [P] [US1] Translate the comments in `test/indicators/moving_average_test.dart` (comments only; test names are T018)
- [X] T015 [US1] Confirm no comment line in `lib/` or `test/` contains CJK: `git grep -n -P '<CJK pattern of scripts/check_language.sh>' -- lib test` filtered to lines starting with `//`, `///` or `*` returns nothing
- [X] T016 [US1] Regenerate the user-visible line list as in T001 and compare it with `.dev/002-baseline-ui-lines.txt`; they must be identical (SC-003)
- [X] T017 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All comments are English; the app and the tests are unchanged in behavior

---

## Phase 4: User Story 2 - Read test names and developer messages in English (Priority: P2)

**Goal**: Every test and group name is English, and the developer-only `ArgumentError` messages are English (FR-002, FR-003, FR-009)

**Independent Test**: The test report lists 117 tests, all passing, with no CJK in any name; the
`ArgumentError` messages in `lib/indicators/moving_average.dart` are English

### Verification for User Story 2

> No new tests: names and developer messages do not change behavior (the tests assert `throwsArgumentError`,
> not the message text; research.md Inventory). The checks are the suite itself, T022 and T023.

### Implementation for User Story 2

Test names follow the existing English style of the suite (lowercase sentence inside its group). Assertions
that match Chinese user-visible text stay unchanged.

- [X] T018 [P] [US2] Translate the test and group names in `test/indicators/moving_average_test.dart` (10 names)
- [X] T019 [P] [US2] Translate the two `ArgumentError.value(..., 'period', ...)` messages in `lib/indicators/moving_average.dart` to English (for example `must be greater than 0`)
- [X] T020 [P] [US2] Translate the test names in `test/data/binance_repository_test.dart` (7 names)
- [X] T021 [P] [US2] Translate the test names in `test/state/app_state_test.dart` (6 names; the `expect` comparing the CVD weekly label stays)
- [X] T022 [P] [US2] Translate the test names in `test/widget/app_flow_test.dart` (6 names; the 14 `expect` lines matching UI text stay)
- [X] T023 [US2] Run `scripts/test.sh` and confirm `+117: All tests passed!` and that no line of `.dev/logs/test-latest.log` contains CJK (quickstart step 4)
- [X] T024 [US2] Regenerate the user-visible line list as in T001 and compare it with `.dev/002-baseline-ui-lines.txt`; identical (SC-003)
- [X] T025 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Test reports and developer messages are English; only user-visible CJK text remains in `lib/` and `test/`

---

## Phase 5: User Story 3 - The language check guards source and tests (Priority: P3)

**Goal**: `lib/` and `test/` are scanned; only the listed user-visible lines are tolerated; stale and malformed entries fail (FR-005, FR-006, FR-007)

**Independent Test**: `scripts/test_check_language.sh` passes all 11 cases, and `scripts/check_language.sh`
passes on the branch with 81 tolerated lines / 78 entries

### Tests for User Story 3

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T026 [US3] Create `scripts/test_check_language.sh` per research.md Decision 4 and contracts/language-check.md: for each case, build a throwaway git repository with `mktemp -d`, copy `scripts/check_language.sh` and `scripts/_env.sh`, write a `.gitignore` containing `.dev/` (so the check's own log, which holds CJK lines, is never scanned), write the fixture files and an allow list in the format of data-model.md (`Allow list entry.path`, `Allow list entry.content`), run the check and assert its exit code; CJK fixture characters are generated at run time (`python3 -c 'print(chr(0x6e2c))'`) so the script stays English. Cases: (1) clean repository with one tolerated line and its entry → 0; (2) CJK comment added to a file that has a tolerated line → 1 and the line reported; (3) CJK comment in a file without tolerated lines → 1; (4) new CJK string not in the list → 1; (5) tolerated line edited (CJK comment appended) → 1; (6) stale entry (line removed) → 1 and the entry reported; (7) malformed entry without a tab → 1; (8) CJK only in the allow list file itself (an excluded path) → 0; (9) entry whose `Allow list entry.path` is outside `lib/` and `test/` → 1; (10) entry whose `Allow list entry.content` has no CJK character → 1; (11) duplicate entry → 1 (data-model.md Validation). Print one PASS/FAIL line per case and exit non-zero on any failure
- [X] T027 [US3] Run `bash scripts/test_check_language.sh` against the unchanged `scripts/check_language.sh` and confirm the suite fails. Cases 1 and 8 must fail: the old script scans the allow list file and does not read it, so it reports the list's CJK text and exits 1 where 0 is expected. Cases expecting 1 may pass by accident for the same reason; that is expected and not a test defect

### Implementation for User Story 3

- [X] T028 [US3] Change `scripts/check_language.sh` per contracts/language-check.md: remove `lib/` and `test/` from `EXCLUDED` and add `scripts/language_allowlist.txt`; read the allow list (missing file = empty list; skip `#` and blank lines; split each entry at its first tab and validate `Allow list entry.path` and `Allow list entry.content` per data-model.md Validation, reporting malformed entries with their allow-list line number and the broken rule, and duplicate entries with both line numbers); for every CJK line from `git grep`, tolerate it when (path, trimmed content) is an entry, otherwise report it; report entries that matched no line as stale; exit 1 on any report; print the summary with excluded paths, tolerated line count and entry count; write all reports to `.dev/logs/language-latest.log`; update the header comment
- [X] T029 [US3] Run `bash scripts/test_check_language.sh` and confirm all 11 cases pass
- [X] T030 [US3] Create `scripts/language_allowlist.txt` from the CJK lines that remain in `lib/` and `test/` after US1 and US2, in the format of data-model.md (`Allow list entry.path`, `Allow list entry.content`; one entry per distinct pair, sorted by path then first appearance), with a header comment that explains the format, that entries may only be removed, and that feature 003 deletes the file
- [X] T031 [US3] Review every entry of `scripts/language_allowlist.txt` against research.md (inventory rows "User-visible text" and "Test assertions"): each is a widget text, tooltip, hint, display label, on-screen error message or an `expect` matching one; confirm 78 entries covering 81 lines and that the entries equal the de-duplicated baseline (`sort -u .dev/002-baseline-ui-lines.txt`, compared after sorting the entries the same way) (SC-005, FR-007)
- [X] T032 [US3] Change `scripts/check.sh` to run `scripts/test_check_language.sh` after the language check and add the summary line `language-check tests: passed|FAILED` (contracts/language-check.md, Compatibility)
- [X] T033 [US3] Run quickstart.md step 6 (untracked probe file): the check fails with the probe and passes after removing it
- [X] T034 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests, the language check and the language-check tests pass

**Checkpoint**: The guard covers `lib/` and `test/`; the tolerated inventory is explicit and can only shrink

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks)

- [X] T035 `specs/architecture.md`: no change (plan.md Design Delta: no app component, flow, class or stored data change); confirm and note "no change" in the handoff note
- [X] T036 [P] Update `CLAUDE.md`: "Response Language" (language check now scans `lib/` and `test/`; user-visible text tolerated through `scripts/language_allowlist.txt` until 003), "Common Commands" (`scripts/test_check_language.sh`), "Implementation Conventions" (comment language and test names: the "until feature 002" notes become current rules)
- [X] T037 [P] Update `specs/001-spec-kit-integration/design.md`: "Language check" table row 002 becomes "line-level allow list (`scripts/language_allowlist.txt`)" and a decision log entry points to `specs/002-english-source-text/research.md` Decision 1
- [X] T038 [P] Update `specs/README.md`: status of 002 becomes "Implemented"
- [X] T039 Transition period: fill the "Actual" column, the `/speckit-analyze` row of "Effort" and the Verdict in `specs/002-english-source-text/format-comparison.md`
- [X] T040 Run all quickstart.md steps 1–6 and record the results in the handoff note; also time `scripts/check_language.sh` plus `scripts/test_check_language.sh` (`time bash -c '...'`) and confirm they add under 5 seconds to `scripts/check.sh` (plan.md Performance Goals)
- [X] T041 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T042 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until everything passes

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none; must finish first, because T001 captures the baseline before any edit
- **US1 (Phase 3)** and **US2 (Phase 4)**: depend on Setup; independent of each other, except that T003 and T019 edit the same file (`lib/indicators/moving_average.dart`) and T014 and T018 edit the same file (`test/indicators/moving_average_test.dart`), so each pair runs one after the other
- **US3 (Phase 5)**: T026–T029 can start after Setup; T030–T034 require US1 and US2 complete (the allow list is generated from what remains)
- **Documentation and Handoff (Phase 6)**: after US3

### Within Each User Story

- US1, US2: translate, then confirm (T015/T016, T023/T024), then `scripts/check.sh`
- US3: guard tests (T026) → confirm failing (T027) → implementation (T028) → tests pass (T029) → allow list (T030, T031) → `check.sh` integration (T032) → probes and check

### Parallel Opportunities

- T003–T014: twelve different files
- T018, T020–T022: four different test files; T019 is a different file from them
- T036–T038: three different documents

---

## Parallel Example: User Story 1

```bash
# Translate comments in independent files together:
Task: "Translate the comments in lib/models/candle.dart"
Task: "Translate the comments in lib/data/binance_repository.dart"
Task: "Translate the comments in lib/widgets/candle_chart.dart"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1: baseline (T001, T002)
2. Phase 3: comments (T003–T017)
3. **STOP and VALIDATE**: comments English, baseline unchanged, checks pass; report to the user

### Incremental Delivery

1. Setup → baseline recorded
2. US1 → all comments English → report
3. US2 → test names and developer messages English → report
4. US3 → guard active with the allow list → report
5. Documentation and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing (T027 before T028)
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Adding an entry to `scripts/language_allowlist.txt` after T031 requires the user's approval (data-model.md lifecycle, Constitution III)
