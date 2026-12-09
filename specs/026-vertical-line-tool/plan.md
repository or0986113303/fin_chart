# Implementation Plan: Vertical Line Drawing Tool

**Branch**: `026-vertical-line-tool` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/026-vertical-line-tool/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

A fifth drawing kind, `VerticalLine` (a UTC moment and a style, no price, no alert), placed with one tap of the new
`tool-vline` tool at the start of the candle slot under the finger (slots extrapolated before the first and after the
newest candle). It is painted as a solid line from the top of the price pane to the bottom of the last sub-pane in a
pass of its own after the sub-panes, with a label in its colour on the time axis in the axis labels' own format. It is
selected and dragged (one slot at a time) in any pane it crosses through `hitDrawing()`, styled with the line sizes,
deleted like the other drawings, and stored in `drawings.<SYMBOL>` as type `vline`. The drawing row gets compact density
so eight buttons fit a 360 px phone.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: no new key; `drawings.<SYMBOL>` gains the
`vline` entry type, `drawingStyles` the `vline` kind

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check + integration)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: 50 vertical lines with labels add at most 2 ms per paint on 1 000 candles (FR-011, SC-003)

**Constraints**: snapped to slot starts; select and move in every pane; no alert; no new asset or package

**Scale/Scope**: `lib/models/drawing.dart`, `lib/widgets/chart_frame.dart`, `lib/widgets/candle_chart.dart`,
`lib/screens/chart_screen.dart`, `lib/l10n/app_strings*.dart`; `AppState` and `SettingsStore` unchanged in code (they
handle drawings and styles by kind)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec with the owner's three answers on `026-vertical-line-tool`; Design Delta below; the design summary (after the dual design documents, with the label time zone of research D4 and the compact drawing row of D7 called out) was confirmed by the owner on 2026-12-08 by going on to `/speckit-tasks` |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: every FR / scenario / SC maps to a rule of [contracts/vertical-line.md](contracts/vertical-line.md) with its test; the model and `slotStartAt()` / `hitDrawing()` are pure; wrappers: no new wrapper (research D10) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: only new tests and new cases; existing drawing tests stay as they are. Two existing behaviours change on purpose and their tests gain cases, not edits: `hitDrawing()` now answers outside the price pane for vertical lines (other kinds still null there), and the drawing row's density |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package, no asset |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram, Painting the chart, Placing and moving a drawing,
Styling a drawing, Class Diagrams, Stored Data, Decision Log), `specs/009-chart-drawings-alerts/` (one geometry for
painting and gestures, `hitDrawing()`, the tool row), `specs/011-fibonacci-text-drawings/` (kinds without alerts extend
`Drawing`), `specs/013-drawing-color-size/` (styles by kind, `strokeOf()`), `specs/025-vertical-date-lines/` (lines
through every pane, painted before the clips)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Four drawing kinds, all inside the price pane: painted under its clip, hit only there | A fifth kind that spans every pane: painted in its own pass after the sub-panes under one clip of the plot; hit anywhere in the plot | change `lib/models/drawing.dart`, `lib/widgets/chart_frame.dart`, `lib/widgets/candle_chart.dart`, `lib/screens/chart_screen.dart`, `lib/l10n/app_strings*.dart` |
| Flows | Painting: … sub-panes → last price label → time labels → horizontal line prices; placing: tap → `onPlace`; moving: drag of the selected drawing in the price pane | Painting: … sub-panes → **vertical lines** → last price label → time labels → **vertical line labels** → horizontal line prices; placing snaps to `slotStartAt()`; moving a vertical line snaps per slot and works in every pane | "Painting the chart" and "Placing and moving a drawing" gain steps |
| Classes | `Drawing` (sealed): `LineDrawing` (`HorizontalLine`, `TrendLine`), `FibRetracement`, `TextNote`; `DrawingKind` 4 values; `DrawingTool` 4 values | add `VerticalLine extends Drawing`, `DrawingKind.vline`, `DrawingTool.vline`, `ChartFrame.slotStartAt()` / `inPlot()`, `CandleChartPainter.verticalLines()` / `verticalLabelRect()`, `AppStrings.toolVerticalLine` | members added; `hitDrawing()` behaviour widened for the new kind only |
| Stored data | `drawings.<SYMBOL>` types `hline`, `trend`, `fib`, `text`; `drawingStyles` keys of those kinds | type `vline` `{"t": <ms>}`; `drawingStyles` key `vline` | no migration; earlier versions skip `vline` entries |

**Conflicts with the current design**: one, justified: CLAUDE.md "Drawings and alerts" and 009 keep every drawing in the
price pane (`hitDrawing()` returns null outside it, drawings are painted inside its clip). The owner asked for the line
"on the price pane and the sub-panes" and chose selection in every pane (answer 2), so vertical lines are the one kind
painted and hit across the plot; the other kinds keep the old rule unchanged (research D3, D5).

**`specs/architecture.md` update required**: yes: Component Diagram (the fifth kind, the tool), Painting the chart (the
vertical line pass and labels), Placing and moving a drawing (snapping, any pane), Class Diagrams (`VerticalLine`,
`DrawingKind`, `DrawingTool`, `ChartFrame`, painter members), Stored Data (`vline`), Decision Log. CLAUDE.md: layout,
tests, "Drawings and alerts" (the across-panes exception), roadmap. `README.md`: the feature list. `specs/README.md`: the
026 entry.

## Project Structure

### Documentation (this feature)

```text
specs/026-vertical-line-tool/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── vertical-line.md
├── checklists/
│   └── requirements.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/drawing.dart             # VerticalLine, DrawingKind.vline, fromJson 'vline', defaultFor
├── widgets/chart_frame.dart        # slotStartAt(), inPlot(), hitDrawing() for vertical lines in every pane
├── widgets/candle_chart.dart       # DrawingTool.vline, _onTap, _movedTo, verticalLines(), verticalLabelRect(), paint steps
├── screens/chart_screen.dart       # tool-vline button, compact drawing row
├── l10n/app_strings.dart           # toolVerticalLine
├── l10n/app_strings_en.dart
└── l10n/app_strings_zh_hant.dart

test/
├── models/drawing_test.dart                 # V1–V3
├── widget/chart_frame_test.dart             # G1–G3
├── widget/vertical_line_test.dart           # P1–P6 (new)
├── widget/vertical_line_flow_test.dart      # F1–F8 and the following of P6 (new)
├── widget/candle_chart_paint_test.dart      # M1 (timing)
├── data/settings_store_test.dart            # vline entries and style key
├── state/app_state_test.dart                # remembered vline style, alertDrawings excludes vline
└── l10n/app_strings_test.dart               # toolVerticalLine in both languages
```

**Structure Decision**: the new kind lives with the others in `drawing.dart`; its geometry in `ChartFrame` beside
`xOfTime()` (one geometry, 009 research D3); its painting in the painter as a pass of its own (research D3); no new file
in `lib/`.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Drawings hit and painted outside the price pane (vertical lines only) | the request and owner's answer 2: the line spans every pane and is selected and moved in any of them | painting inside the price pane only would not reach the sub-panes the request names; selecting in the price pane only was the other option the owner declined |
