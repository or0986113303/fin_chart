---

description: "Task list for 025 vertical date lines"
---

# Tasks: Vertical Date Lines

**Input**: Design documents from `/specs/025-vertical-date-lines/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/date-lines.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (research D7).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit or Write per
  Dart file per message, a definition before its use in a later message (CLAUDE.md item 6)
- Contract rule ids (D1–D5, P1–P6, S1–S6, M1) refer to [contracts/date-lines.md](contracts/date-lines.md)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: none needed: no new package (research D8), no fixture (the period starts are checked against calendar
rules, contract D2). The phases start with the foundational model. A phase without tasks has no closing
`scripts/check.sh` run; the Phase Rules apply from Phase 2 on.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure period computation every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T001 Unit tests in `test/models/date_period_test.dart` for contract D1–D5: `datePeriodFor()` of 15m, 1h, 4h, 1d, 1w and of the band edges (exactly 1 hour → day, just above → week, exactly 1 day → month, exactly 1 week → year); `periodStarts()` over 2009–2040 for each `DatePeriod` value: every start at 00:00:00.000 UTC, days 24 h apart, weeks on Mondays 7 days apart, months on the 1st 28–31 days apart with January after December, years on January 1st 365 / 366 days apart with the leap years listed in D2; bounds (a start at `from` included, at `to` excluded, `to ≤ from` empty, adjacent spans add up, a span inside one period empty); local-time arguments give the UTC results of their moments; two calls with equal arguments give equal lists
- [ ] T002 Create `lib/models/date_period.dart`: data-model.md `DatePeriod` (values `day`, `week`, `month`, `year`), `datePeriodFor` and `periodStarts` as in data-model.md "Functions" (first start by truncation, the next ones by calendar arithmetic, research D1); pure Dart, no imports beyond `dart:core`
- [ ] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - See where each period begins (Priority: P1) 🎯 MVP

**Goal**: With the lines on, every period start in view has one faint dashed line through every pane at its moment,
the empty area included, behind everything else.

**Independent Test**: a `CandleChart(showDateLines: true)` with two sub-panes over hourly candles shows a line at every
00:00 UTC in view at `xOfTime()`, from the top of the price pane to the bottom of the last sub-pane, painted before the
candles (contract P2, P5).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T004 [P] [US1] Geometry tests in `test/widget/date_lines_test.dart` for contract P1–P3: off gives an empty `dateLines()` and no date line points on a recording canvas, every other call equal to on (P1); on: for 15m, 1h, 4h, 1d and 1w at the smallest and largest zoom the entries equal `periodStarts(max(candles.first.time, frame.timeAt(0)), frame.timeAt(frame.chartWidth) + 1 ms, datePeriodFor(interval))` with `x = frame.xOfTime(time)` (P2); January 1st inside a weekly candle between that candle's slot edges; starts in the empty area included, none before the first candle, a start at either plot edge included (P3)
- [ ] T005 [US1] Following and painting tests in the same `test/widget/date_lines_test.dart` for contract P4–P6 (after T004: same file): after a pan, a zoom and a live candle the entries follow the new frame (P4); the date line points are one `drawRawPoints` call with `PointMode.lines`, the first call after the grid lines, the price axis labels drawn with them and the pane separators, so it precedes every later band, moon mark, candle, overlay, drawing, selection handle, sub-pane value and axis label, crosshair, last price label and time label call (recording canvas with moon marks, drawings, a selection, the crosshair and two sub-panes), each line at its `x` clamped to `0 … chartWidth` (a start a fraction of a pixel past the right edge drawn at `chartWidth`), spanning `0 … plotHeight` with zero, one and three sub-panes in any order, dashes of `dateLineDash` / `dateLineGap`, stroke `dateLineWidth`, colour `dateLineColor`, and no text drawn for them (P5); with a moved price range, moon marks on, drawings and a selection the lines are unchanged and the price range, sub-pane ranges, drawings, alert levels, crosshair values and remembered view equal those with the lines off, and `ChartFrame.hitDrawing()`, `indexAt()`, `priceAt()` and `timeAt()` give equal results at the same points; no candles: no lines (P6)
- [ ] T006 [P] [US1] Timing test in `test/widget/date_lines_perf_test.dart` for contract M1 (research D5): median paint of `CandleChartPainter` with two sub-panes on 1 000 candles of each of 15m, 1h, 4h, 1d and 1w, all in view, at most 1 ms more with the lines on than off (101 runs after a warm-up, as `moon_phase_perf_test.dart`)

### Implementation for User Story 1

- [ ] T007 [US1] In `lib/widgets/candle_chart.dart` add to `CandleChartPainter` data-model.md `CandleChartPainter.showDateLines` (compared in `shouldRepaint`), the constants data-model.md `CandleChartPainter.dateLineDash`, `CandleChartPainter.dateLineGap`, `CandleChartPainter.dateLineWidth`, the getter data-model.md `CandleChartPainter.dateLineColor` and the method data-model.md `CandleChartPainter.dateLines` (span and bounds of research D2)
- [ ] T008 [US1] In `lib/widgets/candle_chart.dart` paint the lines from `dateLines()` in `paint()` after the grid and the pane separators and before the price pane's clip: each line's `x` clamped to `0 … chartWidth`, all dashes of all lines in one `canvas.drawRawPoints(PointMode.lines, …)` (research D3)
- [ ] T009 [US1] In `lib/widgets/candle_chart.dart` add data-model.md `CandleChart.showDateLines` (default false) and pass it to the painter in `_CandleChartState._painter()`
- [ ] T010 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Turn date lines on or off (Priority: P2)

**Goal**: One app-wide, stored switch in the indicator sheet that every chart follows at once.

**Independent Test**: turn the switch on in the BTCUSDT chart, open ETHUSDT and a chart of another market: lines on; a
new `AppState` on the same preferences: still on; turn it off: every chart as before (contract S1–S3).

### Tests for User Story 2

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T011 [P] [US2] Store tests in `test/data/settings_store_test.dart` for contract S3: `dateLines` round trip, missing key and a non-bool value read as null
- [ ] T012 [P] [US2] State tests in `test/state/app_state_test.dart` for contract S3–S5: default false, `setDateLines()` notifies and writes once on a change and neither on the same value, kept by a reload, untouched by `resetSymbol()`, `makeDefault()` and `setMoonPhases()`
- [ ] T013 [P] [US2] Text tests in `test/l10n/app_strings_test.dart` (supplements contract S6): `dateLinesTitle` and `dateLinesHint` present and different in both languages
- [ ] T014 [P] [US2] Flow tests in `test/widget/date_lines_flow_test.dart` for contract S1, S2, S6 and the interval switch of P4: `Key('date-lines-switch')` off by default and placed after `Key('moon-switch')`; from the chart, two taps (`Key('indicators-button')`, then `Key('date-lines-switch')`; scrolling the sheet is not a tap, SC-002) turn it on; on → the chart's painter has date lines at once, off → none; with the lines on, tapping a horizontal line selects it and a horizontal drag pans the chart as with them off (FR-006 gestures); on in one chart → another symbol, another market and another interval have them; switching 1h → 1d while the new candles are held back by a gate: the painter's entries follow P2 with the 1d interval over the 1h candles shown, and after the gate opens they are those of the daily candles; in both languages the switch row shows that language's title and hint (FR-007)

### Implementation for User Story 2

- [ ] T015 [P] [US2] In `lib/data/settings_store.dart` add data-model.md `SettingsStore.loadDateLines` and `SettingsStore.saveDateLines` (section "Setting `dateLines`")
- [ ] T016 [US2] In `lib/state/app_state.dart` add data-model.md `AppState.dateLines` (with the read in `load()`) and `AppState.setDateLines` (section "Setting `dateLines`")
- [ ] T017 [P] [US2] Add data-model.md `AppStrings.dateLinesTitle` and `AppStrings.dateLinesHint` (section "Texts") to `lib/l10n/app_strings.dart`, then implement them in `lib/l10n/app_strings_en.dart` and `lib/l10n/app_strings_zh_hant.dart` (Traditional Chinese: a short usual term for date separators; hint: by interval, on every chart; research D6)
- [ ] T018 [US2] In `lib/widgets/indicator_sheet.dart` add the switch row (`Key('date-lines-switch')`, title `dateLinesTitle`, hint `dateLinesHint`) right after the moon phase switch row, calling `state.setDateLines()` (research D4)
- [ ] T019 [US2] In `lib/screens/chart_screen.dart` pass `showDateLines: widget.state.dateLines` to `CandleChart` in `_buildChart()`
- [ ] T020 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work together: the user can turn the lines on and see them on every chart

---

## Phase 5: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T021 Update `specs/architecture.md` as listed in plan.md Design Delta: Component Diagram, Painting the chart, Changing indicator settings, Class Diagrams, Stored Data (`dateLines`), Decision Log
- [ ] T022 Dual design documents: update `format-comparison.md` with what the implementation actually changed (Implementation Scope, Effort, Verdict) and the Decision Log of `legacy-design.md`; set the Status of `spec.md` and `legacy-design.md` to Implemented
- [ ] T023 Update `CLAUDE.md` (architecture layout: `models/date_period.dart`, the new members; tests; "Wiring indicators into the chart": the second app-wide overlay, painted before the pane clips; roadmap), `README.md` (feature list) and add 025 as Implemented to `specs/README.md`
- [ ] T024 Walk through `specs/025-vertical-date-lines/quickstart.md` "Automated validation"
- [ ] T025 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T026 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none
- **Foundational (Phase 2)**: no dependencies - BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Foundational
- **US2 (Phase 4)**: Depends on Foundational; T019 passes the flag that T009 adds, so it follows US1
- **Documentation and Handoff (Phase 5)**: Depends on all user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- T004 → T005 change the same test file: one change per message, in order
- T007 → T008 → T009 change the same file (`candle_chart.dart`): one change per message, in order
- An `AppStrings` member (T017) goes into `app_strings.dart` first, the two implementations in a later message
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together

### Parallel Example: User Story 1

```text
T004 then T005 test/widget/date_lines_test.dart, T006 test/widget/date_lines_perf_test.dart
then T007 → T008 → T009 in candle_chart.dart
```

### Parallel Example: User Story 2

```text
T011 test/data/settings_store_test.dart
T012 test/state/app_state_test.dart
T013 test/l10n/app_strings_test.dart
T014 test/widget/date_lines_flow_test.dart
then T015 settings_store.dart and T017 app_strings*.dart together, T016 after T015, T018 and T019 last
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 2: Foundational
2. Complete Phase 3: User Story 1
3. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

US1 alone is reachable only through `CandleChart(showDateLines: true)` in tests; US2 is the minimum the user can turn
on.

### Incremental Delivery

1. Complete Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report (the user-visible MVP)

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
