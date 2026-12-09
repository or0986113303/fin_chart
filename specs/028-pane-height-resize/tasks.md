---

description: "Task list for 028-pane-height-resize"
---

# Tasks: Adjustable Pane Heights

**Input**: Design documents from `/specs/028-pane-height-resize/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/pane-resize.md, quickstart.md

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

Contract ids (B, L, S, P) refer to [contracts/pane-resize.md](contracts/pane-resize.md); D ids to
[research.md](research.md).

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and structure the feature needs

No task: no new package (plan.md Constitution IV), no new folder.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The pure height logic and the layout every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T001 [P] Unit tests in test/models/pane_heights_test.dart: the limits (data-model.md `PaneHeights.priceMin`,
  `priceMax`, `subMin`, `subMax`); `PaneHeights.isValid` (data-model.md `PaneHeights.shares`: no `price` key, finite,
  within the sub-pane limits); `withShown()`; value equality; JSON round trip and P3 (wrong `v`, `shares` not a map,
  unknown kind, `price` key, non-number, out-of-range value dropped with the other entries kept); `subPaneShare()` and
  `defaultSubShare()` equal today's formula for 0–6 sub-panes (S1, FR-010); `resolveSubShares()` (S2 stored / default /
  mixed, independent of order (S4), clamping, S3 scaled above 70 % to exactly 70 %, one sub-pane at 8 % raised to 10 %,
  no share under 8 % with six sub-panes, input value unchanged); `resizeBorder()` (B1 and L3 on a price/sub, sub/sub and
  sub/price border, B2 and L1 at every limit from both sides, moving back from a limit, L2 the sum stays exactly 1,
  a delta far past the limits lands on the limit)
- [X] T002 [P] `PaneLayout` cases in test/widget/pane_layout_test.dart: with `subShares` (data-model.md
  `PaneLayout.subShares`), `priceHeight`, `subPaneHeight(k)`, `subPaneTop(k)` and `separators` for the price pane on top,
  in the middle and at the bottom; without `subShares` every existing expectation unchanged; `borderAt()` (data-model.md
  `PaneLayout.borderAt`): 12 px above and below each separator, null at 13 px, null with no sub-pane, `upperOnly` keeps
  only the upper half (D12)
- [X] T003 Create lib/models/pane_heights.dart as data-model.md defines it: `PaneHeights` (data-model.md
  `PaneHeights.shares`; data-model.md `PaneHeights.priceMin`, `PaneHeights.priceMax`, `PaneHeights.subMin`,
  `PaneHeights.subMax`; `empty`, `isValid`, `withShown()`, `==` / `hashCode`, `toJson()` / `fromJson()`), `subPaneShare()` (moved from `CandleChartPainter`, same formula), `defaultSubShare()`,
  `resolveSubShares()`, `resizeBorder()`; pure (no Flutter import beyond `ChartPane`); T001 passes
- [X] T004 `PaneLayout` in lib/widgets/candle_chart.dart: optional `subShares` (data-model.md `PaneLayout.subShares`;
  null = `defaultSubShare()` for each), `priceHeight` from the sum, `subPaneHeight(k)`, `subPaneTop(k)` by prefix sums,
  `borderZone` = 12 and `borderAt(y, {upperOnly})` (data-model.md `PaneLayout.borderAt`); remove the `subHeight` getter and `CandleChartPainter.subPaneShare()` /
  `mainPaneHeight()` / `subPaneHeight()` (the default formula now lives in pane_heights.dart); the painter's sub-pane
  loop uses `subPaneHeight(k)`; T002 passes
- [X] T005 Right after T004 (the removed getter breaks the file until then), in test/widget/price_pan_flow_test.dart
  replace the two gesture positions that use `f.layout.subHeight` with `f.layout.subPaneHeight(0)` (same value; no
  assertion changes, plan.md Constitution III)
- [X] T006 `SubPane.pane` (`ChartPane`) in lib/widgets/candle_chart.dart for every subclass (data-model.md "SubPane")
- [X] T007 `CandleChartPainter.subShares` (`List<double>?`) and `activeBorder` (`int?`) in lib/widgets/candle_chart.dart:
  `frame()` and `paint()` build `PaneLayout` with `subShares`; the separator at `activeBorder` is painted in the
  primary colour (a new `accentColor` parameter, from the scheme), 2 px wide (B11); `shouldRepaint` compares both
- [X] T008 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready; every chart still looks exactly as before (S1)

---

## Phase 3: User Story 1 - Drag a pane border to resize two panes (Priority: P1) 🎯 MVP

**Goal**: dragging any border resizes its two neighbours within the limits, without any other gesture, app-wide in
memory

**Independent Test**: open a chart with two sub-panes, drag the price/sub border and the sub/sub border; only the two
neighbours change, the drag stops at the limits, nothing else happens

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T009 [P] [US1] State tests in test/state/app_state_test.dart: `AppState.paneHeights` starts `empty`;
  `setPaneHeights()` (data-model.md "AppState / SettingsStore"): invalid → false and no change, unchanged → true without
  notifying, valid → notifies once
- [X] T010 [P] [US1] Widget flows in test/widget/pane_resize_flow_test.dart (new; `FakeRepository`, a 360 px wide surface
  for SC-001): nothing stored → layout equals the default formula (S1); drag the price/volume border, the volume/RSI
  border and a border above the price pane (pane order): only the neighbours change (B1, L3), on the first try; drag
  far past a limit: stops (B2, L1); after the lift the panes fill the plot within one pixel (SC-002, L2) and
  `AppState.paneHeights` holds the shown shares (B3, S6); press at 11 px resizes, at 13 px pans (FR-003); tap, drag and
  long press on a zone: no drawing placed, no selection change, no pan, no price range move, no drawing move, no
  crosshair (B5); the same with a drawing tool chosen and with a selected vertical line (B6: tool and selection kept);
  a second pointer during a resize: no zoom, the resize follows the first pointer (B4); presses outside the zones
  behave as before (B7); no zone without sub-panes (B8); a mouse hovering a zone shows `SystemMouseCursors.resizeRow`
  and elsewhere the basic cursor (B10); the painter's `activeBorder` while pressed and null after (B11); with the MVRV
  pane below a border in its unavailable state, a press 6 px below that border taps retry and does not resize, 6 px
  above resizes (B12); after a resize, pan, wheel zoom, a price range move, a live candle, an interval switch, the
  crosshair, and placing and moving a drawing leave the heights (FR-006, S5, US1 s4)

### Implementation for User Story 1

- [X] T011 [US1] `AppState.paneHeights` / `setPaneHeights()` in lib/state/app_state.dart (data-model.md
  `AppState.paneHeights`, `AppState.setPaneHeights`: validate, unchanged → true,
  else update and notify; storing follows in US2); T009 passes
- [X] T012 [US1] `CandleChart.paneHeights` and `onPaneHeightsChanged` in lib/widgets/candle_chart.dart (data-model.md
  `CandleChart.paneHeights`, `CandleChart.onPaneHeightsChanged`); `_CandleChartState` resolves the shares of its sub-panes (`resolveSubShares()` over
  `SubPane.pane`, or `_resizeShares` during a resize) and passes them to the painter and the legend layout
- [X] T013 [US1] The resize gesture in lib/widgets/candle_chart.dart (research D6, D12): `_onPointerDown` starts
  `_resize` for a first pointer whose position `borderAt()` finds (with `upperOnly` for separators above a sub-pane
  whose legend takes taps); `onPointerMove` of that pointer applies `resizeBorder()` from the shares at the press;
  up / cancel ends it and calls `onPaneHeightsChanged` once with `paneHeights.withShown()` when the shares changed;
  while a resize or its press runs, the tap, scale and long-press handlers return at once; `activeBorder` while it runs
- [X] T014 [US1] The resize cursor in lib/widgets/candle_chart.dart (research D8): a `MouseRegion` whose cursor is
  `resizeRow` while `_hoverBorder` (set from `onPointerHover` only when it changes)
- [X] T015 [US1] Pass `paneHeights: widget.state.paneHeights` and `onPaneHeightsChanged:` →
  `widget.state.setPaneHeights()` in `ChartScreen._buildChart()` in lib/screens/chart_screen.dart; T010 passes
- [X] T016 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: borders resize panes within the limits; nothing else changes

---

## Phase 4: User Story 2 - Heights are kept for the whole app (Priority: P2)

**Goal**: the shares follow each sub-pane kind on every chart and survive a restart; reset and make default leave them

**Independent Test**: resize, open another symbol with the same sub-panes, restart; the heights are the chosen ones

### Tests for User Story 2

- [X] T017 [P] [US2] Store tests in test/data/settings_store_test.dart: `savePaneHeights()` / `loadPaneHeights()` round
  trip under the key `paneHeights` (data-model.md "Stored data"); missing → null; unreadable JSON, wrong version or a
  non-string value → null (P3)
- [X] T018 [P] [US2] State tests in test/state/app_state_test.dart: `setPaneHeights()` writes `paneHeights` only when
  changed; a new `AppState.load()` restores it (P2); unreadable stored value → `empty`; `resetSymbol()` and
  `makeDefault()` leave it (S5, US2 s5)
- [X] T019 [P] [US2] Widget flows in test/widget/pane_resize_flow_test.dart: RSI resized on one symbol has the same share
  on another symbol and on another market (P1, US2 s1); a chart with a different set of sub-panes uses the stored share
  of each shown kind and the default for the others (S2, US2 s2); reorder panes and turn a sub-pane off and on: each
  kind keeps its share (S4, US2 s3); a chart whose shown kinds were enlarged elsewhere beyond 70 % is scaled and the
  stored value unchanged until a drag (S3, FR-011); after a drag on that chart, every shown kind's displayed share is
  stored (S6); a change of the surface height keeps the shares (FR-005, US2 s4); "Reset this chart" and "Make default"
  leave the heights (US2 s5); the app rebuilt from storage shows the chosen heights (P2)

### Implementation for User Story 2

- [X] T020 [US2] `loadPaneHeights()` / `savePaneHeights()` in lib/data/settings_store.dart (key `paneHeights`, versioned
  JSON through `PaneHeights.toJson()` / `fromJson()`; null when missing or unreadable); T017 passes
- [X] T021 [US2] In lib/state/app_state.dart: `load()` reads `paneHeights` (data-model.md `AppState.paneHeights`: null →
  `empty`), `setPaneHeights()` saves after notifying (data-model.md `AppState.setPaneHeights`); T018 and T019 pass
- [X] T022 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: one set of heights for the whole app, kept across restarts

---

## Phase 5: User Story 3 - Return to the default heights (Priority: P3)

**Goal**: a double tap on any border resets every pane kind to its default share

**Independent Test**: resize, double-tap a border; every chart shows the default layout

### Tests for User Story 3

- [X] T023 [P] [US3] Widget flows in test/widget/pane_resize_flow_test.dart: two taps on borders within 300 ms and 100 px
  reset the heights to `PaneHeights.empty` on this chart and another one (B9, US3 s1); two taps 400 ms apart, or 150 px
  apart, do not; a drag between the two taps does not count as a tap; a single tap with a drawing tool outside the zones
  places the drawing without waiting for the double-tap time (research D7); two taps on the MVRV retry inside the lower
  half of a zone retry twice and never reset (B12)

### Implementation for User Story 3

- [X] T024 [US3] Border taps in lib/widgets/candle_chart.dart (research D7): a resize press that lifts within the touch
  slop records `_lastBorderTap` (time, position); a second within `kDoubleTapTimeout` and `kDoubleTapSlop` calls
  `onPaneHeightsChanged(PaneHeights.empty)` and clears it; T023 passes
- [X] T025 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: every story works on its own

---

## Phase 6: Performance

- [X] T026 [P] Timing test test/widget/pane_resize_perf_test.dart (SC-003, research D11): 1 000 candles, moving averages,
  Bollinger Bands, two sub-panes, 50 drawings; the mean frame of a border drag is at most 1.1 × the mean frame of a
  horizontal pan, measured as in test/widget/price_pan_perf_test.dart (runs alone in the timing run)
- [X] T027 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T028 Update `specs/architecture.md` as listed in plan.md Design Delta (`PaneLayout` node and Design Principles row,
  "Painting the chart", "Placing and moving a drawing", a flow "Resizing panes (028)", the classes, Stored Data
  `paneHeights`, a Decision Log entry)
- [X] T029 Dual design documents: fill the "Actually changed" column and the Verdict of `format-comparison.md`, the
  Decision Log of `legacy-design.md`; mark `spec.md` and `legacy-design.md` Implemented
- [X] T030 Update `CLAUDE.md` (Architecture: `pane_heights.dart`, `candle_chart.dart`, `app_state.dart`,
  `settings_store.dart`, the new tests; "Chart coordinates": sub-pane heights from the app-wide shares; Roadmap),
  `README.md` (feature list, if the consistency tests require it) and the index in `specs/README.md`
- [X] T031 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch; it also records the release PR #10
  (021–027 into `main`, `a587087`)
- [X] T032 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Foundational (Phase 2)**: no dependencies; BLOCKS all user stories
- **US1 (Phase 3)**: after Phase 2
- **US2 (Phase 4)**: after US1 (it stores what US1's `setPaneHeights()` keeps in memory)
- **US3 (Phase 5)**: after US1 (it extends the resize press); independent of US2
- **Performance (Phase 6)**: after US1
- **Documentation and Handoff (Phase 7)**: after every phase

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority
- lib/widgets/candle_chart.dart changes (T004, T006, T007, T012–T014, T024) go one edit per message, in task order

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together

---

## Parallel Example: Phase 2

```text
T001 test/models/pane_heights_test.dart
T002 test/widget/pane_layout_test.dart
```

## Parallel Example: User Story 2

```text
T017 test/data/settings_store_test.dart
T018 test/state/app_state_test.dart
T019 test/widget/pane_resize_flow_test.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 2: Foundational
2. Phase 3: User Story 1
3. **STOP and VALIDATE**: borders resize within the limits on every chart until the app restarts

### Incremental Delivery

1. Foundational → US1 (resizing, the MVP)
2. US2 → heights kept across restarts
3. US3 → double tap to reset
4. Performance → Documentation and Handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
