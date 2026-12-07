# Implementation Plan: Vertical Movement of the Price Pane

**Branch**: `022-price-vertical-pan` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/022-price-vertical-pan/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The price pane gets a second range state: besides *fitted* (today), a *moved* range chosen by a vertical drag and kept
fixed until the user taps a "fit prices" button or the chart is loaded again. A pure `PriceRange` / `movePriceRange()` /
`PricePan` (new `lib/widgets/price_pan.dart`) computes the moved range from the drag (10 px threshold measured from the
press, prices follow the pointer, limits at zero and 10 × the highest high); `_CandleChartState` holds it as view state
and passes it through `CandleChartPainter` into `ChartFrame`, so painting, hit tests and drawing placement keep sharing one
geometry. Nothing is stored (research D1–D10).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package

**Storage**: N/A (the moved range is never stored; owner's answer Q2)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (every check item)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a frame of a vertical move costs at most 10 % more than a frame of a horizontal move today
(SC-004), on 1 000 candles with indicators and 50 drawings

**Constraints**: one geometry for painting and gestures (`CandleChartPainter.frame()` → `ChartFrame`, 009 research D3);
no network

**Scale/Scope**: `CandleChart` (state, painter), `ChartFrame`, one new pure file, one new string; no screen changes

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec on `022-price-vertical-pan` with the owner's two answers; Design Delta below; confirmation pending (step 5) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper … is listed with the `integration_test` group that covers it; … manual checks only supplement | pass: the gesture and limit logic is pure (`price_pan.dart`) with unit tests; widget tests cover every contract row; SC-004 by a timing test; quickstart walk-through only supplements. No new wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing tests stay; the horizontal pan tests must keep passing unchanged (G1) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram `ChartFrame`, "Painting the chart", "Placing and
moving a drawing", Class Diagrams "Dependencies (screens and chart)", Decision Log), `specs/009-chart-drawings-alerts/`
(research D3: one geometry), `specs/005-live-updates/` (empty area right of the newest candle, `follow()`),
`specs/007-per-symbol-settings/` (remembered view per symbol and interval), `specs/legacy/` (chart design before Spec Kit)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `CandleChart` + `CandleChartPainter` + pure `ChartFrame` / `ChartViewport`; the price range is always fitted | adds pure `PriceRange` / `movePriceRange()` / `PricePan`; the price range is fitted or moved | new `lib/widgets/price_pan.dart`; changed `lib/widgets/candle_chart.dart`, `lib/widgets/chart_frame.dart` |
| Flows | drag = horizontal pan (or a drawing move); "Painting the chart": range from candles + overlays + bands | a drag in the price pane past 10 px also moves the range; painting uses the moved range when set; the fit button returns to fitted; a load resets to fitted | `_onScaleStart` / `_onScaleUpdate` / `_onScaleEnd`, `didUpdateWidget`, `build` (button) |
| Classes | `ChartFrame(candles, overlays, bands, viewport, size, layout, interval, noteSize)`; `CandleChartPainter(..., interval)` | both gain an optional `priceRange`; `_CandleChartState` gains `_movedRange`, `_pan`; `AppStrings.fitPrices` | `chart_frame.dart`, `candle_chart.dart`, `app_strings.dart`, `app_strings_en.dart`, `app_strings_zh_hant.dart` |
| Stored data | `view.<SYMBOL>.<interval>` holds the horizontal view; no price range | unchanged; the moved range is never stored | none; stored data compatible both ways |

**Conflicts with the current design**: none. The 009 rule "drawings never change the price range" stays; the new rule
is "in the moved state nothing changes the range but a vertical drag, the fit button or a load". The 005 empty area right
of the newest candle and the 007 remembered view are untouched.

**`specs/architecture.md` update required**: yes: the `frame` node of the Component Diagram (`priceRange`), "Painting the
chart" (fitted or moved range), "Placing and moving a drawing" (the drag decision: drawing move, vertical candidate or
horizontal pan), the `ChartFrame` / `CandleChartPainter` classes and the new `PricePan` / `PriceRange` in "Dependencies
(screens and chart)", a Decision Log entry for 022. `CLAUDE.md` Architecture (`chart_frame.dart`, `candle_chart.dart`,
new `price_pan.dart`, the tests) and "Chart coordinates" convention.

## Project Structure

### Documentation (this feature)

```text
specs/022-price-vertical-pan/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/price-pan.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── l10n/
│   ├── app_strings.dart            # + fitPrices
│   ├── app_strings_en.dart         # + fitPrices
│   └── app_strings_zh_hant.dart    # + fitPrices
└── widgets/
    ├── price_pan.dart              # new: PriceRange, movePriceRange(), PricePan (pure)
    ├── chart_frame.dart            # + priceRange
    └── candle_chart.dart           # painter priceRange; state _movedRange / _pan; price-fit button

test/
├── l10n/                           # fitPrices in both languages (existing helper tests)
└── widget/
    ├── price_pan_test.dart         # new: unit tests of price_pan.dart
    ├── chart_frame_test.dart       # + priceRange cases
    ├── price_pan_flow_test.dart    # new: gestures, range state, fit button, drawings
    └── price_pan_perf_test.dart    # new: SC-004 (timing test, run alone)
```

**Structure Decision**: one new pure file next to `chart_frame.dart` and `chart_viewport.dart` (the other pure chart
geometry); the state stays inside `CandleChart`, so `ChartScreen`, `AppState` and `SettingsStore` do not change.

## Test Plan

| Requirement / criterion | Contract | Test |
| --- | --- | --- |
| FR-001, FR-002, US1 s1–s2, s6 | G1, G2, U3 | `price_pan_test` (activation, direction), `price_pan_flow_test` (drag down / up, sideways wobble) |
| FR-003, US1 s3–s4 | G3, G7, R1 | `price_pan_flow_test` (horizontal pan, wheel, pinch, live push keep the range) |
| FR-004 | L1–L4 | `price_pan_test` (limits, base below zero, back from the wall) |
| FR-005 | U3, U4 | `chart_frame_test` (`priceRange`), `price_pan_flow_test` (the painter's `frame()` range after a move; the axis labels are painted from it; an alert line selected at its moved y) |
| Edge cases: very small prices, no candles | L2 | `price_pan_test` (a base around 0.00001234), `price_pan_flow_test` (tiny-price chart, empty chart) |
| FR-006, US2 s1–s2, SC-003 | U1, U2, R4 | `price_pan_flow_test` (button only when moved, tooltip in both languages, one tap fits) |
| FR-007, US1 s5 | G4 | `price_pan_flow_test` (drag in a sub-pane) |
| FR-008, US3, SC-001, SC-002 | G5, D1, D2 | `price_pan_flow_test` (one drag and one tap place a horizontal line one visible range above the highest high, at `priceAt(y)`; move a drawing into the area; drag on the selected drawing moves only the drawing) |
| FR-009, US2 s3 | R2, R3 | `price_pan_flow_test` (interval switch, Reset this chart, chart reopened) |
| FR-010, SC-004 | — | `price_pan_perf_test` |
| SC-005 | G1 | `price_pan_test` and `price_pan_flow_test` (drags within 10 px in several directions) |

## Complexity Tracking

No violations.
