# Implementation Plan: Colour and Size of Drawings

**Branch**: `013-drawing-color-size` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/013-drawing-color-size/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Every drawing gets a `DrawingStyle` (an ARGB colour from 9 offered colours and a size step 0–3: line widths 1.2 / 2 /
3 / 4, note text sizes 10 / 12 / 14 / 18); the defaults are today's look. A `drawing-style` button, shown with the
other actions of a selected drawing, opens a sheet of swatches and size samples that apply at once. `AppState` gives a
new drawing the style last chosen for its kind and remembers it app-wide (`drawingStyles`). The painter takes colour,
width and dash from one helper: a waiting alert dashes the line in its own colour instead of turning it amber. The
preview of an unfinished drawing already uses the remembered style (`CandleChart.newDrawingStyle`), and a horizontal
line's axis price box takes the line's colour with black or white text by contrast. The style is stored with the
drawing only when it differs from the default, so existing data is unchanged. Research: [research.md](research.md)
D1–D11 (D10, D11 added after the legacy design comparison); contract:
[contracts/drawing-style.md](contracts/drawing-style.md).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `characters`; no new package

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: `drawings.<SYMBOL>` gains an optional `style`
per drawing; new key `drawingStyles`

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: 50 drawings in mixed styles add at most 2 ms per paint (SC-004, as in 009 / 011)

**Constraints**: drawings store UTC moments and prices only (009); gestures and painting share `ChartFrame` (011
research D4); no CJK outside the text resource

**Scale/Scope**: models (`drawing.dart`), data (`settings_store.dart`), state (`app_state.dart`), painter
(`candle_chart.dart`), screen (`chart_screen.dart`), `AppStrings` (3 files); tests in models, data, state, widget

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass (design confirmed by the user on 2026-11-28) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); manual checks only supplement | pass: model and store tests, state tests for both rules, the painter helper `strokeOf()` and `noteBoxSize()`, widget flows for the sheet and restarts, the paint-cost test; wrappers: no new wrapper (research D8) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: no existing test asserts the colours or sizes that change (quickstart) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A |

Post-design re-check: unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram: models / painter / chart screen; "Placing and
moving a drawing" flow; Stored Data; Decision Log), `specs/009-chart-drawings-alerts/` (drawings, alerts, stored JSON),
`specs/011-fibonacci-text-drawings/` (Fibonacci and notes, `noteBoxSize`, label cache, `LineDrawing`)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | drawings in one colour and width; the selected drawing's actions edit / alert / delete | + style: `DrawingStyle` in the model, a style action and sheet in the chart screen, remembered styles in `AppState` / `SettingsStore` | `lib/models/drawing.dart`, `lib/data/settings_store.dart`, `lib/state/app_state.dart`, `lib/widgets/candle_chart.dart`, `lib/screens/chart_screen.dart`, `lib/l10n/app_strings*.dart` changed |
| Flows | place: tool → tap → `addDrawing()`; select → actions | place: `addDrawing()` applies the kind's remembered style; select → `drawing-style` → sheet → `setDrawingStyle()` (restyles, remembers, saves); choosing a tool now clears the selection | new flow "Styling a drawing" |
| Classes | sealed `Drawing` (id, alert getter), `LineDrawing`, four kinds; `CandleChartPainter.drawingColor`, `alertColor`, `noteFontSize` | + `DrawingKind`, `DrawingStyle`, `Drawing.style` / `kind` / `withStyle()`; `CandleChartPainter.strokeOf()`, `labelTextOn()` (axis price box text); `CandleChart.newDrawingStyle` (preview);
`noteFontSize` replaced by `noteFontSizes`; `alertColor` for the axis mark only; `AppState.drawingStyleFor()` / `setDrawingStyle()`; `_StyleSheet` | as listed |
| Stored data | `drawings.<SYMBOL>` (versioned JSON, 009 / 011) | + optional `style` per drawing (only when not default); new key `drawingStyles` (`"v": 1`) | compatible both ways: old data loads as default; old builds ignore `style` |

**Conflicts with the current design**: one, intended by the spec: 009 painted a line with a waiting alert in amber;
now it keeps its colour and only the dash (and the axis mark) shows the alert (US3).

**`specs/architecture.md` update required**: yes: component diagram (style sheet, `DrawingStyle`), the drawing flow
(style applied on placing; restyling), Stored Data (`style`, `drawingStyles`), Decision Log (013). `CLAUDE.md`:
"Architecture" lines of `drawing.dart`, `settings_store.dart`, `app_state.dart`, `candle_chart.dart`, `chart_screen.dart`,
and "Drawings and alerts" (the dashed own-colour alert). `specs/README.md`: index entry.

## Project Structure

### Documentation (this feature)

```text
specs/013-drawing-color-size/
├── plan.md              # This file
├── research.md          # D1–D11
├── data-model.md        # DrawingKind, DrawingStyle, stored data, AppState members
├── quickstart.md        # verification
├── contracts/
│   └── drawing-style.md # UI keys, painting table, stored JSON
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/drawing.dart          # DrawingKind, DrawingStyle, style on every drawing, JSON
├── data/settings_store.dart     # drawingStyles key
├── state/app_state.dart         # drawingStyleFor(), addDrawing() style, setDrawingStyle()
├── widgets/candle_chart.dart    # strokeOf(), labelTextOn(), styled painting, note size from the style, newDrawingStyle preview
├── screens/chart_screen.dart    # drawing-style action, _StyleSheet
└── l10n/app_strings.dart, app_strings_en.dart, app_strings_zh_hant.dart

test/
├── models/drawing_test.dart
├── data/settings_store_test.dart
├── state/app_state_test.dart (or the drawings state test file)
└── widget/ (drawing_stroke_test.dart (new: strokeOf, labelTextOn, noteBoxSize), chart_frame_test.dart,
    candle_chart_paint_test.dart, app_flow_test.dart)
```

**Structure Decision**: no new source file; the style sheet is a private widget of `chart_screen.dart` like
`_NoteDialog`.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations.
