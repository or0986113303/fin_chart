# Data Model: Vertical Movement of the Price Pane

**Feature**: `022-price-vertical-pan` | **Date**: 2026-12-07

Nothing is stored: no new `SettingsStore` key, no change to `RememberedView`, `IndicatorSetup` or drawings.
Everything below is view state of one `CandleChart` or a pure value.

## PriceRange (new, pure, `lib/widgets/price_pan.dart`)

The lowest and highest price shown by the price pane.

| Field | Type | Rule |
| --- | --- | --- |
| `lo` | `double` | finite |
| `hi` | `double` | finite, `hi > lo` |

- Value equality (`==`, `hashCode`), so `CandleChartPainter.shouldRepaint` compares it.
- `height` = `hi - lo`.

## movePriceRange (new pure function)

`PriceRange movePriceRange(PriceRange base, double dy, double paneHeight, double maxHigh)`

- `shift = dy * base.height / paneHeight` (positive `dy` = pointer moved down = higher prices shown).
- `lo' = clamp(base.lo + shift, min(0, base.lo), max(base.lo, 10 * maxHigh))`; `hi' = lo' + base.height`.
- `paneHeight <= 0` or a non-finite input returns `base` unchanged.

## PricePan (new, pure gesture state of one drag)

| Field | Type | Meaning |
| --- | --- | --- |
| `down` | `Offset` | where the pointer went down |
| `base` | `PriceRange?` | the range shown when the drag activated; null until then |
| `cancelled` | `bool` | a second pointer joined; no vertical move for the rest of the drag |

- `static const double threshold = 10` (logical pixels).
- `PriceRange? update(Offset focal, PriceRange shown, double paneHeight, double maxHigh)`: returns null while not active
  (`|focal.dy - down.dy| <= threshold`) or cancelled; on the first update past the threshold sets `base = shown`; while
  active returns `movePriceRange(base, focal.dy - down.dy, paneHeight, maxHigh)`; `shown` is read only at activation.
- `void cancel()`: sets `cancelled`; every later `update()` returns null (a second pointer joined, contract G6).

### States of one drag

```mermaid
stateDiagram-v2
  [*] --> Candidate: one pointer down in the price pane,<br/>not on the selected drawing
  [*] --> NotVertical: sub-pane, time axis,<br/>or a drawing move
  Candidate --> Active: abs(dy) above threshold
  Candidate --> Cancelled: second pointer
  Active --> Cancelled: second pointer
  Candidate --> [*]: drag ends (range unchanged)
  Active --> [*]: drag ends (range stays moved)
  Cancelled --> [*]
  NotVertical --> [*]
```

## Price range state of a chart (`_CandleChartState._movedRange`)

```mermaid
stateDiagram-v2
  [*] --> Fitted
  Fitted --> Moved: a drag activates (PricePan)
  Moved --> Moved: another vertical drag
  Moved --> Fitted: "fit prices" tapped
  Moved --> Fitted: viewResetCount changes<br/>(load, interval switch, Reset this chart)
  Fitted --> [*]
  Moved --> [*]: chart disposed (never stored)
```

Kept in the moved state: horizontal pans, pinch and wheel zoom, live updates, catch-ups, placing / moving / selecting
drawings, tool changes.

## Changed classes

| Class | Change |
| --- | --- |
| `ChartFrame` | optional `priceRange` (`PriceRange?`); `lo` / `hi` return it when set, else the fitted range |
| `CandleChartPainter` | optional `priceRange`, passed to `frame()`; compared in `shouldRepaint` |
| `_CandleChartState` | `_movedRange`, `_pan` (`PricePan?`); scale callbacks; the `price-fit` button |
| `AppStrings` (+ both languages) | `fitPrices` getter |
