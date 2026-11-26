# Format Comparison: Fibonacci Retracement and Text Notes

- Feature: `specs/011-fibonacci-text-drawings/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/drawing-tools.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Eleven ratios and the level formula (FR-003) | found | found | same |
| Non-positive levels hidden | found | found | same |
| Points kept in the order set | found (D2) | found (stored as `first` / `second`) | same; both use `first` / `second` since the design confirmation |
| Equal moments: second tap ignored, tool keeps waiting | found (D8) | found (flow diagram) | same |
| Note text 1–100 characters, trimmed, line breaks | found (D7) | found | legacy leaves the counting unit open |
| Note box readable at the right edge | found (D4) | missing | legacy only states "labels readable at the plot edges" |
| Fibonacci labels kept inside the plot area | found (D3) | missing | legacy has no label placement |
| Edit only for notes, alert only for lines | found | found | same |
| Alert list never shows the new kinds | found | found | same |
| SC-002 with mixed kinds | found (D5, paint test case) | found (test plan) | Spec Kit also plans a label cache |
| `.gitignore` housekeeping | found | found | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Restricting alerts to lines | sealed `LineDrawing` owns the alert; `Drawing.alert` getter kept (D1) | `canAlert` flag on every drawing, extra switch arms | yes | Spec Kit makes FR-008 a type rule; legacy is a smaller change with unreachable arms |
| Note box for hit tests | `noteSize` function passed into the pure `ChartFrame`, `noteRect()` shared (D4) | measurement helper called by both painter and frame | partly | both measure with `TextPainter`; Spec Kit keeps `ChartFrame` free of text layout |
| Editing a note | edit button (D6) | edit button | no | |
| Placing a note | `onPlaceNote(ChartPoint)` callback, page opens the dialog (D6) | page opens the dialog (callback not named) | no | |
| Note length unit | user-perceived characters via `package:characters`, made a direct dependency (D7) | open item | yes | legacy defers it; Spec Kit records a dependency change |
| Fibonacci JSON keys | `a` / `b` (as for trend lines) | `first` / `second` | yes | legacy names are clearer; the owner chose `first` / `second` at design confirmation (2026-11-26), Spec Kit documents updated |
| Note JSON key for the anchor | `at` | `point` | yes | naming only |
| Label layout cache | planned, measured by the paint test (D5) | not mentioned | yes | |
| Two-point placement code shared with trend lines | yes (`_pendingStart`, D8) | implied by the flow | partly | |

Alternatives considered: Spec Kit: 2–3 per decision in research.md (D1–D9) vs Legacy: 2–3 options for three decisions.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/drawing.dart` | yes | yes | |
| `lib/models/alert.dart` | yes | yes | |
| `lib/util/format.dart` (`formatRatio`) | yes | no | |
| `lib/widgets/chart_frame.dart` | yes | yes | |
| `lib/widgets/candle_chart.dart` | yes | yes | |
| `lib/screens/chart_screen.dart` | yes | yes | |
| `lib/screens/alerts_screen.dart` | yes | yes | |
| `lib/state/app_state.dart` | yes | yes | |
| `lib/state/alert_monitor.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `pubspec.yaml` / `pubspec.lock` (`characters`) | yes | no | |
| `.gitignore` | yes | yes | |

Diagrams: the legacy flow diagram shows the selection branch (which buttons appear for which kind) in one picture; the
Spec Kit documents state it as a table in the contract. The legacy component diagram adds a separate measurement
component that the Spec Kit design folds into the painter.

## Effort

- Time or size of each format: Spec Kit about 430 lines over five documents; legacy about 230 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 (2026-11-26): 0 CRITICAL,
  0 HIGH, 4 MEDIUM, 5 LOW, all fixed. C1 (no test for the placement preview) and C2 (flat retracement selectable): the
  legacy test plan misses them too. I1 (FR-010 named a "length hint" text that the design shows as numbers): the legacy
  document repeats the spec wording. A1 (label cache measurement order): legacy has no cache. C3–C6 (far extension
  levels and the price range, a note in the empty area, zoom / scroll, note text after a language switch): not in the
  legacy test plan. I2: a stale note in this document. Round 2 (2026-11-26): no findings.

## Verdict

(Filled in after implementation.)

- Which document predicted the implementation better, and why:
- What the other format caught that this one missed:
- Recommendation:
