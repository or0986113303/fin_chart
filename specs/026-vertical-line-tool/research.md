# Research: Vertical Line Drawing Tool

**Feature**: `026-vertical-line-tool` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

The owner answered the three open questions on 2026-12-08 (snap to candle starts; select and move in any pane the line
crosses; allowed before the first candle). The decisions below settle how.

## D1. The model: a fifth drawing kind without an alert

**Decision**: `final class VerticalLine extends Drawing` in `lib/models/drawing.dart`, with `time` (a UTC moment) and
`style`; `DrawingKind.vline` (JSON type `vline`); `alert` is always null; `isValid` is true for every moment (a line has
no price); `moveBy(dt, dp)` moves the time by `dt` and ignores `dp`. Stored as `{"id":"d5","type":"vline","t":<UTC ms>}`
plus `"style"` only when not the default (013 research D5). `DrawingStyle.defaultFor(vline)` is the line default (drawing
blue, size 0).

**Rationale**: CLAUDE.md "Drawings and alerts": "a new kind without alerts extends `Drawing` directly"; only
`LineDrawing` carries alerts, so the alert action, `alertDrawings` and `AlertMonitor` exclude it by type (FR-008) without
a check of their own. One field `t` like `ChartPoint`'s `t` keeps the JSON readable.

**Alternatives considered**: a `LineDrawing` with the alert disabled (the type system would no longer keep alerts off
it); a `ChartPoint` with an unused price (a price that means nothing would be stored and moved).

## D2. Snapping to slot starts

**Decision**: `ChartFrame.slotStartAt(double x)`: the slot under `x` is `u = slotAt(x)`, `i = u.floor()`; for
`0 ≤ i < count` the start of candle `i`, before the first candle `first.time + i × interval`, after the newest
`newest.time + (i − (count − 1)) × interval`. Placing uses `slotStartAt(tap.dx)`; a move uses
`slotStartAt(xOfTime(original.time) + (pointer.dx − down.dx))`, so the line jumps one slot at a time and a line placed
on another interval snaps to this interval's slots once it is moved.

**Rationale**: owner's answer 1. The slot grid is the one `xOfTime()` / `timeAt()` already use (009 research D3: one
geometry for painting and gestures), extended past both ends by the interval as `_timeOfSlot()` does (owner's answer 3).

**Alternatives considered**: rounding `timeAt(x)` to the interval (wrong for weekly candles not starting on the epoch
week and for sources whose candles skip gaps); snapping to the nearest start instead of the slot under the finger (a
tap on the right half of a candle would jump to the next one).

## D3. Painting: through every pane, above the pane contents

**Decision**: vertical lines are painted in a pass of their own after the sub-pane loop and before the last price label,
clipped to `0 … chartWidth × 0 … plotHeight`: a solid line from `0` to `plotHeight` at `xOfTime(time)` in
`strokeOf(line, selected)` (013: colour, width by size step, +0.8 when selected; never dashed, no alert), and when
selected a handle at the middle of the price pane. The price pane's drawing pass skips them. Not drawn when the x lies
outside the plot by more than the stroke width.

**Rationale**: FR-003 asks for the line above candles, indicators and sub-pane values; the per-pane clips of the price
pane and the sub-panes would cut a line drawn inside either. One pass after both, under one clip of the whole plot,
reaches every pane once. 025's date lines are painted before the clips (behind everything), so a hand-placed line at the
same moment is on top (spec edge case).

**Alternatives considered**: painting a segment inside each pane's clip (as many passes as panes, and the price pane's
drawing order would interleave with the sub-panes); painting with the other drawings inside the price clip (the line
would stop at the price pane).

## D4. The time axis label

**Decision**: for each vertical line whose x lies in `0 … chartWidth`, a box 16 px high on the time axis
(`plotHeight + 3`) in the line's colour with `labelTextOn(colour)` text, centred at x and shifted to stay within
`0 … chartWidth`, painted after the time axis labels so it covers them. The text is `formatTime(time, withTime:
showTime)`, the format of the time axis labels themselves.

**Rationale**: the axis labels are formatted by `formatTime()`, which shows the device's local time; a UTC label next to
them would read up to a day apart (eight hours in Taiwan) for the same position. The label belongs to the axis, so it
follows the axis. This changes the spec's "in UTC" for FR-007 and US3 to "in the form of the time axis labels"; the stored
moment stays UTC (spec Assumptions).

**Alternatives considered**: UTC with a `UTC` suffix (wider box, and still disagrees with the axis below); no label (US3
is part of the spec).

## D5. Hit testing in every pane

**Decision**: `hitDrawing()` accepts a point anywhere in the plot (`0 … chartWidth × 0 … plotHeight`). Vertical lines are
tested first, the last one first, within the tolerance (12 px) of their x; then, only when the point is in the price
pane, the other drawings as today. Outside the plot: null.

**Rationale**: owner's answer 2 (any pane the line crosses). Vertical lines are painted above the other drawings (D3),
so testing them first keeps "the drawing on top is the one tapped" true for what the user sees. Taps, the selected
drawing's drag (`_dragOnSelected()`) and the delete / style actions all go through `hitDrawing()`, so the sub-panes need
no gesture code of their own; a drag that does not start on the selected line still pans, and the price drag (022) stays
limited to the price pane rows (FR-005, spec scenario US2-3).

**Alternatives considered**: list order across all kinds (a line drawn earlier but painted on top could not be tapped
where it crosses a later trend line); a separate hit function for sub-panes (two places to keep in step).

## D6. Placing and the tool row

**Decision**: `DrawingTool.vline(DrawingKind.vline)`; `_onTap` places `VerticalLine(time: f.slotStartAt(p.dx))` for a tap
in the price pane (FR-002; the other tools place there too) through `onPlace`, which releases the tool as for the
horizontal line. Button `Key('tool-vline')` after `tool-text`; its icon is the horizontal line tool's glyph
(`Icons.horizontal_rule`) turned a quarter (`RotatedBox(quarterTurns: 1)`); tooltip `AppStrings.toolVerticalLine`.

**Rationale**: the same glyph turned upright is the clearest sign of "the vertical sibling of the horizontal line" and
needs no asset (Constitution IV; TradingView icons are not to be copied, CLAUDE.md).

**Alternatives considered**: a new SVG asset (an asset for one glyph); `Icons.height` (a double arrow, reads as
"height"); `Icons.vertical_split` (reads as a layout).

## D7. Fitting the tool row on a narrow phone

**Decision**: the tool row's icon buttons use `VisualDensity.compact` when the row would not fit at the standard 48 px
(5 tools + the selected drawing's up to 3 actions = 8 buttons = 384 px > 360 px): with compact density each button is
40 px (8 × 40 = 320 px). Contract rule T5 checks that the row fits without overflow at 360 px wide with a horizontal
line selected (the widest case: alert, style, delete) and with a note selected (edit, style, delete).

**Rationale**: 360 dp is a common Android width; before this feature the row needed 7 × 48 = 336 px. Compact density
keeps every action one tap away and the touch target at 40 dp (above the 32 dp minimum of `VisualDensity.compact`).

**Alternatives considered**: a scrolling row (actions can hide off screen); moving the actions into a menu (one more tap
for every delete and style change).

## D8. Texts

| Member | English | Traditional Chinese (resource) |
| --- | --- | --- |
| `toolVerticalLine` | `Vertical line` | the zh-Hant resource text for "vertical line" |

No other new text: style, delete and the style sheet are shared with the other kinds; the alert action is not shown.

## D9. Cost

**Decision**: 50 vertical lines on 1 000 candles with their axis labels add at most 2 ms per paint (SC-003, as 009 /
011 / 013), measured as in `candle_chart_paint_test.dart` (median after a warm-up, timing tests run alone). Labels go
through `labelLayout()` (cached).

## D10. Tests and wrappers

- `test/models/drawing_test.dart`: `VerticalLine` JSON round trip (with and without style), unreadable `t`, `moveBy`,
  `withStyle`, `isValid`, `kind`, no alert, ids.
- `test/widget/chart_frame_test.dart`: `slotStartAt()` inside, before the first and after the newest candle, at slot
  edges; `hitDrawing()` for vertical lines in the price pane and the sub-panes, outside the plot, order with other kinds.
- `test/widget/vertical_line_test.dart` (new): painting through every pane above the pane contents, label on the axis
  and its clamping, handle when selected, no dash, nothing else changes.
- `test/widget/vertical_line_flow_test.dart` (new): place in two taps, snap, every interval, restart, other listings,
  select and drag in the price pane and in a sub-pane, sub-pane gestures away from lines, style and remembered style,
  delete, no alert action, before the first candle, both languages, the tool row at 360 px.
- `test/widget/candle_chart_paint_test.dart`: SC-003 case for 50 vertical lines (timing).
- `test/data/settings_store_test.dart`: `drawings.<SYMBOL>` with a `vline` entry; `drawingStyles` with `vline`.
- `test/state/app_state_test.dart`: `addDrawing()` applies the remembered `vline` style; `alertDrawings` excludes them.

No new thin wrapper: nothing touches a plugin, a service or a platform selector.
