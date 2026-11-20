# Vertical Pane Order (movable price and sub-panes)

- Date: 2026-11-19
- Branch: `feature/cvd-delta`
- Status: Implemented (design written after the fact)

## Background and Goals

The price pane used to be fixed at the top, and the sub-panes followed a fixed
"volume → RSI → MACD" order. The user wanted to **reorder every pane, the price pane included**,
and keep the order the next time the app opens.

## Requirements and Constraints

- Orderable panes: price (candles), volume, Delta/CVD (one sub-pane), RSI, MACD. The price pane can
  also move between the sub-panes or to the bottom.
- The order is saved; corrupt data falls back to the default order. Saved data must stay compatible
  when new sub-pane types are added later.
- Disabled sub-panes are not drawn but keep their place in the order.
- Heights keep the existing rule: sub-panes take 30% to 50% in total, each sub-pane has the same
  height, and the price pane takes the rest.
- Requirement confirmed with the user first: "change the position" means the vertical order; it
  does not include dragging to resize panes or panning a pane's scale vertically.

## Options

### Interaction

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A. Up / down buttons in the indicator sheet | One row per pane with up and down arrows | Easy to tap on phone and web, easy to test, consistent with the existing sheet | Moving several places takes several taps |
| B. Drag to reorder in the sheet | `ReorderableListView` | One drag to the target | Conflicts with the scroll gesture of the scrollable bottom sheet; less stable tests |
| C. Drag the legend on the chart | Long press and drag a sub-pane legend | Most direct | Conflicts with the chart's existing drag scrolling and long-press crosshair |

**Choice: A**.

### Representing the price pane position

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A. `pricePaneIndex` | `CandleChart` keeps taking the `subPanes` list plus "how many sub-panes are above the price pane" | Smallest change to the `CandleChart` API; sub-pane painting unchanged | The price pane and sub-panes are represented differently |
| B. Make the price pane a kind of `SubPane` | One unified list | Consistent concept | The price legend, price scale, last price label, bands and moving averages would all move into a new class; large change |

**Choice: A**, with all position calculations in `PaneLayout`.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screenLayer["screens"]
    chart["ChartScreen<br/>sub-panes from paneOrder<br/>computes pricePaneIndex"]:::changed
  end
  subgraph widgetLayer["widgets"]
    sheet["IndicatorSheet<br/>pane order section"]:::changed
    cc["CandleChart<br/>+pricePaneIndex"]:::changed
    layout["PaneLayout<br/>pane positions and separators"]:::new
    painter["CandleChartPainter"]:::changed
  end
  subgraph stateLayer["state"]
    appState["AppState<br/>paneOrder / movePaneBy / setPaneOrder"]:::changed
  end
  subgraph dataLayer["data"]
    store["SettingsStore<br/>paneOrder (string list)"]:::changed
  end
  subgraph modelLayer["models"]
    order["pane_order.dart<br/>ChartPane, parsePaneOrder, movePane"]:::new
  end

  sheet --> appState
  chart --> appState
  chart --> cc
  cc --> layout
  cc --> painter
  painter --> layout
  appState --> order
  appState --> store
  store --> order

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow: moving a pane

```mermaid
sequenceDiagram
  actor U as User
  participant S as IndicatorSheet
  participant AS as AppState
  participant SS as SettingsStore
  participant C as ChartScreen
  participant CC as CandleChart

  U->>S: tap "move up" on a row
  S->>AS: movePaneBy(pane, -1)
  AS->>AS: movePane(order, pane, -1)
  alt already at the top (returns null)
    AS-->>S: false (the button is disabled anyway)
  else can move
    AS->>AS: setPaneOrder(next): every pane exactly once
    AS-->>C: notifyListeners()
    AS->>SS: savePaneOrder(next)
    C->>C: walk paneOrder, skip disabled sub-panes
    C->>CC: subPanes + pricePaneIndex
    CC->>CC: PaneLayout computes positions; legends move along
  end
```

### Flow: sub-panes and price pane position from the order

```mermaid
flowchart TD
  A["subPanes = [], pricePaneIndex = 0"] --> B{"Next pane?"}
  B -- none --> Z["CandleChart(subPanes, pricePaneIndex)"]
  B -- yes --> C{"pane == price?"}
  C -- yes --> D["pricePaneIndex = subPanes.length"]
  C -- no --> E{"_subPane(pane) not null?<br/>(sub-pane enabled)"}
  E -- yes --> F["subPanes.add(...)"]
  E -- no --> B
  D --> B
  F --> B
```

### Flow: reading the saved order

```mermaid
flowchart TD
  A["prefs.getStringList('paneOrder')"] --> B{"Present with the right type?"}
  B -- no --> D["null → default order"]
  B -- yes --> C{"Every name known and unique?"}
  C -- no --> D
  C -- yes --> E["Append missing ChartPane values in default order"]
  E --> F["Use that order"]
```

### Class diagram

```mermaid
classDiagram
  class ChartPane {
    <<enumeration>>
    price
    volume
    delta
    rsi
    macd
    +String label
    +List~ChartPane~ defaultOrder$
  }
  class PaneOrderFunctions {
    <<utility>>
    +isValidPaneOrder(order) bool
    +parsePaneOrder(names) List~ChartPane~
    +movePane(order, pane, step) List~ChartPane~
  }
  class AppState {
    +List~ChartPane~ paneOrder
    +movePaneBy(pane, step) Future~bool~
    +setPaneOrder(order) Future~bool~
  }
  class SettingsStore {
    +loadPaneOrder() Future
    +savePaneOrder(order) Future
  }
  class CandleChart {
    +List~SubPane~ subPanes
    +int pricePaneIndex
  }
  class CandleChartPainter {
    +int pricePaneIndex
  }
  class PaneLayout {
    +double plotHeight
    +int subPaneCount
    +int pricePaneIndex
    +priceTop double
    +priceBottom double
    +subHeight double
    +subPaneTop(k) double
    +separators List~double~
  }

  AppState --> ChartPane : holds the order
  AppState ..> PaneOrderFunctions : movePane / isValidPaneOrder
  SettingsStore ..> PaneOrderFunctions : parsePaneOrder
  ChartScreen ..> ChartPane : walks in order
  ChartScreen ..> CandleChart : creates
  CandleChart ..> PaneLayout : legend positions
  CandleChartPainter ..> PaneLayout : paint positions
  IndicatorSheet ..> AppState : movePaneBy
```

`PaneOrderFunctions` is not a real class; it stands for the top-level functions in `pane_order.dart`.
`parsePaneOrder` / `movePane` may return `null`.

### Layout calculation

With `n` sub-panes, `k = pricePaneIndex` (clamped to 0..n), sub-pane height `h` and price pane
height `H`:

- `priceTop = k × h`, `priceBottom = priceTop + H`
- Top of sub-pane `i`: `i × h` when `i < k`, otherwise `priceBottom + (i − k) × h`
- Separators: every pane top greater than 0

The price pane's `yOf()` adds `priceTop`; clipping, price labels, the crosshair and the last price
label are bounded by `priceTop..priceBottom`.

### Data and persistence

| Key | Type | Default | When corrupt |
| --- | --- | --- | --- |
| `paneOrder` | `List<String>` (`ChartPane.name`) | `price, volume, delta, rsi, macd` | Unknown or duplicate names, wrong type → default order; missing names are appended |

## Impact on Existing Code

- `CandleChart` / `CandleChartPainter` gain `pricePaneIndex` (default 0, keeping the old behavior);
  `shouldRepaint` includes it.
- `ChartScreen` builds its sub-panes in order through `_subPane()`.
- The OHLC text of the price legend gets `Key('price-legend')` so tests can find it.
- A new sub-pane type needs, besides its `SubPane` subclass, a `ChartPane` value and branches in
  `_subPane()` and `IndicatorSheet._paneShown()` (both are `switch` statements, so the analyzer reminds you).

## Test Plan

- `test/models/pane_order_test.dart`: parsing and filling in, unknown or duplicate names, moving up and
  down with bounds, validity check.
- `test/widget/pane_layout_test.dart`: positions and separators with the price pane at the top, middle,
  bottom and without sub-panes; out-of-range indexes are clamped.
- `test/state/app_state_test.dart`: default order, saving after a move, no notification at the bounds
  or for invalid orders, corrupt data.
- `test/widget/app_flow_test.dart`: "disabled" marker, "move up" disabled at the top, legend positions
  and `pricePaneIndex` after moving RSI and the price pane.

## Open Items

- Dragging separators to resize panes, vertical panning / zooming per pane (not included).
- Whether each symbol / interval should remember its own order (`CLAUDE.md` roadmap item 3).

## Decision Log

- This document was written after the implementation (the design-first rule was introduced after this feature).
- 2026-11-20: moved from `docs/design/` to `specs/legacy/` and translated to English (`001-spec-kit-integration`).
