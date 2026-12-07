---

description: "Task list for 023 moon phase marks"
---

# Tasks: Moon Phase Marks

**Input**: Design documents from `/specs/023-moon-phase-marks/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/moon-phase-marks.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (research D9).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit or Write per
  Dart file per message, a definition before its use in a later message (CLAUDE.md item 6)
- Contract rule ids (C1–C5, M1–M8, L1–L4, S1–S5) refer to [contracts/moon-phase-marks.md](contracts/moon-phase-marks.md)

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

**Purpose**: The reference table the computation is tested against (no new package, research D1)

- [ ] T001 Copy the recorded USNO table `.dev/023-usno/moon_phases_2009_2040.json` to `test/models/fixtures/moon_phases_2009_2040.json` (the folder is new); check it holds the `source` field and 791 `events` alternating `new` / `full` (research D3)
- [ ] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure phase computation every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T003 Unit tests in `test/models/moon_phase_test.dart` for contract C1–C5: load the fixture of T001 and pair `moonPhaseEvents(DateTime.utc(2009), DateTime.utc(2041))` one to one with it (same count, same phase in order, each moment within 10 minutes, report the largest difference in the failure message); alternation and spacing over 1990–2060 (data-model.md invariants); span bounds `from ≤ time < to`, empty for `to ≤ from`, adjacent spans add up; `moonPhaseIn()` bounds; `deltaTSeconds()` at 2000, 2026, clamping below 2005 and above 2050; `MoonPhaseEvent` equality and UTC times (data-model.md `MoonPhaseEvent.time`)
- [ ] T004 Create `lib/models/moon_phase.dart`: `MoonPhase` (data-model.md `MoonPhase`), `MoonPhaseEvent` (data-model.md `MoonPhaseEvent.phase`, `MoonPhaseEvent.time`: UTC, millisecond resolution), `deltaTSeconds()` (research D2), `moonPhaseMoment(k)` with Meeus chapter 49 (mean phase, the new and full moon periodic terms, `A1`–`A14`; cite the book and chapter in the documentation comment; research D1), `moonPhaseEvents(from, to)` and `moonPhaseIn(start, end)` as in data-model.md "Functions"; pure Dart, `dart:math` only
- [ ] T005 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - See the moon phases on the chart (Priority: P1) 🎯 MVP

**Goal**: With marks on, every new and full moon moment in view has one mark at the bottom of the price pane at its
moment, the empty area included.

**Independent Test**: a `CandleChart(moonPhases: true)` over a known month shows a full moon mark at `xOfTime()` of the
published full moon and a new moon mark at that of the new moon, and no others of those phases (contract M2, M4).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T006 [P] [US1] Widget and painter tests in `test/widget/moon_phase_marks_test.dart` for contract M1–M7: marks off gives no marks and no mark circles on a recording canvas, every other call equal to marks on; marks on: one mark per event of the visible span at `frame.xOfTime(event.time)` and `y = layout.priceBottom − 8`; an event exactly at a candle's start at that slot's left edge; the empty area included, nothing before the first candle, a mark whose centre lies within the radius outside the plot kept (clipped), no marks and the "no data" text without candles; every interval (15m, 1h, 4h, 1d, 1w) at the smallest and largest zoom marks each event once; after a pan, a zoom and a live candle the marks follow the new frame; with a moved price range (022) the marks keep their y and the price range, sub-panes, drawings, alert levels and remembered view equal those with marks off; filled circle for the new moon, stroked circle for the full moon at radius 5, no line, every mark call before the first candle call (recording canvas)
- [ ] T007 [P] [US1] Timing test in `test/widget/moon_phase_perf_test.dart` for contract M8 (research D8): median paint of `CandleChartPainter` on 1 000 daily and on 1 000 weekly candles, all in view, at most 1 ms more with marks on than off

### Implementation for User Story 1

- [ ] T008 [US1] In `lib/widgets/candle_chart.dart` add `moonPhases` to `CandleChartPainter` (data-model.md `CandleChartPainter.moonPhases`, compared in `shouldRepaint`), the constants (data-model.md `CandleChartPainter.moonMarkRadius`, `moonMarkInset`) and `moonMarks(Size)` (data-model.md `CandleChartPainter.moonMarks`, span of research D4)
- [ ] T009 [US1] In `lib/widgets/candle_chart.dart` paint the marks from `moonMarks()` inside the price pane clip after the band fill and before the candles (research D5), in the text colour
- [ ] T010 [US1] In `lib/widgets/candle_chart.dart` add `CandleChart.moonPhases` (data-model.md `CandleChart.moonPhases`, default false) and pass it to the painter in `_CandleChartState._painter()`
- [ ] T011 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Turn the marks on and off (Priority: P1)

**Goal**: One app-wide, stored switch in the indicator sheet that every chart follows at once.

**Independent Test**: turn the switch on in the BTCUSDT chart, open ETHUSDT: marks on; a new `AppState` on the same
preferences: still on; turn it off: every chart as before (contract S1–S3).

### Tests for User Story 2

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T012 [P] [US2] Store tests in `test/data/settings_store_test.dart` for contract S3: `moonPhases` round trip, missing key and a non-bool value read as null
- [ ] T013 [P] [US2] State tests in `test/state/app_state_test.dart` for contract S3–S5: default false, `setMoonPhases()` notifies and writes once on a change and neither on the same value, kept by a reload, untouched by `resetSymbol()` and `makeDefault()`
- [ ] T014 [P] [US2] Text tests in `test/l10n/app_strings_test.dart`: `moonPhasesTitle` and `moonPhasesHint` present and different in both languages
- [ ] T015 [P] [US2] Flow tests in `test/widget/moon_phase_flow_test.dart` for contract S1–S2: `Key('moon-switch')` off by default; from the chart, two taps (`Key('indicators-button')`, then `Key('moon-switch')`; scrolling the sheet is not a tap, SC-002) turn it on; on → the chart's painter has marks at once, off → none; on in one chart → another symbol, another market and another interval have marks; in both languages the switch row shows that language's title (FR-007)

### Implementation for User Story 2

- [ ] T016 [P] [US2] In `lib/data/settings_store.dart` add data-model.md `SettingsStore.loadMoonPhases` and `SettingsStore.saveMoonPhases` (section "Setting `moonPhases`")
- [ ] T017 [US2] In `lib/state/app_state.dart` add data-model.md `AppState.moonPhases` (with the read in `load()`) and `AppState.setMoonPhases` (section "Setting `moonPhases`")
- [ ] T018 [P] [US2] Add data-model.md `AppStrings.moonPhasesTitle` and `AppStrings.moonPhasesHint` (section "Texts") to `lib/l10n/app_strings.dart`, then implement them in `lib/l10n/app_strings_en.dart` and `lib/l10n/app_strings_zh_hant.dart` (Traditional Chinese: the usual term for "moon phases"; hint: the marks show on every chart)
- [ ] T019 [US2] In `lib/widgets/indicator_sheet.dart` add the switch row (`_subChartHeader`, `Key('moon-switch')`, hint `moonPhasesHint`) after the Bollinger Bands section, calling `state.setMoonPhases()` (research D7)
- [ ] T020 [US2] In `lib/screens/chart_screen.dart` pass `moonPhases: widget.state.moonPhases` to `CandleChart` in `_buildChart()`
- [ ] T021 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work together: the user can turn the marks on and see them on every chart

---

## Phase 5: User Story 3 - Read the exact moment of a phase (Priority: P2)

**Goal**: With the crosshair on a candle whose span holds a phase moment, the legend names the phase and its UTC moment.

**Independent Test**: long-press a candle whose span contains a phase moment: `Key('moon-legend')` shows the phase name
and its UTC moment; on another candle, or without the crosshair, nothing (contract L1–L2).

### Tests for User Story 3

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T022 [P] [US3] Format tests in `test/util/format_test.dart`: `formatUtcMoment()` gives `yyyy-MM-dd HH:mm` of the UTC moment, rounds to the nearest minute (also across an hour and a day), converts a local `DateTime`
- [ ] T023 [P] [US3] Frame tests in `test/widget/chart_frame_test.dart`: `slotEnd(i)` is the next candle's start, and the newest candle's start plus `interval`
- [ ] T024 [P] [US3] Text tests in `test/l10n/app_strings_test.dart`: `moonPhaseName()` for both phases and `moonPhaseLegend()` placing the name and moment, in both languages
- [ ] T025 [US3] Flow tests in `test/widget/moon_phase_flow_test.dart` for contract L1–L4: long press on a candle holding an event shows `Key('moon-legend')` with `moonPhaseLegend(moonPhaseName(phase), formatUtcMoment(time))`; none on a candle without an event, without the crosshair or with marks off; an event exactly at a candle's start belongs to that candle; English and Traditional Chinese texts, and the legend in the semantics tree

### Implementation for User Story 3

- [ ] T026 [P] [US3] Add `formatUtcMoment()` to `lib/util/format.dart` (data-model.md "Texts", `formatUtcMoment`)
- [ ] T027 [P] [US3] Add `ChartFrame.slotEnd()` to `lib/widgets/chart_frame.dart` (data-model.md "Chart inputs", `ChartFrame.slotEnd`)
- [ ] T028 [P] [US3] Add data-model.md `AppStrings.moonPhaseName` and `AppStrings.moonPhaseLegend` (section "Texts") to `lib/l10n/app_strings.dart`, then implement them in `lib/l10n/app_strings_en.dart` and `lib/l10n/app_strings_zh_hant.dart` (the usual Traditional Chinese terms for new moon and full moon)
- [ ] T029 [US3] In `lib/widgets/candle_chart.dart` give `_Legend` an optional `MoonPhaseEvent` shown as `Text(..., key: Key('moon-legend'))`, and in `_CandleChartState.build()` pass `moonPhaseIn(candles[i].time, frame.slotEnd(i))` only when `widget.moonPhases` and `_selected` is not null (research D6)
- [ ] T030 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T031 Update `specs/architecture.md` as listed in plan.md Design Delta: Component Diagram, Painting the chart, Changing indicator settings, Class Diagrams, Stored Data (`moonPhases`), Decision Log
- [ ] T032 Dual design documents: update `format-comparison.md` with what the implementation actually changed (Implementation Scope, Effort, Verdict) and the Decision Log of `legacy-design.md`
- [ ] T033 Update `CLAUDE.md` (architecture layout: `models/moon_phase.dart`, the new members; tests; "Wiring indicators into the chart": app-wide marks outside `IndicatorSetup`; roadmap) and set 023 to Implemented in `specs/README.md`
- [ ] T034 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T035 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup (the fixture) - BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Foundational
- **US2 (Phase 4)**: Depends on Foundational; T020 passes the flag that T010 adds, so it follows US1
- **US3 (Phase 5)**: Depends on Foundational and US1 (`CandleChart.moonPhases`); its flow tests turn the marks on through US2's setting
- **Documentation and Handoff (Phase 6)**: Depends on all user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- T008 → T009 → T010 and T029 change the same file (`candle_chart.dart`): one change per message, in order
- An `AppStrings` member (T018, T028) goes into `app_strings.dart` first, the two implementations in a later message
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together

### Parallel Example: User Story 2

```text
T012 test/data/settings_store_test.dart
T013 test/state/app_state_test.dart
T014 test/l10n/app_strings_test.dart
T015 test/widget/moon_phase_flow_test.dart
then T016 settings_store.dart and T018 app_strings*.dart together, T017 after T016
```

### Parallel Example: User Story 3

```text
T022 test/util/format_test.dart, T023 test/widget/chart_frame_test.dart, T024 test/l10n/app_strings_test.dart
then T026 format.dart, T027 chart_frame.dart, T028 app_strings*.dart together, T029 last
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

US1 alone is reachable only through `CandleChart(moonPhases: true)` in tests; US2 is the minimum the user can turn on
(spec: "both stories together are the minimum").

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report (the user-visible MVP)
4. Add User Story 3 → Test independently → report

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
