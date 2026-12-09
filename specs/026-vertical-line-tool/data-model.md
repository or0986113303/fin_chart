# Data Model: Vertical Line Drawing Tool

**Feature**: `026-vertical-line-tool` | **Date**: 2026-12-08 | **Research**: [research.md](research.md)

## VerticalLine (`lib/models/drawing.dart`, a `Drawing`)

| Field | Type | Rule |
| --- | --- | --- |
| `id` | `String` | `d<n>` like every drawing; `''` until `AppState.addDrawing()` assigns one |
| `time` | `DateTime` | the marked moment, always UTC (`toUtc()` in the constructor), millisecond precision |
| `style` | `DrawingStyle` | colour and size step; default `DrawingStyle.lineDefault` |

| Member | Result |
| --- | --- |
| `kind` | `DrawingKind.vline` |
| `alert` | always null (D1) |
| `isValid` | always true (no price to check) |
| `withId(id)`, `withStyle(style)`, `copyWith({id, time, style})` | the same line with that field changed |
| `moveBy(dt, dp)` | `time + dt`; `dp` ignored |
| `toJson()` | `{"id", "type": "vline", "t": <UTC ms>}` plus `"style"` when not the default |
| `==`, `hashCode`, `toString()` | by id, time and style |

`Drawing.fromJson()` reads `type: "vline"` with an integer `t`; an unreadable `t` skips the entry (as an unreadable
point does for the other kinds); an unreadable style takes the default; an `alert` member is ignored.

## DrawingKind / DrawingStyle

| Member | Change |
| --- | --- |
| `DrawingKind` | new value `vline` (after `text`); its name is the JSON type and the `drawingStyles` key |
| `DrawingStyle.defaultFor(vline)` | `lineDefault` (only `text` uses `noteDefault`) |

The style sheet offers line widths (`lineWidths`) for every kind except notes, so `vline` gets the four line sizes.

## ChartFrame (`lib/widgets/chart_frame.dart`)

| Member | Rule |
| --- | --- |
| `DateTime slotStartAt(double x)` | `i = floor(slot at x)`; `0 ≤ i < count`: `candles[i].time`; `i < 0`: `candles.first.time + interval × i`; `i ≥ count`: `candles.last.time + interval × (i − (count − 1))`; UTC (D2) |
| `bool inPlot(Offset p)` | `0 ≤ p.dx ≤ chartWidth` and `0 ≤ p.dy ≤ layout.plotHeight` |

`hitDrawing(drawings, p, f)` (D5): null outside `inPlot`; vertical lines first, the last one first, hit when
`|p.dx − xOfTime(time)| ≤ tolerance` (`end` null); then, only when `f.inPricePane(p)`, the other kinds as before.

## Chart (`lib/widgets/candle_chart.dart`)

| Class | Member | Rule |
| --- | --- | --- |
| `DrawingTool` | `vline(DrawingKind.vline)` | the fifth tool |
| `_CandleChartState` | `_onTap` | `DrawingTool.vline`: in the price pane, `onPlace(VerticalLine(time: f.slotStartAt(p.dx)))` |
| `_CandleChartState` | `_movedTo` | `VerticalLine`: `time = f.slotStartAt(f.xOfTime(original.time) + to.dx − from.dx)` |
| `CandleChartPainter` | `verticalLines(Size)` | `List<({VerticalLine line, double x})>` of the lines whose x lies within the plot (± their stroke width), in drawing order; used by `paint()` and the tests |
| `CandleChartPainter` | `verticalLabelRect(Size, VerticalLine)` | the label box on the time axis: 16 px high at `plotHeight + 3`, centred at x, shifted into `0 … chartWidth` |
| `CandleChartPainter` | paint step | after the sub-panes, before the last price label: lines under one clip of the plot; after the time axis labels: their labels (D3, D4) |

## Screen (`lib/screens/chart_screen.dart`)

| Member | Rule |
| --- | --- |
| tool button | `Key('tool-vline')` after `tool-text`, tooltip `toolVerticalLine`, upright `horizontal_rule` glyph (D6) |
| tool row | compact visual density so 8 buttons fit in 360 px (D7) |
| selection actions | style and delete only (not a `LineDrawing`, not a `TextNote`) |

## Texts (`AppStrings`, both languages)

| Member | English |
| --- | --- |
| `toolVerticalLine` | `Vertical line` |

## Stored data

| Key | Change |
| --- | --- |
| `drawings.<SYMBOL>` | entries may be `{"id":"d5","type":"vline","t":1733616000000}` (+ `"style"`); other entries unchanged. Earlier versions skip the unknown type (and drop it when they next save that symbol's drawings) |
| `drawingStyles` | may hold `"vline":{"color":…,"size":…}` |

No new key; nothing is migrated.
