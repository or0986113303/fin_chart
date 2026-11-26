# Fibonacci Retracement and Text Notes (legacy design format)

- Date: 2026-11-26
- Branch: `011-fibonacci-text-drawings`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Feature 009 added horizontal lines and trend lines (with price alerts) to the price pane. The roadmap's next drawing
tools follow the TradingView mobile app: a Fibonacci retracement, to see where a pullback of a move may stop, and a text
note, to leave a short remark on the chart. The owner sees two more buttons in the chart's tool row. A retracement is
set with two taps like a trend line and shows eleven labelled levels (seven retracement ratios and four extensions); a
note is set with one tap and a short text typed in a dialog. Both behave like the existing drawings (per symbol, every
interval, kept after a restart, movable, deletable) but never carry an alert.

## Requirements and Constraints

- Functional:
  - Fibonacci: two points (moment + price), level price `second + r × (first − second)` for r in 0, 0.236, 0.382, 0.5,
    0.618, 0.786, 1, 1.618, 2.618, 3.618, 4.618; labels with ratio and price; levels span the time between the points;
    non-positive levels hidden; move by either end or as a whole; equal moments rejected.
  - Text: one anchor point, text 1–100 characters, empty or spaces not accepted, line breaks allowed; edit and delete;
    move.
  - No alerts on either; the alert list unchanged.
  - All new texts in Traditional Chinese and English.
- Non-functional: 50 drawings of any kind cost at most 2 ms extra per paint (as in 009); labels readable at the plot
  edges.
- Constraints: drawings store UTC moments and prices (009); gestures and painting share `ChartFrame`; drawings never
  change the price range; existing stored drawings must read and write unchanged; models stay pure.

## Options

### Alerts only on lines

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Keep `alert` on every `Drawing`; add `bool get canAlert` (true for lines); `AppState.setAlert()` refuses when false; monitor and list skip drawings without alerts | smallest change; no new class | exhaustive switches in the monitor and the alert list need arms for kinds that never reach them |
| B | Intermediate sealed class for lines that owns the alert | type-checked rule | more classes; signatures of the alert code change |

**Choice**: Option A, because the new kinds simply never get an alert and the extra switch arms can map to the generic
line label; the change stays local.

### Note size for hit tests

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | The painter records the box of every note it painted (a map id → rect) and the chart reads it for hit tests | exact match with what is on screen | state written during `paint`; the first tap before a paint has no boxes; hard to unit-test |
| B | Estimate the box from the character count and a fixed character width | pure, trivial | wrong for wide scripts (Chinese) and emoji, so taps miss |
| C | Measure the text with a `TextPainter` in a helper used by both painting and hit tests | exact and testable with widget tests | text layout in the hit-test path |

**Choice**: Option C, with the helper living next to the painter and the hit test asking it for the box size.

### Editing a note

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Edit button in the tool row while a note is selected | discoverable, no gesture conflict | one more button |
| B | Double tap on the note | quick | double tap competes with the chart's tap handling and is hidden |

**Choice**: Option A.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen<br/>tool row: hline, trend, fib, text;<br/>edit (notes), alert (lines), delete;<br/>note dialog"]:::changed
    AL["AlertsScreen"]:::changed
  end
  subgraph widgets
    CC["CandleChart<br/>fib two-tap placement + preview,<br/>text tap → page"]:::changed
    P["CandleChartPainter<br/>levels + labels, note boxes"]:::changed
    F["ChartFrame<br/>hitDrawing: fib ends / levels, note box"]:::changed
    TM["note text measurement helper"]:::new
  end
  subgraph state
    AS["AppState<br/>setAlert refuses non-lines"]:::changed
    AM["AlertMonitor"]:::changed
  end
  subgraph models
    D["Drawing: HorizontalLine, TrendLine,<br/>FibRetracement, TextNote; canAlert"]:::changed
  end
  subgraph data
    SS["SettingsStore drawings.SYMBOL"]
  end
  CS --> CC
  CS --> AS
  AL --> AS
  CC --> P
  CC --> F
  P --> TM
  F --> TM
  P --> D
  F --> D
  AS --> D
  AM --> AS
  SS --> D
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

Placing a Fibonacci retracement and a note:

```mermaid
flowchart TD
  T["Owner taps the price pane"] --> K{"Tool?"}
  K -- fib --> P1{"First point set?"}
  P1 -- no --> S1["Remember the first point, show preview levels"]
  P1 -- yes --> EQ{"Same moment as the first?"}
  EQ -- yes --> S1W["Ignore, keep waiting"]
  EQ -- no --> ADD["onPlace(FibRetracement) → addDrawing → stored; tool put away"]
  K -- text --> DLG["Page opens the note dialog"]
  DLG --> OK{"Saved with non-empty text?"}
  OK -- yes --> ADDN["addDrawing(TextNote) → stored; tool put away"]
  OK -- no --> CAN["Nothing created; tool put away"]
  K -- none --> SEL["Select the drawing under the finger (last drawn wins)"]
  SEL --> NOTE{"A note?"}
  NOTE -- yes --> BTN["Edit and delete buttons"]
  NOTE -- no --> BTN2["Alert (lines only) and delete buttons"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class Drawing {
    <<sealed>>
    +String id
    +Alert alert
    +bool canAlert
    +bool isValid
    +moveBy(dt, dp) Drawing
    +toJson() Map
    +fromJson(json)$ Drawing
  }
  class HorizontalLine {
    +double price
  }
  class TrendLine {
    +ChartPoint a
    +ChartPoint b
    +withEnd(end, p) TrendLine
  }
  class FibRetracement {
    +ChartPoint first
    +ChartPoint second
    +levels List
    +withEnd(end, p) FibRetracement
  }
  class TextNote {
    +ChartPoint at
    +String text
    +withText(text) TextNote
  }
  class ChartFrame {
    +hitDrawing(drawings, p) Hit
  }
  class NoteMeasure {
    +sizeOf(TextNote) Size
  }
  Drawing <|-- HorizontalLine
  Drawing <|-- TrendLine
  Drawing <|-- FibRetracement
  Drawing <|-- TextNote
  FibRetracement *-- ChartPoint
  TextNote *-- ChartPoint
  ChartFrame ..> Drawing : hit tests
  ChartFrame ..> NoteMeasure : note box
  CandleChartPainter ..> NoteMeasure : paints the box
```

### Data and persistence

No new key. `drawings.<SYMBOL>` keeps `"v": 1` and gains:

- `{"id":"d5","type":"fib","first":{"t":…,"p":…},"second":{"t":…,"p":…}}` — the names say which point is level 1;
- `{"id":"d6","type":"text","point":{"t":…,"p":…},"text":"breakout"}`.

An entry with a missing point, equal moments, or an empty / too long text is skipped like any unreadable entry; the
others stay. Existing `hline` / `trend` entries are written exactly as before. An older build skips the new types.

## Impact on Existing Code

- `lib/models/drawing.dart`: two subclasses, `canAlert`, JSON.
- `lib/models/alert.dart`: `alertLevel()` returns null for the new kinds.
- `lib/state/app_state.dart`: `setAlert()` returns false when `canAlert` is false.
- `lib/state/alert_monitor.dart`, `lib/screens/alerts_screen.dart`: switch arms for the new kinds (never reached).
- `lib/widgets/chart_frame.dart`: hit tests for the new kinds, using the measurement helper.
- `lib/widgets/candle_chart.dart`: tools `fib` / `text`, preview, painting, measurement helper.
- `lib/screens/chart_screen.dart`: tool buttons, edit button, note dialog.
- `lib/l10n/`: tool names, dialog titles, hint (both languages).
- `.gitignore`: the pending `.widget_preview/` lines.
- Stored data: compatible; nothing migrates.

## Test Plan

- Unit tests: Fibonacci levels for rising, falling and flat ranges and the hidden negative levels; JSON round trips and
  bad entries for both kinds; note validity (empty, spaces, 100 / 101 characters).
- State / persistence: adding, moving, editing and deleting the new kinds through `AppState`; `setAlert()` refused;
  restart keeps them.
- Widget flows: Fibonacci in three taps; text placed, saved, cancelled, edited; edit and alert buttons shown for the
  right kinds; paint cost with 50 mixed drawings.

## Open Items

- Character counting for the 100 limit: the text field counts user-perceived characters; the model must count the same
  way or accept a little more. To be settled during implementation.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-11-26, design confirmation: Fibonacci keys `first` / `second` as proposed here (Spec Kit had `a` / `b`); the
  note anchor is stored under `at`, not `point`.
- Alerts only on lines: Option B (sealed `LineDrawing`) was built instead of Option A. The type rule removed the need
  for never-reached switch arms; the alert monitor and the alert list changed only in their parameter types, and the
  existing tests needed no change.
- Note size: Option C as chosen, with the measurement passed into the pure `ChartFrame` as a `noteSize` function
  (`ChartFrame.noteRect()`), so the frame itself does no text layout and is unit-tested with a fixed size.
- Open item settled: the 100-character limit counts user-perceived characters with `package:characters`, made a
  direct dependency (same locked version).
- Not in this design: a bounded label layout cache in the painter, required by SC-002 (50 Fibonacci retracements cost
  +4.5 ms per paint without it, +0.6 ms with it); `formatRatio()` in `lib/util/format.dart` for the level labels.
