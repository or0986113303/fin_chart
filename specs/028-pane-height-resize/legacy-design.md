# Adjustable Pane Heights (legacy design format)

- Date: 2026-12-09
- Branch: `028-pane-height-resize`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying `plan.md`,
> so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The chart divides its height by a fixed rule: one sub-pane gets 30 %, two or more share 50 % equally, the price pane
gets the rest. The owner wants to drag pane borders to give the price pane or any sub-pane more or less room, within
limits, with the chosen heights kept for the whole app. Charting apps (TradingView among them) resize panes by dragging
the line between them.

## Requirements and Constraints

- Functional: drag any border between two neighbouring panes; only those two change; limits price 30 %–90 %, sub-pane
  8 %–50 %; heights app-wide, per sub-pane kind, kept across restarts; "Reset this chart" and "Make default" leave them;
  double tap on a border returns to the default; unchanged layout when nothing was resized.
- Non-functional: resizing as smooth as panning (1 000 candles, 50 drawings); works with a finger on Android and a
  mouse on the web; a border easy to hit on a 360 px wide phone.
- Constraints: one geometry for painting and gestures (009); every other gesture keeps working (pan, pinch, wheel,
  022 price move, drawing tools, 026 vertical lines in sub-panes, crosshair); Flutter widgets only, no new package;
  no new user-visible text unless translated.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A thin transparent handle widget per border, placed in the chart's `Stack` at each separator, with its own `GestureDetector(onVerticalDrag…, onDoubleTap)` | gesture code separate from the chart's; `MouseRegion` cursor per handle comes for free; double tap only on the handle | the handle's vertical drag recognizer competes in the arena with the chart's scale recognizer: a diagonal drag starting on a handle may be won by the pan; a handle over a sub-pane legend hides the MVRV / stablecoin retry; the handle must be rebuilt at each new position on every frame |
| B | The chart's own pointer handling: the existing `Listener` checks whether a press is within a few pixels of a separator and, if so, takes the whole gesture (the other handlers ignore it) | no arena contest: the decision is made at pointer-down, before any recognizer; one place decides every gesture of the chart (as 022 did for the price move); the layout object can answer "which border is at y" for tests | the chart state grows again; double tap must be detected by hand (a `GestureDetector.onDoubleTap` would delay every single tap) |
| C | No dragging: a "pane heights" section in the indicator sheet with a slider per pane | no gesture risk at all | not what was asked ("freely adjustable" by hand); several steps per change; sliders fight the limits of the other panes |

**Choice**: Option B, because it is the only one that guarantees a press on a border never also pans or draws, and it
follows how 022 already decides between a price move, a drawing move and a pan.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen"]:::changed
  end
  subgraph state
    AS["AppState<br/>paneHeights, setPaneHeights()"]:::changed
  end
  subgraph data
    SS["SettingsStore<br/>key paneHeights"]:::changed
  end
  subgraph models
    PH["PaneHeights<br/>shares per sub-pane kind, limits,<br/>shares for a chart, border move"]:::new
  end
  subgraph widgets
    CC["CandleChart<br/>border press, drag, double tap, cursor"]:::changed
    PL["PaneLayout<br/>unequal sub-panes, border at y"]:::changed
    CP["CandleChartPainter<br/>highlighted border"]:::changed
  end
  CS --> CC
  CS --> AS
  AS --> SS
  AS --> PH
  CC --> PH
  CC --> PL
  CP --> PL
  CC --> CP
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  D["Pointer down on the chart"] --> F{"First pointer and within<br/>the border zone of a separator?"}
  F -- no --> G["Gestures as today<br/>(tap, pan, zoom, price move, drawings, crosshair)"]
  F -- yes --> T{"Second border tap within<br/>the double-tap time and distance?"}
  T -- yes --> R["Heights back to default<br/>(AppState.setPaneHeights(empty))"]
  T -- no --> M["Resize: remember border, press y, shares"]
  M --> MV["Pointer move of the same pointer:<br/>shift the border by the distance since the press,<br/>clamped to both neighbours' limits"]
  MV --> P["Repaint with the new shares,<br/>border highlighted"]
  P --> MV
  MV --> U["Pointer up / cancel"]
  U --> S{"Shares changed?"}
  S -- yes --> W["AppState.setPaneHeights(): notify, store paneHeights"]
  S -- no --> N["Count as a border tap"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class PaneHeights {
    +Map~ChartPane,double~ shares
    +double priceMin$
    +double priceMax$
    +double subMin$
    +double subMax$
    +sharesFor(List~ChartPane~ kinds) List~double~
    +moveBorder(List~double~ shares, int border, double dy) List~double~
    +toJson() Map
    +fromJson(Object json)$ PaneHeights
  }
  class PaneLayout {
    +double plotHeight
    +List~double~ subShares
    +subPaneHeight(int k) double
    +subPaneTop(int k) double
    +borderAt(double y) int
  }
  class SubPane {
    <<sealed>>
    +ChartPane kind
  }
  class CandleChart {
    +PaneHeights paneHeights
    +onPaneHeightsChanged
  }
  class AppState {
    +PaneHeights paneHeights
    +setPaneHeights(PaneHeights h) Future~bool~
  }
  class SettingsStore {
    +loadPaneHeights() Future~PaneHeights?~
    +savePaneHeights(PaneHeights h) Future~void~
  }
  CandleChart ..> PaneHeights : shares for its sub-panes
  CandleChart ..> PaneLayout : border hit, positions
  CandleChart --> SubPane : kinds
  AppState --> PaneHeights
  AppState ..> SettingsStore : load / save
```

### Data and persistence

- Key `paneHeights`: `{"v": 1, "shares": {"<pane kind>": <share>, ...}}`, only kinds the user resized; the price pane
  is never stored (it is the rest).
- Missing key: today's layout. Unreadable JSON or wrong version: ignored (today's layout). An entry with an unknown kind
  or a share outside 8 %–50 %: that entry ignored.
- A kind never resized uses today's equal share for the number of sub-panes shown; if the stored shares of the shown
  kinds leave the price pane under 30 %, they are scaled down together for that chart only.

## Impact on Existing Code

- `lib/widgets/candle_chart.dart`: `PaneLayout` with per-sub-pane shares (today's rule when none are given),
  `borderAt()`; `SubPane.kind`; the chart state handles border presses before every other gesture; painter highlights
  the pressed border; `MouseRegion` for the cursor.
- `lib/models/pane_heights.dart` (new): the stored value, limits and the two pure calculations.
- `lib/state/app_state.dart`, `lib/data/settings_store.dart`: the app-wide value, as `moonPhases` / `dateLines`.
- `lib/screens/chart_screen.dart`: passes the heights and the callback.
- Stored data: one new key; nothing migrated; older versions ignore it.
- Existing tests that use `PaneLayout` keep their expectations (the default rule is unchanged).

## Test Plan

- Unit tests: shares for a chart (stored, default, mixed, scaled down, one sub-pane raised to 10 %), border moves at
  every limit and the sum staying one, JSON round trip and bad data; `PaneLayout` with unequal shares and `borderAt()`.
- State / persistence: `setPaneHeights()` validation, no write when unchanged, reload after restart, reset and make
  default leave the heights.
- Widget flows: drag each kind of border; limits; press on a border with a drawing tool or a selected vertical line;
  two fingers; tap and long press on a border do nothing else; double tap resets; another symbol uses the same shares;
  pane order and sub-pane switches; screen height change; mouse cursor; highlighted border; timing of a drag frame.

## Open Items

- Whether a border press inside a tappable sub-pane legend (MVRV / stablecoin retry, at the top of the pane) should
  stay the legend's: the border zone overlaps the legend's first pixels. (Settled in the Spec Kit documents: research
  D12, the legend keeps its taps.)

## Decision Log

- The pure calculations are free functions `resolveSubShares()` / `resizeBorder()` next to `PaneHeights`, and the
  sub-pane kind is `SubPane.pane` (the Spec Kit names), not `sharesFor()` / `moveBorder()` / `SubPane.kind`.
- Shares that do not fit are scaled on their part above 8 % (this document said "scaled down together", which taken
  literally could go below the limit).
- The border follows the pointer only past the touch slop; a press that lifts within it is a border tap, and the double
  tap is measured with pointer time stamps.
- The open item on tappable legends was settled as research D12: under such a legend only the 12 px above the border
  resize.
