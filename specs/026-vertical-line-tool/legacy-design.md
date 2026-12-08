# Vertical Line Drawing Tool (legacy design format)

- Date: 2026-12-08
- Branch: `026-vertical-line-tool`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying from
> `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The 2026-12-07 request "vertical lines by date, on the price pane and the sub-panes" was split in two: 025 drew the
automatic period separators; this design adds the line a user places by hand to mark any moment (news, a halving, the
start of a move) and compare prices and indicators before and after it. TradingView offers the same tool next to the
horizontal line. The line is a drawing like the four the app has: it belongs to one listing, is kept, can be selected,
moved, restyled and deleted.

## Requirements and Constraints

- Functional:
  - A fifth tool in the drawing row; one tap on the price pane places a line at the start of the candle under the tap
    (owner: snapped), also in the empty areas left of the first and right of the newest candle (owner: allowed before
    the first candle).
  - The line runs from the top of the price pane to the bottom of the last sub-pane, above the pane contents.
  - It is selected and dragged sideways in any pane it crosses (owner), one candle at a time; style (colour, four
    sizes) and delete as for the other drawings, the style remembered for the next line; no alert.
  - Its moment is shown on the time axis in the line's colour.
  - Kept per listing across intervals and restarts; texts in Traditional Chinese and English.
- Non-functional: 50 lines add at most 2 ms per paint on 1 000 candles.
- Constraints: one geometry for painting and gestures (`ChartFrame`); drawings store UTC moments, never indexes; only
  lines that are `LineDrawing`s carry alerts; the sub-panes' own gestures (pan, zoom, crosshair) must keep working.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A new drawing type stored with the others; the price pane paints it like the other drawings and each sub-pane paints its own segment; sub-panes get their own hit test for it | Each pane owns what is inside it | The line is painted in several places; two hit tests to keep in step; the price pane's segment and the sub-panes' segments can drift apart |
| B | A new drawing type stored with the others; one extra painting pass over the whole plot after all panes, and the shared hit test widened so a vertical line is found anywhere in the plot | One place paints it, one place hits it; the other kinds untouched | The shared hit test gains a special case; drawings are no longer all inside the price pane |
| C | Not a drawing: a per-listing list of "marked moments" in its own setting, painted like the 025 date lines | Simple storage; reuses the date line painting | Selection, moving, styles, ids and the remembered style would all have to be rebuilt for it; two kinds of hand-made marks |

**Choice**: Option B. It keeps the vertical line a normal drawing (ids, storage, selection actions, styles come for free)
and keeps one painting place and one hit test, at the cost of one documented exception to "drawings live in the price
pane".

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph models
    D["Drawing (sealed)<br/>+ vertical line: moment, style"]:::changed
  end
  subgraph widgets
    F["ChartFrame<br/>candle start under an x;<br/>hit test across the plot for vertical lines"]:::changed
    CC["CandleChart<br/>vertical line tool: place, move"]:::changed
    P["CandleChartPainter<br/>vertical line pass after the sub-panes,<br/>time axis label"]:::changed
  end
  subgraph screens
    CS["ChartScreen<br/>tool button, compact drawing row"]:::changed
  end
  subgraph state
    AS["AppState<br/>drawings and styles by kind (unchanged)"]
  end
  subgraph l10n
    STR["AppStrings<br/>tool name"]:::changed
  end
  CS --> CC
  CC --> P
  CC --> F
  P --> F
  CS --> AS
  AS --> D
  CS --> STR
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  T["Tap"] --> TL{"Vertical line tool chosen?"}
  TL -- yes --> PP{"In the price pane?"}
  PP -- yes --> SN["Moment = start of the candle slot under x<br/>(extrapolated by the interval outside the candles)"]
  SN --> ADD["addDrawing(): id, remembered style, stored"]
  PP -- no --> IGN["Nothing"]
  TL -- no --> HIT{"Vertical line within 12 px<br/>anywhere in the plot?"}
  HIT -- yes --> SEL["Select it: style and delete actions"]
  HIT -- no --> OTHER{"Other drawing hit in the price pane?"}
  OTHER -- yes --> SEL2["Select it"]
  OTHER -- no --> CLR["Clear the selection"]
  DR["Drag starting on the selected vertical line<br/>(any pane)"] --> MV["Moment = candle start under<br/>(line x + finger dx); repaint"]
  MV --> UP["Finger up: updateDrawing(), stored"]
  PAINT["Paint"] --> PANES["Price pane, then sub-panes"]
  PANES --> VL["Vertical lines across the plot"]
  VL --> LBL["Time axis labels, then each line's label in its colour"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class Drawing {
    <<sealed>>
    +String id
    +DrawingKind kind
    +DrawingStyle style
    +moveBy(dt, dp) Drawing
    +toJson() Map
  }
  class LineDrawing {
    <<sealed>>
    +Alert alert
  }
  class VerticalLine {
    +DateTime time
    +moveBy(dt, dp) VerticalLine
  }
  Drawing <|-- LineDrawing
  LineDrawing <|-- HorizontalLine
  LineDrawing <|-- TrendLine
  Drawing <|-- FibRetracement
  Drawing <|-- TextNote
  Drawing <|-- VerticalLine
  class ChartFrame {
    +candleStartAt(x) DateTime
    +xOfTime(t) double
  }
  CandleChartPainter ..> ChartFrame : x of each line
  CandleChart ..> ChartFrame : snap and hit test
  CandleChart ..> VerticalLine : creates, moves
```

### Data and persistence

- In the listing's drawings list: `{"id":"d7","type":"vline","t":<UTC ms>}` plus a `style` member only when it is not the
  default. An entry whose moment cannot be read is skipped; an unreadable style falls back to the default.
- The remembered style per kind gains the vertical line kind.
- No new setting. Older app versions do not know the type: they skip such entries, and would drop them the next time
  they save that listing's drawings (acceptable: the app is not downgraded in practice).

## Impact on Existing Code

- `drawing.dart`: the new class, the new kind, reading and writing it.
- `chart_frame.dart`: the candle start under an x; the hit test accepts vertical lines anywhere in the plot and still
  limits the other kinds to the price pane.
- `candle_chart.dart`: the tool value, placing on tap, moving with snapping, the painting pass and the time axis label;
  every `switch` over drawings gains a case (the sealed class makes the analyzer list them).
- `chart_screen.dart`: the button; the drawing row must still fit a narrow phone with five tools and three actions.
- Strings: the tool name in both languages.
- `AppState` / `SettingsStore`: no change expected; they store drawings and styles by kind generically (check).

## Test Plan

- Model: JSON round trip, unreadable moment, move, style, no alert.
- Geometry: candle start under x inside, before and after the candles; hit test in the price pane, in a sub-pane,
  outside the plot, against other kinds.
- Painting (recording canvas): one line through every pane above the panes' contents, the label and its edge clamping,
  selected look; nothing else on the chart changes.
- Flows: place in two taps, snap, intervals, restart, other listings, select and drag in a sub-pane, sub-pane pans away
  from a line, style and remembered style, delete, no alert action, both languages, the drawing row on a 360 px screen.
- Paint time with 50 lines on 1 000 candles.

## Open Items

- Which icon reads as "vertical line" without a new asset.
- The label's time zone: the stored moment is UTC, but the time axis labels show local time; the label should probably
  match the axis it sits on.
- Whether a line on top of a trend line or a note should win the tap where they cross.

## Decision Log

- 2026-12-08: snapped to candle starts; selected and moved in any pane; allowed before the first candle (owner's
  answers).
- 2026-12-08 (implemented): the open items closed as the Spec Kit documents decided them: the icon is the horizontal
  line glyph turned upright; the label uses the time axis labels' own format (local time) while the moment is stored
  in UTC; vertical lines win the tap where they cross another drawing, as they are painted above it. The drawing row
  became compact so five tools and three actions fit a 360 px phone. Measured: 50 lines with labels about 0.25 ms per
  paint on 1 000 candles.
