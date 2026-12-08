# Format Comparison: Vertical Line Drawing Tool

- Feature: `specs/026-vertical-line-tool/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/vertical-line.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Fifth tool, one tap places a line (FR-001, FR-002) | found (F1) | found | |
| Snapped to the slot start, before the first and after the newest candle (owner 1, 3) | found, the slot rule fixed (D2, G1, F2) | found, rule in words | Spec Kit names how a move snaps (line x + finger dx) |
| Through every pane, above the pane contents (FR-003) | found, paint position fixed (D3, P1) | found (flow) | |
| Per listing, every interval, restart (FR-004) | found (F3) | found | |
| Select / move in any pane, sub-pane gestures kept (FR-005, owner 2) | found (D5, G2, F4, F5) | found | |
| Style, remembered style, delete (FR-006) | found (F6) | found | |
| Moment on the time axis (FR-007) | found, format and time zone decided (D4, P4) | open item (time zone) | both found the local / UTC mismatch; Spec Kit decided it and changed the spec |
| No alert (FR-008) | found by type (D1, V2) | found | |
| Nothing else changes (FR-009, SC-004) | found (P5, F9) | found (test plan) | |
| Both languages (FR-010) | found (D8, F7) | found | |
| 2 ms for 50 lines (SC-003) | found (D9, M1) | found | |
| Drawing row on a 360 px phone | found, compact density, a rule (D7, F8) | found as a concern, no decision | not in the spec; both formats raised it from the code |
| Tap order where a vertical line crosses another drawing | decided: vertical lines first (D5, G3) | open item | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Model | `VerticalLine extends Drawing`, type `vline`, `t` | same | no | |
| Painting | one pass after the sub-panes under a plot clip | same (option B) | no | |
| Hit test | widened `hitDrawing()`, vertical lines first | widened, order open | slightly | |
| Snap function | `ChartFrame.slotStartAt(x)` | `candleStartAt(x)` | name only | |
| Label | `formatTime()` like the axis (local) | open | yes | |
| Icon | the horizontal line glyph turned upright | open | yes | |
| Narrow phones | compact density for the drawing row | open | yes | |

Alternatives considered: Spec Kit: 2–3 per decision in `research.md` (D1–D7) vs Legacy: 3 options for the overall
structure (per-pane segments, one pass, a separate list of marked moments).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/drawing.dart` | yes | yes | |
| `lib/widgets/chart_frame.dart` | yes | yes | |
| `lib/widgets/candle_chart.dart` | yes | yes | |
| `lib/screens/chart_screen.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `lib/state/app_state.dart`, `lib/data/settings_store.dart` | no change | no change ("check") | |
| tests: `drawing_test`, `chart_frame_test`, `vertical_line_test`, `vertical_line_flow_test` (new), `candle_chart_paint_test`, `settings_store_test`, `app_state_test`, `app_strings_test` | yes, each named | kinds of tests, no files | |
| `specs/architecture.md`, `CLAUDE.md`, `README.md`, `specs/README.md` | yes | no | |

Diagrams: the legacy flow diagram shows tap, drag and paint in one picture, including the order "vertical lines before
other drawings" as a decision point; the Spec Kit documents state the same in prose (D3, D5) and fix the values (12 px,
16 px label, compact density) the legacy document leaves open.

## Effort

- Time or size of each format: Spec Kit about 5 documents and 10 decisions (research, data model, contract with 23
  rules, quickstart, plan); legacy one document of about a third of that size with three open items.
- Issues found by `/speckit-analyze` (first round, 2026-12-08; seven, none critical or high, all fixed): E1 lines
  following pans, zooms and live candles (spec US1-3) without a contract rule or test (now P6, T008); E2 SC-002 "every
  interval and zoom" tested on two intervals only (T007 now covers all five); U1 no check that moving a line never pans
  (T015); I1 FR-010 naming a "description" text that no design has; I2 `verticalLines()` bounds worded differently in
  data-model.md and T007; C1 T005's unsnapped stand-in move not marked as such; C2 F9 without a task of its own (now
  noted as covered by every phase's check). The legacy document caught none of them; its test plan also lacks the
  following-the-view case.

## Verdict

(after implementation)
