# Implementation Plan: Adjustable Pane Heights

**Branch**: `028-pane-height-resize` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/028-pane-height-resize/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The borders between chart panes become draggable. A new pure `lib/models/pane_heights.dart` holds the app-wide
`PaneHeights` (a share of the plot height per sub-pane kind the user resized), the limits (price pane 30 %–90 %, sub-pane
8 %–50 %), `resolveSubShares()` (stored or today's default share, scaled to fit) and `resizeBorder()` (one border moved
within the limits). `PaneLayout` takes per-sub-pane shares; `CandleChart` detects a press within 12 px of a separator in
its existing `Listener`, follows that pointer, keeps every other gesture away from it, highlights the border, shows a
resize cursor, resets on a double tap of a border and reports the shares once when the finger lifts. `AppState` stores
them under `paneHeights` like the other app-wide display settings (023, 025) (research D1–D11).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: new key `paneHeights` (versioned JSON)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (every check item)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a border-drag frame costs at most 1.1 × a horizontal-pan frame (SC-003) on 1 000 candles with
indicators, two sub-panes and 50 drawings

**Constraints**: one geometry for painting and gestures (`CandleChartPainter.frame()` → `ChartFrame` → `PaneLayout`);
no network; no delay added to single taps

**Scale/Scope**: `CandleChart` (state, painter, `PaneLayout`, `SubPane`), one new pure model file, `AppState`,
`SettingsStore`, `ChartScreen` (two arguments); no new text

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec on `028-pane-height-resize` with the owner's two answers; Design Delta below; confirmation pending (step 5) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper … is listed with the `integration_test` group that covers it; … manual checks only supplement | pass: limits, resolving and border moves are pure (`pane_heights.dart`) with unit tests; every contract row has a widget test (Test Plan); SC-003 by a timing test; the quickstart walk-through only supplements. No new wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing layout assertions stay unchanged (S1 keeps today's layout); two gesture positions in `price_pan_flow_test.dart` move from the removed `subHeight` getter to `subPaneHeight(0)` (same value, no assertion touched) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Design Principles "Layout separate from painting", Component Diagram
`PaneLayout` / `CandleChart`, "Painting the chart", "Placing and moving a drawing", Class Diagrams "Dependencies (state,
data, settings)" and "Dependencies (screens and chart)", Stored Data, Decision Log), `specs/022-price-vertical-pan/`
(pointer tracking, drag decision, SC-004 timing method), `specs/023-moon-phase-marks/` and `specs/025-vertical-date-lines/`
(app-wide display settings outside `IndicatorSetup`), `specs/026-vertical-line-tool/` (drawings hit in every pane),
`specs/007-per-symbol-settings/` (pane order per symbol, reset and make default), `specs/legacy/` (chart layout before
Spec Kit: fixed sub-pane share)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `PaneLayout` from `plotHeight`, sub-pane count and price pane index, equal sub-panes by `subPaneShare()` | `PaneLayout` also takes per-sub-pane shares from the pure `resolveSubShares()`; new pure `PaneHeights` model | new `lib/models/pane_heights.dart`; changed `lib/widgets/candle_chart.dart` |
| Flows | a press anywhere = tap / pan / zoom / price move / drawing move / crosshair | a press within 12 px of a separator = border resize (pointer events), nothing else; double tap of a border = reset; release → `onPaneHeightsChanged` → `AppState.setPaneHeights()` → store | `_onPointerDown` / move / up, early returns in the tap, scale and long-press handlers; `ChartScreen._buildChart()` passes the heights |
| Classes | `SubPane` subclasses without a kind; `CandleChartPainter.subPaneShare()`; `PaneLayout.subHeight`; `AppState` without heights | `SubPane.pane`; `subPaneShare()` moved to `pane_heights.dart`; `PaneLayout(subShares)`, `subPaneHeight(k)`, `borderAt(y)`, `subHeight` removed; `CandleChart.paneHeights` / `onPaneHeightsChanged`; painter `subShares` / `activeBorder`; `AppState.paneHeights` / `setPaneHeights()`; `SettingsStore.load/savePaneHeights()` | `candle_chart.dart`, `pane_heights.dart`, `app_state.dart`, `settings_store.dart`, `chart_screen.dart` |
| Stored data | no heights | new key `paneHeights` (`{"v":1,"shares":{...}}`) | absent → today's layout; older versions ignore it |

**Conflicts with the current design**: none. The fixed share rule stays as the default (S1). Pane order stays per symbol
in `IndicatorSetup`; heights are app-wide and follow the kinds, as the owner chose. The 022 rule "a drag in the price
pane rows past 10 px moves the price range" now applies outside the border zones only, and 026's "a vertical line is hit
anywhere in the plot" outside them too; both are recorded in the architecture's drag decision.

**`specs/architecture.md` update required**: yes: the `PaneLayout` node and the Design Principles row (per-sub-pane
shares), "Painting the chart" (shares from `resolveSubShares()`, active border), "Placing and moving a drawing" (border
zones decided first), a short flow "Resizing panes (028)", the classes `PaneHeights`, `PaneLayout`, `SubPane.pane`,
`CandleChart`, `CandleChartPainter`, `AppState`, `SettingsStore`, Stored Data `paneHeights`, a Decision Log entry.
`CLAUDE.md`: Architecture (`pane_heights.dart`, `candle_chart.dart`, `app_state.dart`, `settings_store.dart`, tests),
"Chart coordinates" (sub-pane heights are no longer fixed), Roadmap.

## Project Structure

### Documentation (this feature)

```text
specs/028-pane-height-resize/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/pane-resize.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/
│   └── pane_heights.dart            # new: PaneHeights, limits, subPaneShare(), defaultSubShare(), resolveSubShares(), resizeBorder()
├── data/
│   └── settings_store.dart          # + loadPaneHeights() / savePaneHeights() (key paneHeights)
├── state/
│   └── app_state.dart               # + paneHeights / setPaneHeights()
├── screens/
│   └── chart_screen.dart            # passes paneHeights / onPaneHeightsChanged
└── widgets/
    └── candle_chart.dart            # SubPane.pane; PaneLayout shares, subPaneHeight(), borderAt(); resize state,
                                     # pointer handling, double tap, cursor; painter subShares / activeBorder

test/
├── models/pane_heights_test.dart    # new
├── data/settings_store_test.dart    # + paneHeights
├── state/app_state_test.dart        # + setPaneHeights()
└── widget/
    ├── pane_layout_test.dart        # + shares, subPaneHeight(), borderAt()
    ├── pane_resize_flow_test.dart   # new: contract B, S, P in the app
    ├── pane_resize_perf_test.dart   # new: SC-003 (timing test, run alone)
    └── price_pan_flow_test.dart     # two gesture positions: subHeight → subPaneHeight(0)
```

**Structure Decision**: the heights are stored data, so their model sits in `lib/models/` next to `date_period.dart`
and `moon_phase.dart` (pure, no Flutter); the gesture stays in `_CandleChartState`, where 022 already tracks pointers.

## Test Plan

| Requirement / criterion | Contract | Test |
| --- | --- | --- |
| FR-001, US1 s1, SC-001 | B1, L3 | `pane_heights_test` (`resizeBorder()` on price/sub, sub/sub, sub/price borders); `pane_resize_flow_test` (drag each kind of border on a 360 px wide chart, first try, others unchanged) |
| FR-002, US1 s2, SC-002 | B2, L1, L2 | `pane_heights_test` (each limit from each side, sum exactly one, back from a limit); `pane_resize_flow_test` (drag far past a limit: stops; panes fill the plot within one pixel) |
| FR-003 | B10, B11 | `pane_layout_test` (`borderAt()` ± 12 px); `pane_resize_flow_test` (press at 11 px resizes, at 13 px pans; mouse cursor `resizeRow` over a zone; `activeBorder` while pressed, null after) |
| FR-004, edge cases (tool, vertical line, two fingers, tappable legend) | B4–B7, B12 | `pane_resize_flow_test` (tap / drag / long press on a zone: no drawing, selection, pan, price move, crosshair; with a tool and with a selected vertical line; second pointer: no zoom) |
| FR-005, US2 s4 | S2 | `pane_resize_flow_test` (resize, change the surface height: same shares) |
| FR-006, US1 s3–s4 | B3, S5 | `pane_resize_flow_test` (pan, zoom, price move, live candle, interval switch, crosshair after a resize: heights unchanged) |
| FR-007, US2 s1–s3 | S2–S4, S6, P1 | `pane_heights_test` (`resolveSubShares()` mixed stored / default, order-independent); `pane_resize_flow_test` (another symbol and market, reorder, sub-pane on / off) |
| FR-008, US2 s5 | S5, P2 | `app_state_test` (`setPaneHeights()` rules, reload, `resetSymbol()` / `makeDefault()` leave it); `settings_store_test` (round trip) |
| FR-009, US3 | B9 | `pane_resize_flow_test` (double tap within 300 ms resets every chart; two taps 400 ms apart do not; a single tap elsewhere is not delayed) |
| FR-010, SC-004 | S1 | `pane_heights_test` (`defaultSubShare()` = today's formula for 0–6); existing `pane_layout_test` assertions unchanged; `pane_resize_flow_test` (nothing stored: layout equals the formula) |
| FR-011, edge case (scaled) | S3 | `pane_heights_test` (sum > 70 % scaled, one at 8 % raised to 10 %, stored value unchanged); `pane_resize_flow_test` (chart with more enlarged panes than fit) |
| FR-012 | — | no new text (research D8); the language check covers files |
| FR-013, SC-003 | — | `pane_resize_perf_test` |
| P3 | P3 | `pane_heights_test` (JSON: wrong version, unknown kind, price key, out-of-range value dropped); `settings_store_test` (unreadable → null) |

## Complexity Tracking

No violations.
