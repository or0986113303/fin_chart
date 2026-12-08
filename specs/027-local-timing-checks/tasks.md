---

description: "Task list for 027 timing checks run locally only"
---

# Tasks: Timing Checks Run Locally Only

**Input**: Design documents from `/specs/027-local-timing-checks/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/timing-checks.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (research D6).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- `.dart` files are changed only with the Edit/Write tools; one Edit or Write per Dart file per message (CLAUDE.md
  item 6); the rename of T007 is a `git mv` (no content written by Bash), its doc comment changed with Edit afterwards
- Contract rule ids (T1–T6) refer to [contracts/timing-checks.md](contracts/timing-checks.md)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: none needed.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: none needed: the two user stories touch different files and do not depend on each other.

---

## Phase 3: User Story 1 - Pull requests are not held up by GitHub timing runs (Priority: P1) 🎯 MVP

**Goal**: `test-timing` runs locally only; GitHub's matrix has no `ci/test-timing`; the required checks are unchanged.

**Independent Test**: `scripts/check_items.sh --ci-json` has no `test-timing`; `--required develop` still has
`local/test-timing`; `scripts/test.sh --consistency` passes (contract T1–T4).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T001 [US1] In `test/consistency/check_items_test.dart` add the assertions of research D2 (contract T1, T2): in "the timing tests and web integration are not required on GitHub" `expect(byName['test-timing']!.where, 'local')`; in "--ci-json lists the ci and both items, never ci-pr-develop" `expect(names, isNot(contains('test-timing')))` with a comment naming the owner's decision of 2026-12-08 (027); change or remove no other assertion; run `scripts/test.sh --consistency` and confirm both fail

### Implementation for User Story 1

- [X] T002 [US1] In `scripts/check_items.sh` change data-model.md `CheckItem test-timing.where` from `both` to `local`, every other field of the line and every other line unchanged (research D1)
- [X] T003 [US1] In `README.md` change the check table row of `test-timing` as data-model.md "README check table row" ("Runs on GitHub": no), so the README check table test (contract T4) passes
- [X] T004 [US1] Confirm contract T2 and T3 with commands: before T002 save the output of `scripts/check_items.sh --required develop` and `--required main` to `.dev/027-required-before-<branch>.txt`; after T002 `--ci-json` lists no `test-timing` and both `--required` outputs equal the saved files (`diff`)
- [X] T005 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Story 1 is complete: GitHub stops running the timing tests once merged

---

## Phase 4: User Story 2 - Paint-time cases run alone (Priority: P2)

**Goal**: the six paint-time cases run in the timing run, unchanged, and not in the regular run.

**Independent Test**: the regular run's file list has no `candle_chart_paint_perf_test.dart`; the timing run's has it
and its six tests pass (contract T5, T6).

### Tests for User Story 2

- [X] T006 [US2] Record the selection before the move (contract T5): list the files `scripts/test.sh --no-timing` and `--timing-only` select (the `find` expressions of `scripts/test.sh`) into `.dev/027-selection-before.txt`; `candle_chart_paint_test.dart` is in the regular list

### Implementation for User Story 2

- [X] T007 [US2] `git mv test/widget/candle_chart_paint_test.dart test/widget/candle_chart_paint_perf_test.dart` (research D3, data-model.md "Timing test file"), then with Edit add to its doc comment that it is a timing test run alone by `scripts/test.sh --timing-only` (the Edit also has the post-edit hook analyze the new path); no test, budget or assertion changed; if the Problems panel still shows the old path, ask the owner to run "Dart: Restart Analysis Server" (CLAUDE.md item 6)
- [X] T008 [US2] Repeat T006's listing into `.dev/027-selection-after.txt`: the renamed file is only in the timing list; run `scripts/test.sh --timing-only` and confirm its six tests pass
- [X] T009 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass; the assertion report must list no changed assertion (contract T6)

**Checkpoint**: both user stories complete

---

## Phase 5: Documentation and Handoff

- [X] T010 Update `CLAUDE.md` (test layout: `widget/candle_chart_paint_perf_test.dart`, a timing test), `specs/architecture.md` (Decision Log: 027) and add 027 as Implemented to `specs/README.md`
- [X] T011 Dual design documents: fill `format-comparison.md` (Implementation Scope, Effort, Verdict) and the Decision Log of `legacy-design.md`; set the Status of `spec.md` and `legacy-design.md` to Implemented
- [X] T012 Walk through `specs/027-local-timing-checks/quickstart.md` "Automated validation"
- [X] T013 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T014 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

- US1 (Phase 3) and US2 (Phase 4) are independent (different files); US1 first as the MVP
- T001 before T002 (tests first); T003 after T002 (the README test compares with the list); T004 saves the
  `--required` / `--ci-json` outputs before T002 — run its "before" part first
- T006 before T007 before T008
- Phase 5 after both stories

### Parallel Opportunities

- None worth splitting: each phase is a few small, ordered steps

---

## Implementation Strategy

1. US1 → check → report (GitHub stops the timing job once merged)
2. US2 → check → report
3. Documents and handoff

---

## Notes

- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- The two added assertions strengthen the consistency checks; no assertion is changed or removed (Constitution III)
