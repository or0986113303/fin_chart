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
| `lib/models/drawing.dart` | yes | yes | yes (`VerticalLine`, `DrawingKind.vline`, the `vline` case of `fromJson()`) |
| `lib/widgets/chart_frame.dart` | yes | yes | yes (`slotStartAt()`, `inPlot()`, `hitDrawing()`) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes (tool, tap, move, `verticalLines()`, `verticalLabelRect()`, two paint steps, two sealed switch cases) |
| `lib/screens/chart_screen.dart` | yes | yes | yes (the button and the compact row) |
| `lib/l10n/app_strings*.dart` | yes | yes | yes |
| `lib/state/app_state.dart`, `lib/data/settings_store.dart` | no change | no change ("check") | no change (both handle drawings and styles by kind) |
| tests: `drawing_test`, `chart_frame_test`, `vertical_line_test`, `vertical_line_flow_test` (new), `candle_chart_paint_test`, `settings_store_test`, `app_state_test`, `app_strings_test` | yes, each named | kinds of tests, no files | yes, exactly these; two existing tests gained a vertical line in their per-kind fixtures (`drawing_test` "the kind matches the JSON type", `app_state_test` "every kind is remembered"), assertions unchanged |
| `specs/architecture.md`, `CLAUDE.md`, `README.md`, `specs/README.md` | yes | no | yes |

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

- Implementation (2026-12-08): 30 tasks in one session, no rework of the design. Problems met were in tests, not in
  the plan: two existing per-kind fixtures needed a vertical line once `DrawingKind` grew (the assertions stayed); three
  new tests had wrong premises (a drag shorter than the gesture slop, slot arithmetic off by one, and a rect selector
  that later also caught the new axis label); and the 011 Fibonacci timing case of `candle_chart_paint_test.dart`
  failed once by 7 µs under the load of the full suite (2007 / 2000 µs; alone about 630 µs), passed on a rerun without
  any change. That file's timing cases run with the other tests rather than alone; moving them to the timing run is
  left to the owner (it changes how an existing check runs).
- Measured: 50 vertical lines with labels add about 0.25 ms per paint on 1 000 candles (limit 2 ms).

## Verdict

The Spec Kit documents predicted the implementation exactly: every file in the scope table changed as listed and no
other did; the members of data-model.md are the code's names; the two decisions the spec left open (the label's time
zone, D4; the narrow drawing row, D7) were settled before any code and needed no change. The legacy document predicted
the same files and the same structure (its option B) but left the icon, the label's time zone and the tap order open,
and its test plan missed the "following the view" case that `/speckit-analyze` added. As in 025, for a feature that
extends an existing pattern both formats reach the same design; Spec Kit's advantage is the fixed values, the contract
rules and the test inventory, which is where the analysis rounds found and closed gaps.
