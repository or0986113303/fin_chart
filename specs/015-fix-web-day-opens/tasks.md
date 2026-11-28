---

description: "Task list for 015-fix-web-day-opens"
---

# Tasks: Day Opens on the Web with an Unknown Symbol (bug fix)

**Input**: Design documents from `/specs/015-fix-web-day-opens/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/day-opens.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow), one Edit or Write per
  `.dart` file per message (CLAUDE.md item 6)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

No setup tasks: no new package, file or folder (plan.md Technical Context).

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the browser-mode switch that every US1 test constructs (research D2,
[data-model.md](data-model.md) `BinanceRepository.opaqueRejections`)

- [ ] T001 Test in the `fetchDayOpens` group of test/data/binance_repository_test.dart: `BinanceRepository()` under
  `flutter test` (VM) has `opaqueRejections == false`, and `BinanceRepository(opaqueRejections: true)` has `true`
  (FR-004 guard: Android mode is the default off the web); run it and confirm it fails to compile / fails
- [ ] T002 Add the named constructor parameter `bool? opaqueRejections` and the public final field
  `opaqueRejections` (default `kIsWeb`, import `package:flutter/foundation.dart` show `kIsWeb`) with a documentation
  comment to `BinanceRepository` in lib/data/binance_repository.dart (data-model.md `BinanceRepository.opaqueRejections`);
  no behaviour change yet
- [ ] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Changes on the web despite an unknown symbol (Priority: P1) 🎯 MVP

**Goal**: in the browser, a chunk rejected without the cross-origin header no longer hides the day opens of the known
symbols, and a real outage is still a network failure ([contracts/day-opens.md](contracts/day-opens.md))

**Independent Test**: with a `MockClient` that reports every non-200 answer as `ClientException('Failed to fetch')`
and a repository built with `opaqueRejections: true`, the known symbols' opens are delivered and the unknown ones left
out; with the ping failing too, the fetch throws a network error after two requests

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**
> All in the `fetchDayOpens` group of test/data/binance_repository_test.dart, one edit per message, in this order.

- [ ] T004 [US1] Add a browser-like answer helper next to `answer()` (research D4): records every request in
  `requests`, answers `/api/v3/ping` with `{}` (200) or, when `reachable` is false, throws
  `http.ClientException('Failed to fetch')`; answers `ticker/tradingDay` like `answer()` but throws
  `http.ClientException('Failed to fetch')` instead of returning the 400 for a request containing a symbol of `bad`,
  and throws for every `tradingDay` request when `reachable` is false
- [ ] T005 [US1] Tests "browser: one unknown symbol among 10 known ones" (scenario 1, SC-001): 10 of 10 known opens,
  the unknown left out; requests = 1 chunk + 1 ping + 11 single-symbol requests, in that order (contract request
  counts); and "browser: known symbols only" (scenario 4, FR-003, SC-003): 150 known symbols → requests `[100, 50]`
  symbols, no ping request
- [ ] T006 [US1] Test "browser: unreachable service throws a network error after the ping" (scenario 3, FR-002,
  SC-002): `reachable` false → `MarketDataException` with `MarketDataErrorKind.network`; exactly 2 requests (chunk,
  then `/api/v3/ping`); and "browser: every symbol unknown throws" (edge case): reachable, every symbol in `bad` →
  `MarketDataErrorKind.network`
- [ ] T007 [US1] Tests for the remaining edge cases: "browser: unknown symbols in two chunks" (150 symbols, one bad in
  each chunk → 148 opens, exactly one ping, sent after the first chunk); "browser: a successful earlier chunk skips the
  ping" (150 symbols, bad only in the second chunk → no ping request); "browser: a known symbol failing alone is left
  out" (a listed symbol, e.g. one delisted at price 0, in `bad` → left out like an unknown one, the others delivered)
- [ ] T008 [US1] Test "Android mode: a browser-like failure throws without a ping" (scenario 2, FR-004): the
  browser-like helper with a bad symbol and `opaqueRejections: false` → `MarketDataErrorKind.network`, exactly 1
  request; the existing `fetchDayOpens` tests stay unchanged
- [ ] T009 [US1] Run `scripts/test.sh test/data/binance_repository_test.dart` and confirm the T005–T007 tests fail
  before implementing, except two that already pass today and stay as guards: "browser: every symbol unknown throws"
  (T006; today the chunk's network error is rethrown, after the fix the per-symbol path throws) and T008 (today's
  Android behaviour)

### Implementation for User Story 1

- [ ] T010 [US1] Add the private `Future<bool> _reachable()` to `BinanceRepository` in lib/data/binance_repository.dart:
  `GET $baseUrl/api/v3/ping` through `_get()`, true on success, false on a `MarketDataException` (research D1)
- [ ] T011 [US1] Change `fetchDayOpens()` in lib/data/binance_repository.dart per contracts/day-opens.md: a `reached`
  flag set by every successful request (chunk, symbol, ping); a chunk's network error with `opaqueRejections` falls
  back to symbol by symbol when `reached`, or after `_reachable()` returns true, and is rethrown otherwise; with
  `opaqueRejections` a single symbol's network error is left out like a status error (kept as the last error); other
  exceptions are rethrown; update the documentation comment
- [ ] T012 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass; the assertion report lists no changed
  or removed assertion

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T013 [P] Update `specs/architecture.md` as listed in plan.md Design Delta: the day-open sequence note (a ping in
  the browser), the day-opens paragraph (rejections without the cross-origin header, `opaqueRejections`), a 015 entry
  in the "Decision Log"
- [ ] T014 [P] Dual design documents: update `specs/015-fix-web-day-opens/format-comparison.md` with what the
  implementation actually changed (Implementation Scope actual column, Effort, Verdict), and the legacy Decision Log
- [ ] T015 [P] Update `CLAUDE.md`: the `data/binance_repository.dart` line of "Architecture" and the "Market Data"
  day-opens bullet (`GET /api/v3/ping`, the browser case)
- [ ] T016 [P] Add 015 to the index in `specs/README.md`
- [ ] T017 Set the status of `specs/015-fix-web-day-opens/spec.md` to Implemented, and add a `docs/SESSION_LOG.md`
  note (Done / Status / Next) on this branch whose "Next" states explicitly: after this branch is merged into
  `develop`, merge `develop` into `014-integration-tests`, rerun its web integration test "day opens skip an unknown
  symbol and start at 00:00 UTC" in Chrome and record SC-004 in 014's tasks / notes
- [ ] T018 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none
- **Foundational (Phase 2)**: T001 → T002 → T003 - BLOCKS US1 (the tests construct `opaqueRejections`)
- **User Story 1 (Phase 3)**: T004 → T005 → T006 → T007 → T008 → T009 → T010 → T011 → T012 (one test file and one
  source file, edited one message at a time)
- **Documentation and Handoff (Phase 4)**: after T012; T013–T016 in any order, then T017, T018

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- `_reachable()` (T010) before its use in `fetchDayOpens()` (T011): definition first, use in a later message
- Story complete (checks pass) before the documentation phase

### Parallel Opportunities

- T013, T014, T015 and T016 touch different files and can be done together
- No parallel Dart work: every Dart task touches test/data/binance_repository_test.dart or
  lib/data/binance_repository.dart

### Parallel Example: Phase 4

```text
Task: "T013 Update specs/architecture.md"
Task: "T015 Update CLAUDE.md"
Task: "T016 Add 015 to specs/README.md"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 2: Foundational (the switch)
2. Phase 3: User Story 1 (the whole fix)
3. **STOP and VALIDATE**: `scripts/check.sh` passes, report to the user
4. Phase 4: documents and handoff note; merge into `develop` when the owner asks, before `014-integration-tests`

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- SC-004 (014 web integration test in Chrome) cannot run on this branch: `integration_test/` and
  `scripts/integration_test.sh` exist only on `014-integration-tests`; it is verified there after the merge (spec
  Assumptions: 015 is merged first)
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
