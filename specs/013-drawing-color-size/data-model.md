# Data Model: Colour and Size of Drawings

**Feature**: `013-drawing-color-size` | **Date**: 2026-11-28

## DrawingKind (new enum, `lib/models/drawing.dart`)

`hline`, `trend`, `fib`, `text`: the JSON type names of 009 / 011. `Drawing.kind` returns it.

## DrawingStyle (new, `lib/models/drawing.dart`, immutable, pure)

| Field | Type | Rule |
| --- | --- | --- |
| `color` | int (ARGB) | one of `drawingColors`; anything else reads as the kind's default colour |
| `size` | int | step index 0–3: `lineWidths[size]` for hline / trend / fib, `noteFontSizes[size]` for text; outside 0–3 reads as the kind's default size |

- `DrawingStyle.defaultFor(DrawingKind)`: colour `0xFF42A5F5`; size 0 for hline / trend / fib, 1 for text.
- `toJson()` → `{"color": int, "size": int}`; `fromJson(json, kind)` → a style, each unreadable part replaced by the
  kind's default (never null).
- `==` / `hashCode` on both fields.

Constants: `drawingColors` (9: `0xFF42A5F5`, then `IndicatorConfig.palette`), `lineWidths` (1.2, 2, 3, 4),
`noteFontSizes` (10, 12, 14, 18) (research D2).

## Drawing (changed)

- Every subclass (`HorizontalLine`, `TrendLine`, `FibRetracement`, `TextNote`) gains `style` (default
  `DrawingStyle.defaultFor(kind)`), carried by `copyWith`, `withId`, `withAlert`, `moveBy`, `withEnd`, `withText`, and
  part of `==` / `hashCode`.
- `withStyle(DrawingStyle)`: the same drawing with only the style changed (id, points, price, text, alert unchanged;
  FR-009).
- JSON: `"style"` written only when it differs from the kind's default; `fromJson` reads it with
  `DrawingStyle.fromJson(json['style'], kind)`.

## Remembered styles (new stored data)

- `SettingsStore` key `drawingStyles`: `{"v": 1, "hline": {style}, "trend": {style}, "fib": {style}, "text": {style}}`.
  `loadDrawingStyles()` → `Map<DrawingKind, DrawingStyle>` with the readable kinds (unreadable value or wrong version →
  empty map); `saveDrawingStyles(map)`.
- `AppState`: `drawingStyleFor(DrawingKind)` (remembered or default); `addDrawing()` applies it to the new drawing;
  `setDrawingStyle(symbol, id, style)` → `false` for an unknown drawing or an invalid style (`color` not in
  `drawingColors`, `size` outside 0–3; nothing changes), `true` without notifying or writing when the
  style is unchanged, otherwise restyles the drawing, remembers the style for its kind, notifies, writes
  `drawings.<SYMBOL>` and `drawingStyles` (CLAUDE.md "AppState mutators").

## Painting (changed, `lib/widgets/candle_chart.dart`)

- `CandleChartPainter.strokeOf(Drawing, bool selected)` → `({Color color, double width, bool dashed})` (research D3):
  `width` is `lineWidths[size]` (+0.8 selected) for hline / trend / fib and the box border 1 (2 selected) for a text
  note; `dashed` only for a line with a waiting alert.
- Fibonacci joining line: `lineWidths[size] / 1.2` wide (1 at the default).
- `noteBoxSize(TextNote)` and the note label use `noteFontSizes[note.style.size]`.
- `alertColor` stays for the axis alert mark only.
- `CandleChartPainter.labelTextOn(Color fill)` → black or white text for a horizontal line's axis price box filled in
  its colour (research D11).
- `CandleChart.newDrawingStyle` (`DrawingStyle?`): the style of the preview of an unfinished drawing, given by
  `ChartScreen` from `drawingStyleFor()` of the active tool (research D10).
