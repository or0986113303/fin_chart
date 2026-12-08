---

description: "Task list for 026 vertical line drawing tool"
---

# Tasks: Vertical Line Drawing Tool

**Input**: Design documents from `/specs/026-vertical-line-tool/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/vertical-line.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (research D10).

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
- Contract rule ids (V1–V3, G1–G3, P1–P6, F1–F9, M1) refer to [contracts/vertical-line.md](contracts/vertical-line.md)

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

**Purpose**: none needed: no new package, asset or fixture (research D6, D10). A phase without tasks has no closing
`scripts/check.sh` run; the Phase Rules apply from Phase 2 on.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The new drawing kind and the geometry every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T001 [P] Model tests in `test/models/drawing_test.dart` for contract V1–V3: `VerticalLine` JSON round trip with and without a style (stored form `{"id","type":"vline","t"}`, `"style"` only when not the default), the time UTC to the millisecond also for a local-time argument; an entry with `t` missing or not an integer skipped by `Drawing.fromJson()`, an unreadable style taking the default, an `alert` member ignored; `kind` `vline`, `alert` null, `isValid` true, `moveBy(dt, dp)` changing only the time by `dt`, `withStyle` / `withId` changing only that field, `DrawingStyle.defaultFor(DrawingKind.vline)` equal to `DrawingStyle.lineDefault`; `nextDrawingId()` counts vertical lines
- [ ] T002 [P] Geometry tests in `test/widget/chart_frame_test.dart` for contract G1–G3: `slotStartAt(x)` at a candle's left edge, inside it and at its right edge minus a pixel, left of the first candle (one and three slots), right of the newest (one and three slots), on daily and hourly candles; `inPlot()` at the plot corners and just outside; `hitDrawing()` hits a vertical line within 12 px of its x in the price pane and in a sub-pane, misses at 13 px and outside the plot, misses a horizontal line, trend line, Fibonacci retracement and note in a sub-pane (unchanged rule), and returns the vertical line where it crosses a trend line drawn later; two vertical lines at the same moment: the later one
- [ ] T003 Add to `lib/models/drawing.dart` data-model.md `DrawingKind` value `vline` and `DrawingStyle.defaultFor` for it, then (later message) the class data-model.md `VerticalLine` with `VerticalLine.id`, `VerticalLine.time`, `VerticalLine.style` and its members, and the `'vline'` case of `Drawing.fromJson()` (research D1)
- [ ] T004 Add to `lib/widgets/chart_frame.dart` data-model.md `ChartFrame.slotStartAt` and `ChartFrame.inPlot`, and the vertical line rules of data-model.md `hitDrawing` (research D2, D5)
- [ ] T005 Complete the sealed `switch`es over drawings in `lib/widgets/candle_chart.dart` that the analyzer lists after T003: `_paintDrawing` skips a `VerticalLine` (it gets its own pass in T011), `_movedTo` moves it with `line.moveBy(dt, 0)`; and any other exhaustive switch the analyzer names. The unsnapped move is a stand-in forced by the sealed class, untested on purpose: T015's tests and T018 replace it
- [ ] T006 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Place a vertical line at a moment (Priority: P1) 🎯 MVP

**Goal**: Two taps place a line at the candle start under the finger, drawn through every pane above the pane contents,
kept per listing on every interval and after a restart.

**Independent Test**: on BTCUSDT `1h`, tap `tool-vline` and a candle; a line stands at that candle's start through the
price pane and the sub-panes; on `1d` inside the daily candle; after a restart still there; not on ETHUSDT (contract F1,
F3, P1).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T007 [P] [US1] Painting tests in `test/widget/vertical_line_test.dart` for contract P1, P3, P5 and the geometry of P6: `verticalLines(size)` holds each line whose x lies within the plot ± its stroke width at `xOfTime(time)` in drawing order, and no other; on 15m, 1h, 4h, 1d and 1w at the smallest and largest zoom each entry's x equals `xOfTime(time)`; on a recording canvas each line is one `drawLine` from y 0 to `plotHeight` with zero, one and three sub-panes in any order, in `strokeOf()`'s colour and width, after the last sub-pane call and before the last price label, so after the candles, overlays, other drawings and sub-pane values (the 025 date line call earlier), solid; a line placed on `1h` viewed on `1d` lies inside the daily candle where its moment falls; a line before the first candle is drawn when that area is in view, one outside the visible span is not; with lines the price range, sub-pane layout, other drawings' y, alert levels and the crosshair values equal those without
- [ ] T008 [P] [US1] Flow tests in `test/widget/vertical_line_flow_test.dart` for contract F1, F2, F3, F7, F8 and the following of P6: `Key('tool-vline')` right after `Key('tool-text')`; two taps place a line at the start of the candle under the tap and release the tool; after a pan, a wheel zoom and a live candle the line's x equals `xOfTime(time)` of the new frame; taps right of the newest and left of the first candle place it on the extrapolated slot start; a tap in a sub-pane with the tool places nothing; the line on every interval of the listing, after a restart (new `AppState` on the same preferences), not on another symbol nor on the same pair of another market; the tooltip in both languages; at a 360 px wide screen with a horizontal line selected and with a note selected the drawing row has no overflow
- [ ] T009 [P] [US1] Text test in `test/l10n/app_strings_test.dart`: `toolVerticalLine` present and different in both languages

### Implementation for User Story 1

- [ ] T010 [US1] In `lib/widgets/candle_chart.dart` add data-model.md `DrawingTool.vline` and its `_onTap` case: in the price pane `onPlace(VerticalLine(time: f.slotStartAt(p.dx)))` (research D6)
- [ ] T011 [US1] In `lib/widgets/candle_chart.dart` add data-model.md `CandleChartPainter.verticalLines` and the paint pass after the sub-pane loop and before the last price label: one clip of the plot, a solid line per entry from 0 to `plotHeight` in `strokeOf(line, selected)` (research D3)
- [ ] T012 [US1] Add data-model.md `AppStrings.toolVerticalLine` to `lib/l10n/app_strings.dart`, then implement it in `lib/l10n/app_strings_en.dart` and `lib/l10n/app_strings_zh_hant.dart` (research D8)
- [ ] T013 [US1] In `lib/screens/chart_screen.dart` add the `Key('tool-vline')` button after `tool-text` (upright `Icons.horizontal_rule` in `RotatedBox(quarterTurns: 1)`, tooltip `toolVerticalLine`, `_toggleTool(DrawingTool.vline)`) and compact visual density for the drawing row's buttons (research D6, D7)
- [ ] T014 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Select, move, restyle and delete a line (Priority: P2)

**Goal**: A vertical line is selected and dragged (one slot at a time) in any pane it crosses, restyled with the line
sizes (remembered for the next one) and deleted, with no alert action.

**Independent Test**: place a line, tap it in the volume pane, drag it there by three candles, restyle it, place another
(same style), delete the first; each change shown at once and kept after a restart (contract F4–F6, P2).

### Tests for User Story 2

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T015 [P] [US2] Flow tests in `test/widget/vertical_line_flow_test.dart` for contract F4, F5, F6 (after T008: same file): a tap on the line in the price pane and in a sub-pane selects it with `drawing-style` and `drawing-delete` shown and `drawing-alert` / `drawing-edit` absent; a drag of the selected line in the price pane and in a sub-pane moves it by whole slots (the stored moment is a candle start, before the first and after the newest included) and stores it on release, while the viewport offset stays the same and no crosshair shows; a drag in a sub-pane away from the line pans the chart and a long press there shows the crosshair; the style sheet offers the four line sizes, restyles the line, and the next vertical line starts with that style; delete removes it for good (also after a restart)
- [ ] T016 [P] [US2] Painting test in `test/widget/vertical_line_test.dart` for contract P2 (after T007: same file): a selected line is `strokeOf()` + 0.8 wide with one handle at the middle of the price pane; never dashed
- [ ] T017 [P] [US2] Store and state tests: in `test/data/settings_store_test.dart` `drawings.<SYMBOL>` with a `vline` entry round trips and `drawingStyles` keeps a `vline` style; in `test/state/app_state_test.dart` `addDrawing()` applies the remembered `vline` style and `alertDrawings` never lists a vertical line

### Implementation for User Story 2

- [ ] T018 [US2] In `lib/widgets/candle_chart.dart` replace the `VerticalLine` case of `_movedTo` by data-model.md `_CandleChartState._movedTo` snapping: `time = f.slotStartAt(f.xOfTime(original.time) + to.dx − from.dx)` (research D2)
- [ ] T019 [US2] In `lib/widgets/candle_chart.dart` paint the selected look in the vertical line pass: the handle at the middle of the price pane (width already from `strokeOf()`) (research D3)
- [ ] T020 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Read the line's moment (Priority: P3)

**Goal**: Each vertical line in view has a label on the time axis in its colour, in the axis labels' format, readable at
the plot edges; 50 lines stay within the paint budget.

**Independent Test**: place a line on an intraday chart; the axis box reads the same text as the axis label of that
candle; near either edge the box stays inside the plot width (contract P4, M1).

### Tests for User Story 3

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T021 [P] [US3] Label tests in `test/widget/vertical_line_test.dart` for contract P4 (after T016: same file): `verticalLabelRect()` is 16 px high at `plotHeight + 3`, centred at the line's x and shifted into `0 … chartWidth` at both edges; the recording canvas shows a filled box in the line's colour and `formatTime(time, withTime: showTime)` in `labelTextOn(colour)` after the time axis labels; no label for a line outside the plot
- [ ] T022 [P] [US3] Timing case in `test/widget/candle_chart_paint_test.dart` for contract M1: 50 vertical lines (mixed styles, labels in view) on 1 000 candles add at most 2 ms per paint, as the other SC cases of that file

### Implementation for User Story 3

- [ ] T023 [US3] In `lib/widgets/candle_chart.dart` add data-model.md `CandleChartPainter.verticalLabelRect` and paint each label after the time axis labels: box in the line's colour, text through `labelLayout()` in `labelTextOn()` (research D4, D9)
- [ ] T024 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories work together

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T025 Update `specs/architecture.md` as listed in plan.md Design Delta: Component Diagram, Painting the chart, Placing and moving a drawing, Class Diagrams, Stored Data (`vline`), Decision Log
- [ ] T026 Dual design documents: update `format-comparison.md` with what the implementation actually changed (Implementation Scope, Effort, Verdict) and the Decision Log of `legacy-design.md`; set the Status of `spec.md` and `legacy-design.md` to Implemented
- [ ] T027 Update `CLAUDE.md` (architecture layout: `VerticalLine`, `DrawingKind.vline`, `DrawingTool.vline`, `slotStartAt()` / `inPlot()`, the painter members, the tool row; tests; "Drawings and alerts": vertical lines are the one kind painted and hit across every pane; roadmap), `README.md` (feature list) and add 026 as Implemented to `specs/README.md`
- [ ] T028 Walk through `specs/026-vertical-line-tool/quickstart.md` "Automated validation"
- [ ] T029 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T030 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none
- **Foundational (Phase 2)**: no dependencies - BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Foundational
- **US2 (Phase 4)**: Depends on Foundational; its flows place lines with the tool of US1 (T010, T013), so it follows US1
- **US3 (Phase 5)**: Depends on US1's paint pass (T011)
- **Documentation and Handoff (Phase 6)**: Depends on all user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before widgets, widgets before screens
- `lib/widgets/candle_chart.dart` is changed by T005, T010, T011, T018, T019, T023: one change per message, in order
- `test/widget/vertical_line_test.dart` (T007 → T016 → T021) and `test/widget/vertical_line_flow_test.dart` (T008 → T015) are extended in order
- In T003 the `DrawingKind` value goes first, the class in a later message; an `AppStrings` member (T012) goes into `app_strings.dart` first, the two implementations in a later message
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together

### Parallel Example: Foundational

```text
T001 test/models/drawing_test.dart, T002 test/widget/chart_frame_test.dart
then T003 drawing.dart → T004 chart_frame.dart → T005 candle_chart.dart
```

### Parallel Example: User Story 1

```text
T007 test/widget/vertical_line_test.dart, T008 test/widget/vertical_line_flow_test.dart, T009 test/l10n/app_strings_test.dart
then T010 → T011 in candle_chart.dart, T012 app_strings*.dart, T013 chart_screen.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 2: Foundational
2. Complete Phase 3: User Story 1
3. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Foundational → Foundation ready
2. Add User Story 1 → Test independently → report (the user-visible MVP: place and see lines)
3. Add User Story 2 → Test independently → report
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
