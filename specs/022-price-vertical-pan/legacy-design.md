# Vertical Movement of the Price Pane (legacy design format)

- Date: 2026-12-07
- Branch: `022-price-vertical-pan`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

The price pane always fits its prices to the candles in view, so prices above or below them cannot be seen and nothing
can be drawn there (a target above the all-time high, a support far below). Charting apps such as TradingView let the
user drag the price scale away from the candles and switch automatic fitting back on with one control. The user will be
able to drag the price pane up or down, draw in the empty prices, and return to the fitted view with one tap.

## Requirements and Constraints

- Functional:
  - a deliberate vertical drag (past a small threshold) on the price pane moves its prices with the finger, also
    diagonally together with the time pan;
  - the moved range stays put during time pans, zooms and live updates;
  - a "fit prices" control appears while moved and brings the fitted range back;
  - drawings can be placed, selected and moved at every shown price;
  - limits: not below zero, not absurdly high;
  - sub-panes are not affected; the moved range is never stored (a load, interval switch, reset or reopen fits again).
- Non-functional: no frame of a vertical move more than 10 % slower than a horizontal move; Android and Web; both languages.
- Constraints: painting and gestures must keep one price ↔ y mapping (drawings land where they are drawn, 009);
  user-visible text only through `AppStrings`; no new package.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Vertical offset in pixels added in the painter (canvas translate) on top of the fitted range | tiny change | the fitted range still follows candles, so the moved area drifts with live updates and pans; gestures and axis labels would need the same offset everywhere; breaks the single mapping |
| B | A fixed price range (low, high) in the chart widget's state, handed to the shared price ↔ y mapping when set; fitted otherwise | the mapping stays single; the range does not drift; nothing stored | the drag logic needs its own threshold and limits |
| C | An "auto scale" flag plus range stored in `AppState` per chart, like the remembered view | survives reopening | the owner chose not to remember it; state notifications on every drag frame; storage format change |

**Choice**: Option B, because it keeps one mapping for painting and gestures, does not drift, and matches the owner's
choice of not remembering the range.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen (unchanged)"]
  end
  subgraph widgets
    CC["CandleChart state: fixed range or none, drag tracking, fit button"]:::changed
    P["CandleChartPainter"]:::changed
    F["ChartFrame (price ↔ y)"]:::changed
    VR["VerticalRange helpers (pure): shift with limits, threshold"]:::new
  end
  subgraph l10n
    S["AppStrings.fitPrices"]:::changed
  end
  CS --> CC
  CC --> P
  P --> F
  CC --> VR
  CC --> S
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["Pointer down"] --> B{"On the selected drawing?"}
  B -- yes --> M["Move the drawing (as today)"]
  B -- no --> C{"In the price pane?"}
  C -- no --> H["Horizontal pan only"]
  C -- yes --> D["Drag update"]
  D --> E{"Vertical distance from the press above threshold?"}
  E -- no --> H2["Horizontal pan; range unchanged"]
  E -- yes --> G["Fixed range = range at that moment shifted by the distance, clamped"]
  G --> H3["Horizontal pan too; fit button shown"]
  H3 --> D
  H2 --> D
  FB["Fit button tapped"] --> FIT["Fixed range cleared: fitted"]
  L["Load / interval switch / reset"] --> FIT
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class CandleChartState {
    -fixedRange : (double, double)?
    -dragStart : Offset?
    -dragBase : (double, double)?
  }
  class CandleChartPainter {
    +fixedRange : (double, double)?
    +frame(size) ChartFrame
  }
  class ChartFrame {
    +fixedRange : (double, double)?
    +lo double
    +hi double
    +yOf(price) double
    +priceAt(y) double
  }
  class VerticalRange {
    <<pure functions>>
    +shift(range, dy, paneHeight, maxHigh) (double, double)
    +passedThreshold(dy) bool
  }
  CandleChartState ..> CandleChartPainter : creates
  CandleChartPainter ..> ChartFrame : creates
  CandleChartState ..> VerticalRange : uses
```

### Data and persistence

None. The fixed range lives only in the chart widget's state; stored views, setups and drawings are unchanged.

## Impact on Existing Code

- `lib/widgets/candle_chart.dart`: state (fixed range, drag tracking), scale callbacks, the fit button, the painter's new
  parameter and its repaint check; reset on `viewResetCount`.
- `lib/widgets/chart_frame.dart`: an optional fixed range used by `lo` / `hi`.
- A new pure file for the shift and threshold helpers.
- `lib/l10n/app_strings*.dart`: the button's tooltip.
- No change to `ChartScreen`, `AppState`, `SettingsStore`; stored data compatible.

## Test Plan

- Unit tests: shifting (direction, scale, limits at zero and 10 × the highest high), threshold; `ChartFrame` with a fixed
  range.
- State / persistence: none (nothing stored); a test that no settings key is written by a vertical move.
- Widget flows: drag down / up / sideways, sub-pane drag, drawing move, fit button in both languages, interval switch,
  reset, live update, wheel zoom, placing a horizontal line in the empty area; a timing test for the 10 % budget.

## Open Items

- Whether a vertical zoom (stretching the price scale) follows later.

## Decision Log

- 2026-12-07: implemented as Option B. The helpers became a value class `PriceRange`, a function `movePriceRange()` and
  a drag object `PricePan` in `lib/widgets/price_pan.dart`, not the record and two functions sketched above.
- 2026-12-07: two pointers, which this document did not consider: the scale recognizer calls `onScaleStart` again when
  a pointer joins or lifts, and the press position then belongs to the second pointer. The chart widget now tracks the
  pointers down, and a gesture that ever had two never moves prices.
- 2026-12-07: the first implementation missed the 10 % frame budget (vertical frames about 20 % slower than
  horizontal ones, steady over three runs): the fit button and its tooltip were rebuilt on every drag frame. The chart
  keeps one button instance per tooltip text; vertical frames now cost about 0.8 × a horizontal frame.
- 2026-12-07: placing, selecting and moving drawings in the moved area needed no change: they already read the shared
  mapping, which carries the moved range.
