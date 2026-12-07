---

description: "Task list for 022-price-vertical-pan"
---

# Tasks: Vertical Movement of the Price Pane

**Input**: Design documents from `/specs/022-price-vertical-pan/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/price-pan.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (plan.md Constitution Check).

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
  Dart file per message, definitions before their uses (CLAUDE.md item 6)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

Contract ids (G, L, R, U, D) refer to [contracts/price-pan.md](contracts/price-pan.md).

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and structure the feature needs

No task: no new package (research.md D10), no new folder.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure range logic and the shared geometry every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T001 [P] Unit tests in test/widget/price_pan_test.dart: `PriceRange` (data-model.md `PriceRange.lo`, `PriceRange.hi`:
  value equality, `height`); `movePriceRange()` (data-model.md "movePriceRange": direction of a positive and a negative
  `dy`, shift scaled by `height / paneHeight`, height kept (L1), the zero limit (L2) also from a base whose `lo` is
  already below zero, the 10 × `maxHigh` limit (L3), moving back from a limit moves at once (L4), `paneHeight <= 0` and
  non-finite inputs return the base, a base around 0.00001234 keeps its height and stops at zero); `PricePan` (data-model.md `PricePan.down`, `PricePan.base`, `PricePan.cancelled`,
  `PricePan.threshold`: null at exactly 10 px and below in both directions (SC-005), activation past 10 px takes the shown
  range as `base` and moves by the whole distance from `down` (G2), later updates ignore a changed `shown`, `cancel()`
  ends it for good (G6))
- [ ] T002 [P] `ChartFrame` cases in test/widget/chart_frame_test.dart: with `priceRange` set, `lo` / `hi` are its values
  whatever the candles in view; `yOf()` / `priceAt()` round trip in the moved range, also at prices no candle reaches;
  without it the fitted range is unchanged (existing cases keep passing)
- [ ] T003 Create lib/widgets/price_pan.dart with `PriceRange`, `movePriceRange()` and `PricePan` as data-model.md defines
  them (data-model.md `PriceRange.lo` / `PriceRange.hi` with `hi > lo`; data-model.md `PricePan.down`, `PricePan.base`
  (`PriceRange?`, null until activation), `PricePan.cancelled`, `PricePan.threshold` = 10; `PricePan.update()` and
  `cancel()`),
  pure, no Flutter widget imports beyond `dart:ui` `Offset`; T001 passes
- [ ] T004 Add the optional `priceRange` (`PriceRange?`) to `ChartFrame` in lib/widgets/chart_frame.dart: `lo` / `hi` return
  it when set, else the fitted range (computed only when needed); update the doc comment ("Drawings never change it"
  stays); T002 passes
- [ ] T005 Add the optional `priceRange` to `CandleChartPainter` in lib/widgets/candle_chart.dart, pass it to `frame()`,
  compare it in `shouldRepaint` (research.md D5)
- [ ] T006 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Move the price pane up or down (Priority: P1) 🎯 MVP

**Goal**: a vertical drag on the price pane shows prices above or below the candles, kept fixed afterwards.

**Independent Test**: open a chart, drag the price pane down by half its height; the axis shows prices above the highest
visible candle and the candles moved down by the same distance.

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T007 [US1] Create test/widget/price_pan_flow_test.dart with a helper that reads the shown range from the
  `CandleChartPainter` of the chart (`frame(size).lo` / `hi`) and tests on `CandleChart` and through `FinChartApp` with
  `FakeRepository`: drag straight down by d → every candle's y moves by d (± 1 px), the time position unchanged, and the
  painter's `frame().hi` (the top axis label, which the painter spaces from `lo` to `hi` on the canvas) above the highest
  visible high (G2, U3, US1 s1); drag up → lower prices, stopping at zero (L2, US1 s2); a
  sideways drag with ≤ 10 px vertical wobble → fitted range and no time change other than the pan (G1, US1 s6,
  SC-005); after a move: horizontal drag, mouse wheel zoom and a two-pointer pinch keep the range (G7, US1 s3); a
  vertical part that starts after a second pointer joined does not move it (G6); `enableLive()` + `pushCandle()` with a
  new high keeps the range (R1, US1 s4); a vertical drag starting in a sub-pane and on the time axis moves no range and
  the sub-pane legend values are unchanged (G4, US1 s5); a chart of candles around 0.00001234 moves and stops at zero
  (spec edge case: very small prices); a vertical drag on a chart without candles shows the no-data text and throws
  nothing (spec edge case: no candles)

### Implementation for User Story 1

- [ ] T008 [US1] In `_CandleChartState` (lib/widgets/candle_chart.dart) add `_movedRange` (`PriceRange?`) and `_pan`
  (`PricePan?`): `_onScaleStart` creates `_pan` from `_down` only when the press is in the price pane rows (axis column
  included) and `_move` is null (G4, G5); `_onScaleUpdate` cancels it when `pointerCount > 1` (G6), otherwise sets
  `_movedRange` from `_pan.update(localFocalPoint, shown range, layout.priceHeight, highest high of the candles)` when
  non-null, and keeps the horizontal pan as today; `_onScaleEnd` drops `_pan`; `_painter()` passes `_movedRange`
  (research.md D3, D5, D7); T007 passes
- [ ] T009 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Return to the fitted range (Priority: P1)

**Goal**: one tap or a load brings the fitted range back.

**Independent Test**: move the price pane, tap `price-fit`; the range fits the visible candles and the button is gone.

### Tests for User Story 2

- [ ] T010 [US2] Add to test/widget/price_pan_flow_test.dart: `Key('price-fit')` absent when fitted, present after a
  move, inside the price pane's bottom-right corner left of the axis (U1, US2 s1); its tooltip is `Fit prices to
  candles` in English and `AppStringsZhHant().fitPrices` in Traditional Chinese (U2); one tap → fitted range, button
  gone, a later horizontal pan and a later `pushCandle()` with a new high both refit (R4, R1, US2 s2, SC-003); after a
  move, an interval switch, a confirmed "Reset this chart" and leaving and reopening the chart route each start fitted
  (R2, R3, US2 s3, FR-009); nothing of the moved range is stored (FR-009): after a horizontal drag has stored the view
  (`view.<SYMBOL>.<interval>`), a straight vertical drag (dx = 0) leaves every `SharedPreferences` key and value as it
  was (a vertical move only re-reports the same horizontal view, which `AppState.saveView()` does not write again)

### Implementation for User Story 2

- [ ] T011 [US2] Add the `fitPrices` getter to `AppStrings` in lib/l10n/app_strings.dart
- [ ] T012 [P] [US2] Implement `fitPrices` in lib/l10n/app_strings_en.dart (`Fit prices to candles`)
- [ ] T013 [P] [US2] Implement `fitPrices` in lib/l10n/app_strings_zh_hant.dart: Traditional Chinese for "fit the price
  range to the candles", the wording proposed to the owner on 2026-12-07 (price range + fit + candlesticks, written with
  the term the app already uses for candles); the owner reviews the wording with the implementation
- [ ] T014 [US2] In lib/widgets/candle_chart.dart: clear `_movedRange` and `_pan` when `viewResetCount` changes
  (`didUpdateWidget`, R2); add the `price-fit` `IconButton` (`Icons.vertical_align_center`, tooltip
  `AppStrings.of(context).fitPrices`) to the `Stack` in `build`, positioned at the bottom-right of the price pane left
  of the axis, only while `_movedRange != null`; its tap sets `_movedRange = null` (research.md D6); T010 passes
- [ ] T015 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Draw and read in the new area (Priority: P2)

**Goal**: drawings are placed, selected and moved at every shown price.

**Independent Test**: move the pane down, place a horizontal line above every candle; it is stored at the price the
axis shows there and stays at that price after "fit prices".

### Tests for User Story 3

- [ ] T016 [US3] Add to test/widget/price_pan_flow_test.dart (through `FinChartApp` with `FakeRepository`): from a fitted
  chart, one vertical drag and the horizontal line tool's tap place a line at a price at least one whole visible price
  range (`frame.hi - frame.lo` before the drag) above the highest visible high (SC-001);
  the stored line's price equals `snapPrice(frame.priceAt(y))` of the tap (D1, SC-002, US3 s1); after `price-fit` the
  stored price is unchanged (D2); a trend line's first point placed in the moved area, then a vertical move, then the
  second point: both points keep their prices (D1, research.md D7); a drag that starts on the selected drawing moves the
  drawing and not the range (G5, US3 s3); dragging a selected horizontal line into the empty area stores its new price
  (US3 s3); the long-press crosshair shows the candle's values as before (US3 s2, research.md D8); a line with an alert
  placed in the moved area fires on `pushPriceToAll()` crossing it (D2, US3 s4) and, while moved, a tap at its moved y
  selects it (alert lines placed by the shown range, FR-005)

### Implementation for User Story 3

- [ ] T017 [US3] Make T016 pass in lib/widgets/candle_chart.dart; expected: no change, since placing, hit tests and moves
  use `_frame()` from the painter that already carries `_movedRange` (research.md D5). Record any change that was needed
  in research.md D7
- [ ] T018 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Performance

**Purpose**: FR-010 / SC-004

- [ ] T019 Create test/widget/price_pan_perf_test.dart (timing test, run alone after the others by `scripts/test.sh`):
  a `CandleChart` of 1 000 candles with moving averages, Bollinger Bands, two sub-panes and 50 drawings of mixed kinds;
  measure the median frame time of a series of vertical drag steps (moved range) and of horizontal drag steps (fitted
  range) on the same chart; the vertical median is at most 1.1 × the horizontal one (research.md D9)
- [ ] T020 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T021 Update `specs/architecture.md` as listed in plan.md Design Delta: Component Diagram `frame` node, "Painting the
  chart", "Placing and moving a drawing" (drag decision), `ChartFrame` / `CandleChartPainter` and new `PriceRange` /
  `PricePan` in "Dependencies (screens and chart)", Decision Log entry for 022
- [ ] T022 Dual design documents: update `specs/022-price-vertical-pan/format-comparison.md` (Implementation Scope actual
  column, `/speckit-analyze` findings, Verdict) and the Decision Log of `legacy-design.md`
- [ ] T023 Update `CLAUDE.md`: Architecture (`chart_frame.dart` priceRange, `candle_chart.dart` moved range and
  `price-fit`, new `price_pan.dart`, the new tests) and the "Chart coordinates" convention (fitted or moved range,
  reset by `viewResetCount`, never stored); set 022 to Implemented in `specs/README.md`
- [ ] T024 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T025 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: none
- **Foundational (Phase 2)**: blocks every user story
- **US1 (Phase 3)**: after Phase 2
- **US2 (Phase 4)**: after Phase 2; its tests move the pane, so in practice after US1 (T008)
- **US3 (Phase 5)**: after US1 (drawing in the moved area needs a moved area); independent of US2 except the `price-fit`
  step of T016
- **Performance (Phase 6)**: after US1
- **Documentation and Handoff (Phase 7)**: after every phase above

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Pure functions before state, state before widgets
- Story complete (checks pass) before moving to the next priority
- `lib/widgets/candle_chart.dart` is changed by T005, T008, T014 and T017: never two of them in one message

### Parallel Opportunities

- T001 and T002 (different test files)
- T012 and T013 (different string files, after T011)

## Parallel Example: Phase 2

```text
T001 Unit tests in test/widget/price_pan_test.dart
T002 ChartFrame cases in test/widget/chart_frame_test.dart
```

## Parallel Example: User Story 2

```text
T012 fitPrices in lib/l10n/app_strings_en.dart
T013 fitPrices in lib/l10n/app_strings_zh_hant.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 2: Foundational
2. Phase 3: User Story 1
3. **STOP and VALIDATE**: report to the user (a moved pane cannot be fitted again by the user until US2, so US1 and US2
   ship together)

### Incremental Delivery

1. Foundational → US1 → US2 (both P1: the first shippable increment)
2. US3 → drawings in the new area verified
3. Performance → Documentation and Handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
