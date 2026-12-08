# Vertical Date Lines (legacy design format)

- Date: 2026-12-08
- Branch: `025-vertical-date-lines`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying from
> `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The owner asked on 2026-12-07 for "vertical lines according to dates, on the price pane and the sub-panes", and on
2026-12-08 chose both automatic period separators and a hand-placed vertical line; this design covers the automatic
separators. With many candles in view the few time axis labels do not show where a day, week, month or year starts.
Faint vertical separators through every pane let the eye group candles and line up a moment in the price pane with the
same moment in the indicators. TradingView draws such separators ("session breaks" on intraday charts); this app draws
them for every interval, one period coarser than the candles.

## Requirements and Constraints

- Functional:
  - A line at every period start in view, the empty area right of the newest candle included, none before the first
    candle; the period follows the interval (15m, 1h → day; 4h → week from Monday; 1d → month; 1w → year), UTC.
  - Each line runs through the price pane and every sub-pane, behind everything else, without a label.
  - A period start inside a candle (January 1st inside a weekly candle) sits at its proportional place in that candle.
  - One switch for the whole app in the indicator settings, off by default, kept across restarts, untouched by
    "Reset this chart" and "Make default"; texts in Traditional Chinese and English.
- Non-functional: at most 1 ms more per paint on 1 000 candles; no network; works on Android and the web.
- Constraints: the chart's single geometry (`ChartFrame`) maps moments to x for drawings and moon marks; the price pane
  and sub-panes share the x axis; UI texts only through `AppStrings`; app-wide chart options so far: the moon phase
  switch (023, own key).

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | The painter computes the period starts of the visible span on every paint (a pure helper gives the starts between two moments) and draws the lines first | Always matches the view (pans, zooms, empty area) with nothing to keep in sync; same pattern as the moon marks; testable through a painter method | A little work on every paint |
| B | `ChartScreen` computes the starts once per candle list and passes a list of moments to `CandleChart` | Nothing computed per paint | The empty area and zoom change the needed span, so the screen would need the viewport; a second place that knows about time-to-x |
| C | A separate `CustomPaint` layer behind `CandleChart` that paints only the lines | Keeps the main painter untouched | Needs the same frame (visible range, offset, layout, sub-pane heights) duplicated or exposed; gestures and repaints of two painters must stay in step |

**Choice**: Option A. It reuses the frame the chart already computes, keeps one painter as the single place that turns
moments into pixels, and follows the moon phase marks, which the owner already accepted.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph models
    DP["date periods (pure)<br/>period of an interval, starts between two moments"]:::new
  end
  subgraph widgets
    CC["CandleChart<br/>date lines flag"]:::changed
    P["CandleChartPainter<br/>date lines before everything else"]:::changed
    F["ChartFrame<br/>xOfTime(), timeAt()"]
    IS["IndicatorSheet<br/>date lines switch"]:::changed
  end
  subgraph screens
    CS["ChartScreen<br/>passes the switch"]:::changed
  end
  subgraph state
    AS["AppState<br/>date lines on / off"]:::changed
  end
  subgraph data
    SS["SettingsStore<br/>date lines key"]:::changed
  end
  subgraph l10n
    STR["AppStrings<br/>switch title and hint"]:::changed
  end
  CS --> CC --> P
  P --> F
  P --> DP
  IS --> AS --> SS
  CS --> AS
  IS --> STR
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["paint(canvas, size)"] --> B{"switch on and candles?"}
  B -- no --> G["paint as before"]
  B -- yes --> C["frame: visible span from the left edge to the right edge<br/>(not before the first candle's start)"]
  C --> D["period of the interval: day / week / month / year"]
  D --> E["period starts in the span (UTC, calendar arithmetic)"]
  E --> H["for each start: x = frame.xOfTime(start)"]
  H --> I["dashed line from the top of the price pane<br/>to the bottom of the last sub-pane"]
  I --> G
  U["User turns the switch on in the indicator sheet"] --> V["AppState: set, notify, store"]
  V --> W["every open chart rebuilds with the flag → repaint"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class DatePeriod {
    <<enumeration>>
    day
    week
    month
    year
  }
  class DatePeriods {
    <<functions>>
    +periodOf(interval) DatePeriod
    +startsBetween(from, to, period) List~DateTime~
  }
  class CandleChartPainter {
    +bool dateLines
    +dateLineTimes(size) List~DateTime~
  }
  class CandleChart {
    +bool dateLines
  }
  class AppState {
    +bool dateLines
    +setDateLines(on) Future~bool~
  }
  class SettingsStore {
    +loadDateLines() Future
    +saveDateLines(on) Future
  }
  CustomPainter <|-- CandleChartPainter
  CandleChart ..> CandleChartPainter : creates
  CandleChartPainter ..> DatePeriods : starts of the visible span
  CandleChartPainter ..> ChartFrame : xOfTime(), timeAt()
  DatePeriods --> DatePeriod
  AppState --> SettingsStore : save and load
  ChartScreen ..> AppState : dateLines
  ChartScreen ..> CandleChart : dateLines
  IndicatorSheet ..> AppState : setDateLines()
```

### Data and persistence

- New key `dateLines` (`bool`), default off; a missing or unreadable value reads as off.
- Not part of `IndicatorSetup`, so reset and make default leave it; nothing else is stored (the starts are computed).

## Impact on Existing Code

- New pure model file for periods and their starts.
- `candle_chart.dart`: a flag on `CandleChart` and the painter (`shouldRepaint`), a method returning the line moments of
  a size (for the tests), a paint step after the grid and before the price pane's clip, drawing dashed lines in a faint
  colour through the whole plot height.
- `chart_screen.dart` passes the switch; `indicator_sheet.dart` gets a switch row next to the moon phase switch;
  `app_state.dart`, `settings_store.dart`, the three strings files.
- No change to stored setups or other keys; earlier versions ignore the new key.

## Test Plan

- Unit tests: period of each interval; starts of each period over many years (midnights, Mondays, 1st of month,
  January 1st, leap years, December to January), span bounds (start equal to either end, empty span).
- State / persistence: the key, defaults, restart, unchanged by reset / make default, no notify when unchanged.
- Widget / painting: line moments equal the period starts of the visible span on every interval, inside a weekly candle,
  in the empty area, none before the first candle; lines span all panes; painted before candles (recording canvas);
  nothing else on the chart changes; switch in two taps, on for every chart, both languages; paint time on 1 000
  candles.

## Open Items

- Line colour and dash pattern: faint enough not to compete with the candles but visible on the dark background (to
  be chosen while painting; probably the text colour at low opacity rather than the grid colour).
- Whether a line exactly at the plot's right edge is drawn (the spec says yes; check the span's end is inclusive).

## Decision Log

- 2026-12-08: automatic separators only; the hand-placed vertical line is a later feature (owner's answer).
- 2026-12-08 (implemented): the open items closed as the Spec Kit contract fixed them: dashes of 4 px with 4 px gaps,
  1 px, the text colour at 35 %; a line at the right plot edge is drawn (the span ends one millisecond after the edge
  and the x is clamped to the plot width). While a new interval loads over the previous interval's candles the lines
  already follow the chosen interval. Measured cost: 0.02-0.06 ms per paint on 1 000 candles (limit 1 ms).
