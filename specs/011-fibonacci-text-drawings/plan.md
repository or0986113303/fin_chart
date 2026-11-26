# Implementation Plan: Fibonacci Retracement and Text Notes

**Branch**: `011-fibonacci-text-drawings` | **Date**: 2026-11-26 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/011-fibonacci-text-drawings/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Two more drawing tools on the price pane, built on the 009 drawing model and geometry: a Fibonacci retracement (two
points, eleven derived levels with ratio and price labels) and a text note (one anchor point and a short text entered
in a dialog). Both belong to the symbol, show on every interval, move and delete like the existing drawings, and never
carry an alert.

- **Model** (D1, D2): `Drawing` gains `FibRetracement` (points kept in the order set; `levels` derived by the FR-003
  formula, non-positive prices left out) and `TextNote` (anchor and text, at most 100 characters counted like the text
  field, D7). A sealed `LineDrawing` between `Drawing` and the two line kinds holds the alert, so alerts are restricted
  to lines by type; `Drawing.alert` stays as a getter (null for the new kinds).
- **Geometry** (D3, D4): `hitDrawing()` learns Fibonacci points, levels and notes; a note's box comes from
  `ChartFrame.noteRect()` with a `noteSize` function supplied by the painter, so painting and hit tests share it.
- **Chart** (D5, D8): the painter draws levels, labels and note boxes through a bounded label layout cache; the
  two-point placement of trend lines is shared with the Fibonacci tool, with a preview of the levels.
- **Page** (D6, D7): two more tool buttons; a note dialog for placing and editing; the alert button only for lines, an
  edit button only for notes.
- **Storage** (D9): two new entry types in the existing `drawings.<SYMBOL>` list; existing entries unchanged.
- **Housekeeping**: the pending `.gitignore` lines for `.widget_preview/` are committed with this feature.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`,
`flutter_local_notifications`; **`characters`** becomes a direct dependency (Dart team package, already locked as a
transitive dependency of Flutter at the same version; the pure model counts note length in user-perceived characters
like the text field; Constitution IV reason in research D7)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; no new key, entry types `fib` and `text` in
`drawings.<SYMBOL>` (D9)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check); readability of
labels and the dialog with the on-screen keyboard by hand (quickstart)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: SC-002 — 50 drawings of mixed kinds (up to 550 Fibonacci labels) add at most 2 ms per `paint`
(second case of the 009 paint test); label layouts cached across frames (D5)

**Constraints**:
- Existing drawings, alerts and their stored form unchanged (FR-011); gestures without a tool unchanged.
- Drawings never change the visible price range (009 D3).
- Text in a `CustomPainter` is laid out with `TextPainter`; the note box must be measured the same way for hit tests.

**Scale/Scope**:
- Changed: `lib/models/drawing.dart`, `lib/models/alert.dart`, `lib/util/format.dart`, `lib/widgets/chart_frame.dart`,
  `lib/widgets/candle_chart.dart`, `lib/screens/chart_screen.dart`, `lib/screens/alerts_screen.dart`,
  `lib/state/app_state.dart`, `lib/state/alert_monitor.dart`, `lib/l10n/app_strings*.dart` (5 texts), `pubspec.yaml`,
  `pubspec.lock` (dependency kind only), `.gitignore`.
- No new screen, route, store key or package code.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `011-fibonacci-text-drawings`; Design Delta below is complete; design confirmed by the user before implementation | pass (design confirmed by the owner on 2026-11-26, with Fibonacci JSON keys `first` / `second` and the `characters` dependency approved) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: levels, validity, JSON, `formatRatio()`, hit tests and note boxes are pure; state through `AppState` tests; flows by widget tests; paint cost measured (research D10) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: D1 keeps `Drawing.alert` readable so no existing test changes; the paint test gains a case |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass: `characters` (Dart team, already locked) made direct, reason in research D7; no new package code |

Post-design re-check (after Phase 1): unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram, "Painting the chart", "Placing and moving a drawing",
class diagrams, Stored Data, Decision Log), `specs/009-chart-drawings-alerts/` (spec, research D1–D5 and D11, data model,
contract), `specs/007-per-symbol-settings/` ("Reset this chart" leaves drawings alone)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `Drawing` model with two kinds; `ChartFrame` with `hitDrawing()`; painter draws lines; tool row with two tools, alert and delete | same components; two more kinds, a note box measurement passed into `ChartFrame`, four tools, edit button, note dialog | no file added or removed; files listed under Scale/Scope changed |
| Flows | "Placing and moving a drawing": one tap (horizontal line) or two taps (trend line) → `onPlace` → `addDrawing()`; drag on the selected drawing → `onMove` | two-tap flow shared with Fibonacci (preview of levels); text tool: tap → `onPlaceNote` → dialog → `addDrawing()`; edit: `drawing-edit` → dialog → `updateDrawing()`. Alert flow unchanged, lines only | `CandleChart._onTap()`, `_preview()`, `_movedTo()`; `ChartScreen` tool row and dialog |
| Classes | `sealed Drawing` (id, alert, `withAlert()`) ← `HorizontalLine`, `TrendLine`; `alertLevel(Drawing)`; `DrawingTool { hline, trend }` | `sealed Drawing` (id, abstract `alert` getter) ← `sealed LineDrawing` (alert, `withAlert()`) ← `HorizontalLine`, `TrendLine`; `Drawing` ← `FibRetracement`, `TextNote`; `fibRatios`; `alertLevel(LineDrawing)`; `formatRatio()`; `ChartFrame.noteSize` / `noteRect()`; `DrawingTool { hline, trend, fib, text }`; `CandleChart.onPlaceNote`; `AppState.alertDrawings` typed with `LineDrawing`; `_NoteDialog` | members as in data-model.md; `AlertMonitor` and `AlertsScreen` switch on `LineDrawing` (same two arms) |
| Stored data | `drawings.<SYMBOL>` `"v": 1` with `hline` / `trend` entries | same key and version; new entry types `fib` (`first`, `second`, as set) and `text` (`at`, `text`) | `Drawing.fromJson()` / `toJson()`; `SettingsStore` code unchanged; older builds skip the new types (downgrade loses them, D9) |

**Conflicts with the current design**: none. The 009 rule "an alert lives inside its drawing" is narrowed to "inside
its line" (D1); this follows the spec (FR-008) and changes no behaviour of the existing kinds.

**`specs/architecture.md` update required**: yes — component diagram (drawing model and tool row labels), "Painting the
chart" (Fibonacci levels and notes, label cache), "Placing and moving a drawing" (Fibonacci and the note dialog), the
`Drawing` class diagram (`LineDrawing`, `FibRetracement`, `TextNote`), `ChartFrame` / `CandleChart` / `ChartScreen`
members, Stored Data (`drawings.<SYMBOL>` entry types), Decision Log. Also `CLAUDE.md` (tree entries for `drawing.dart`,
`chart_frame.dart`, `format.dart`, `chart_screen.dart`; "Drawings and alerts" convention; Roadmap) and the
`specs/README.md` index.

## Project Structure

### Documentation (this feature)

```text
specs/011-fibonacci-text-drawings/
├── spec.md
├── plan.md              # This file
├── research.md          # D1–D10
├── data-model.md
├── quickstart.md
├── contracts/
│   └── drawing-tools.md
├── checklists/
│   └── requirements.md
├── tasks.md             # /speckit-tasks (not created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/
│   ├── drawing.dart          # LineDrawing, FibRetracement, TextNote, fibRatios, JSON
│   └── alert.dart            # alertLevel(LineDrawing, ...)
├── state/
│   ├── app_state.dart        # alert members restricted to LineDrawing
│   └── alert_monitor.dart    # switch on LineDrawing
├── screens/
│   ├── chart_screen.dart     # tool-fib, tool-text, drawing-edit, _NoteDialog
│   └── alerts_screen.dart    # switch on LineDrawing
├── widgets/
│   ├── chart_frame.dart      # noteSize, noteRect(), hitDrawing() for the new kinds
│   └── candle_chart.dart     # DrawingTool.fib / text, _pendingStart, onPlaceNote, painting, label cache
├── util/format.dart          # formatRatio()
└── l10n/app_strings*.dart    # toolFibonacci, toolText, noteAddTitle, noteEditTitle, noteHint

test/
├── models/drawing_test.dart          # new kinds: JSON, validity, levels, moves
├── models/alert_test.dart            # unchanged results with LineDrawing
├── util/format_test.dart             # formatRatio()
├── state/app_state_test.dart         # new kinds stored; alerts refused for them
├── widget/chart_frame_test.dart      # hitDrawing for Fibonacci and notes, noteRect
├── widget/candle_chart_paint_test.dart  # SC-002 with mixed kinds
└── widget/app_flow_test.dart         # Fibonacci and note flows
```

**Structure Decision**: no new file in `lib/`; the new kinds live with the existing ones in `drawing.dart` (one sealed
hierarchy), their geometry in `chart_frame.dart`, their painting in `candle_chart.dart`. Tests extend the existing test
files of those units.

## Complexity Tracking

No constitution violations.
