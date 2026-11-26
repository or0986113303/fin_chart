# Data Model: Fibonacci Retracement and Text Notes

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

Extends the 009 model (`specs/009-chart-drawings-alerts/data-model.md`). Unchanged: `ChartPoint`, `Alert`, ids `d<n>`
(`nextDrawingId()`, shared by all kinds), `AlertMonitor`, `AlertNotifier`.

## Drawing (changed, `lib/models/drawing.dart`)

```text
sealed Drawing                     id; abstract alert (getter), isValid, withId(), moveBy(), toJson(); fromJson()
├── sealed LineDrawing (new)       alert field, withAlert()                      ← only lines carry alerts (D1)
│   ├── HorizontalLine             price                                          (unchanged behaviour and JSON)
│   └── TrendLine                  a ≤ b in time                                  (unchanged behaviour and JSON)
├── FibRetracement (new)           first, second (as set); levels; withEnd()      alert always null
└── TextNote (new)                 at, text; withText()                           alert always null
```

| Member | Change |
| --- | --- |
| `Drawing.alert` | becomes an abstract getter; `LineDrawing` implements it with its field, the new kinds return `null` |
| `Drawing.withAlert()` | moves to `LineDrawing` |
| `Drawing.moveBy(dt, dp)` | unchanged contract; implemented by all four kinds |
| `Drawing.fromJson()` | also reads `fib` and `text`; unknown types and unreadable entries → `null` as before |

### FibRetracement (new)

| Field / member | Type | Rule |
| --- | --- | --- |
| `id` | `String` | `d<n>`, `''` before `AppState.addDrawing()` |
| `first` | `ChartPoint` | the point set first; level 1 |
| `second` | `ChartPoint` | the point set second; level 0 |
| `isValid` | `bool` | both prices valid (`ChartPoint.isValidPrice`) and `first.time != second.time`; equal prices allowed |
| `levels` | `List<({double ratio, double price})>` | for each of `fibRatios` in order, `price = second.price + ratio × (first.price − second.price)`; entries with `price <= 0` (or not finite) left out |
| `start` / `end` | `DateTime` | the earlier / later of the two moments (the span of the levels) |
| `moveBy(dt, dp)` | `FibRetracement` | both points moved by `dt` and `dp` |
| `withEnd(end, p)` | `FibRetracement` | `end` 0 replaces `first`, 1 replaces `second`; the order is never swapped |
| `alert` | `Alert?` | always `null` |

`fibRatios` (top-level constant): `[0, 0.236, 0.382, 0.5, 0.618, 0.786, 1, 1.618, 2.618, 3.618, 4.618]`.

### TextNote (new)

| Field / member | Type | Rule |
| --- | --- | --- |
| `id` | `String` | as above |
| `at` | `ChartPoint` | the anchor: moment and price |
| `text` | `String` | as stored: trimmed by the dialog |
| `isValid` | `bool` | `at.price` valid, `text.trim()` not empty, `text.characters.length <= TextNote.maxLength` |
| `maxLength` | `static const int` | `100` (user-perceived characters, as the text field counts them; D7) |
| `moveBy(dt, dp)` | `TextNote` | anchor moved |
| `withText(text)` | `TextNote` | same id and anchor, new text |
| `alert` | `Alert?` | always `null` |

Equality and `hashCode` cover every field (as for the existing kinds), so `AppState.updateDrawing()` keeps skipping
unchanged drawings.

## alertLevel (changed, `lib/models/alert.dart`)

`alertLevel(LineDrawing drawing, DateTime at)` — the parameter type narrows from `Drawing` to `LineDrawing`; results are
unchanged.

## formatRatio (new, `lib/util/format.dart`)

`formatRatio(double r)` → the shortest decimal form without trailing zeros: `0`, `0.236`, `0.5`, `1`, `1.618`, `4.618`.

## ChartFrame (changed, `lib/widgets/chart_frame.dart`, pure)

| Member | Change |
| --- | --- |
| `noteSize` | new optional `Size Function(TextNote)?`, provided by `CandleChartPainter.frame()`; null → notes have no box |
| `noteRect(TextNote)` | new: the box of a note: left edge at the anchor x, vertical centre at the anchor y, shifted left to end at `chartWidth` when it would run past it; `Rect.zero`-sized at the anchor without `noteSize` |
| `hitDrawing()` | new cases: `FibRetracement` → end 0 / 1 near `first` / `second`, `null` near a drawn level segment (between the x of `start` and `end`) or the line joining the points; `TextNote` → `null` inside `noteRect` inflated by 4 px or within the tolerance of the anchor. Order and tolerance unchanged (last drawn first, 12 px) |

## DrawingTool (changed, `lib/widgets/candle_chart.dart`)

`enum DrawingTool { hline, trend, fib, text }`.

## CandleChart (changed)

| Member | Change |
| --- | --- |
| `onPlaceNote` | new `ValueChanged<ChartPoint>?`: a tap on the price pane with `DrawingTool.text` |
| `_pendingStart` | replaces `_trendStart`: the first point of an unfinished trend line or Fibonacci retracement |
| preview | `TrendLine` or `FibRetracement` from `_pendingStart` to the pointer, by tool |

## CandleChartPainter (changed)

Paints `FibRetracement` (levels, labels, dashed joining line, handles when selected) and `TextNote` (box, text, anchor
dot, handle-style border when selected); `frame()` passes `noteSize`; a bounded label layout cache (D5).

## AppState (changed, `lib/state/app_state.dart`)

| Member | Change |
| --- | --- |
| `alertDrawings` | element type `({String symbol, LineDrawing drawing})`; lists lines with an alert only (new kinds never have one) |
| `setAlert()` / `deleteAlert()` / `updateAlert()` | return `false` (no change, no notification) when the drawing is not a `LineDrawing` |
| `addDrawing()` / `updateDrawing()` / `removeDrawing()` | unchanged; accept the new kinds through `isValid` |

## ChartScreen (changed, `lib/screens/chart_screen.dart`)

Tool row: `tool-hline`, `tool-trend`, `tool-fib`, `tool-text`; for the selected drawing: `drawing-alert` (lines only),
`drawing-edit` (notes only), `drawing-delete`. `_NoteDialog` (new, private): add or edit a note.

## Stored data (SharedPreferences)

No new key; `drawings.<SYMBOL>` (`"v": 1`) gains two entry types:

| Type | Entry |
| --- | --- |
| `hline` | unchanged: `{"id":"d1","type":"hline","price":51000,"alert":{…}}` |
| `trend` | unchanged: `{"id":"d2","type":"trend","a":{"t":<ms>,"p":50000},"b":{"t":<ms>,"p":52000}}` |
| `fib` (new) | `{"id":"d3","type":"fib","first":{"t":<ms>,"p":50000},"second":{"t":<ms>,"p":52000}}`, in the order set (owner's choice at design confirmation); no `alert` |
| `text` (new) | `{"id":"d4","type":"text","at":{"t":<ms>,"p":51000},"text":"breakout"}`; no `alert` |

Reading: an entry with an unknown type, a missing or unreadable point, equal moments (`fib`) or an invalid text
(`text`) is skipped; an `alert` member on a `fib` or `text` entry is ignored. Other entries and keys are kept.
