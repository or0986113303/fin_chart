# Contract: Vertical Line Drawing Tool

**Feature**: `026-vertical-line-tool` | **Data model**: [../data-model.md](../data-model.md)

The user-facing behaviour the tests hold the app to. Each rule names the test that checks it.

## Model (V)

| Id | Rule | Test |
| --- | --- | --- |
| V1 | `VerticalLine` round-trips through JSON with and without a style; the stored form is `{"id","type":"vline","t"}` (+ `"style"` only when not the default); the time is UTC to the millisecond (FR-004). | `test/models/drawing_test.dart` |
| V2 | Unreadable `t` (missing, not an integer): the entry is skipped; an unreadable style takes the default; an `alert` member is ignored (FR-008). | same |
| V3 | `kind` is `vline`, `alert` is null, `isValid` is true; `moveBy(dt, dp)` changes only the time by `dt`; `withStyle` changes only the style; `DrawingStyle.defaultFor(vline)` is the line default (FR-005, FR-006). | same |

## Geometry (G)

| Id | Rule | Test |
| --- | --- | --- |
| G1 | `slotStartAt(x)` is the start of the candle whose slot holds x; left of the first candle and right of the newest it is the slot start extrapolated by the interval; at a slot's left edge it is that slot (FR-002, owner's answers 1 and 3). | `test/widget/chart_frame_test.dart` |
| G2 | `hitDrawing()` hits a vertical line within 12 px of its x anywhere in the plot: in the price pane and in every sub-pane; outside the plot nothing; the other kinds only in the price pane as before (FR-005, owner's answer 2). | same |
| G3 | Vertical lines are tested before the other kinds and the last one first, so a vertical line over a trend line is the one hit (D5). | same |

## Painting (P)

| Id | Rule | Test |
| --- | --- | --- |
| P1 | Each vertical line in view is one solid line at `xOfTime(time)` from 0 to `plotHeight` (through every pane, whatever their number and order), in `strokeOf()`'s colour and width, painted after the sub-pane contents and before the last price label, so above candles, indicators, sub-pane values and the other drawings; the 025 date lines stay below it (FR-003, edge cases). | `test/widget/vertical_line_test.dart` (recording canvas) |
| P2 | A selected line is wider by 0.8 and has one handle in the price pane; never dashed (FR-005, FR-008). | same |
| P3 | A line whose moment falls inside a candle of the shown interval (placed on a shorter one) stands where that moment falls; a line before the first candle is drawn when that area is in view; a line outside the visible span is not drawn and is kept (US1-2, edge cases). | same |
| P4 | Each line in view has a label on the time axis: in the line's colour with readable text, the text `formatTime(time, withTime: showTime)`, the box shifted to stay inside `0 … chartWidth` at either edge (FR-007, US3). | same |
| P5 | With vertical lines the price range, the sub-pane ranges, the other drawings, alert levels and the crosshair values are the same as without them (FR-009, SC-004). | same |
| P6 | On every interval (15m, 1h, 4h, 1d, 1w) at the smallest and largest zoom each line's x equals `xOfTime(time)`; after a pan, a zoom and a live candle the lines follow the new frame at their moments (SC-002, US1-3). | same (geometry); `test/widget/vertical_line_flow_test.dart` (pan, zoom, live candle) |

## Flows (F)

| Id | Rule | Test |
| --- | --- | --- |
| F1 | `Key('tool-vline')` after `Key('tool-text')`; two taps (tool, price pane) place a line at the start of the candle under the tap, and the tool is released (SC-001, FR-001, FR-002). | `test/widget/vertical_line_flow_test.dart` |
| F2 | A tap in the empty area right of the newest candle or left of the first candle places the line on the extrapolated slot start there (US1-4, owner's answer 3). | same |
| F3 | The line is on every interval of its listing at the same moment, after a restart too, and on no other listing (same pair on another market included) (FR-004, US1-2, US1-5, US1-6, SC-002). | same |
| F4 | A tap on the line in the price pane and in a sub-pane selects it; style and delete are offered, the alert action and note edit are not (FR-005, FR-008, US2-1). | same |
| F5 | A drag of the selected line in the price pane and in a sub-pane moves it sideways one slot at a time and stores the new moment on release; a drag in a sub-pane away from any line pans the chart, a long press shows the crosshair; while a line is moved the view does not pan and no crosshair shows (US2-2, US2-3, edge cases). | same |
| F6 | The style sheet restyles the line (four line sizes) and the next vertical line starts with that style; delete removes it for good (FR-006, US2-4, US2-5). | same |
| F7 | The tool's tooltip reads in Traditional Chinese and English (FR-010). | same |
| F8 | The drawing row fits without overflow at 360 px wide with a horizontal line selected and with a note selected (D7). | same |
| F9 | Existing drawing flows (horizontal lines, trend lines, Fibonacci, notes, alerts, styles) keep passing unchanged. | `test/widget/app_flow_test.dart` (unchanged; run by every phase's `scripts/check.sh`, no task of its own) |

## Performance (M)

| Id | Rule | Test |
| --- | --- | --- |
| M1 | 50 vertical lines with their labels add at most 2 ms per paint on 1 000 candles (median, run alone) (FR-011, SC-003). | `test/widget/candle_chart_paint_test.dart` |

## Not in scope

Alerts or reminders on vertical lines, typing a date by hand, labels other than the time axis label, placing a line by
tapping a sub-pane (only selecting and moving work there), rays, channels.
