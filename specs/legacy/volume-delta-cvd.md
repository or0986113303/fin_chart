# Volume Delta and Cumulative Volume Delta (CVD)

- Date: 2026-11-19
- Branch: `feature/cvd-delta`
- Status: Implemented (design written after the fact)

## Background and Goals

Following the order flow indicators of ExoCharts and ATAS, the chart gains:

- **Delta**: "aggressive buy volume − aggressive sell volume" per candle, showing which side drove
  the trading in that candle.
- **CVD** (Cumulative Volume Delta): the running sum of Delta, showing the trend of buying and selling
  pressure over time; often compared with price to spot divergences.

The user sees one sub-pane: a red/green Delta histogram plus a CVD line, each of which can be
switched on and off.

## Requirements and Constraints

- Delta and CVD are switched independently; CVD can restart its sum "never / daily / weekly"
  (in UTC, matching how ATAS resets per session).
- Settings are saved; corrupt data falls back to defaults.
- Constraints:
  - Only the public REST API of `data-api.binance.vision` is available. Column 10 of a kline is the
    taker buy base asset volume, so Delta can be computed per candle, but buy/sell volume per price
    level is not available.
  - Indicators must be pure functions independent of Flutter, returning a list as long as the input
    with `null` for missing values.
  - Other data sources may not provide taker buy volume; the UI must show "—" instead of failing.

## Options

### Data source

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A. Kline taker buy volume | `Delta = 2 × takerBuy − volume` | No extra requests or packages; in sync with the existing candles | Candle level only, no per-price footprint |
| B. Individual trades `aggTrades` | Download trades and aggregate them per candle and price | Enables a real footprint (the core of ExoCharts / ATAS) | Large data volume (millions of trades for 1000 daily candles), needs paging and rate limiting, far from the current architecture |

**Choice: A**. Delta/CVD start at candle level; the footprint is an open item for a later design.

### Presentation

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A. Two separate sub-panes | One for Delta, one for CVD | Separate scales, simple implementation | Takes two sub-panes of height; the price pane gets shorter |
| B. One sub-pane, separate scaling | Delta histogram and CVD line overlaid | Saves space, direct comparison | The right axis can only label one series |

**Choice: B** (requested by the user). The right axis labels CVD (in the line color); with only Delta
on, it labels Delta's bounds and 0. CVD is drawn as a connected line (first implemented as wickless
candles, see the decision log).

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screenLayer["screens"]
    chart["ChartScreen<br/>_subPane(ChartPane.delta)"]:::changed
  end
  subgraph widgetLayer["widgets"]
    cc["CandleChart / CandleChartPainter<br/>_paintDelta()"]:::changed
    sheet["IndicatorSheet<br/>Delta / CVD section"]:::changed
  end
  subgraph stateLayer["state"]
    appState["AppState<br/>delta / cvd"]:::changed
  end
  subgraph dataLayer["data"]
    bin["BinanceRepository<br/>parseKlines()"]
    store["SettingsStore<br/>delta / cvd keys"]:::changed
  end
  subgraph indicatorLayer["indicators"]
    vd["volume_delta.dart<br/>volumeDelta() / cumulativeDelta()"]:::new
  end
  subgraph modelLayer["models"]
    candle["Candle<br/>+takerBuyVolume"]:::changed
    dcfg["DeltaConfig"]:::new
    ccfg["CvdConfig<br/>reset: CvdReset"]:::new
  end
  util["util/format<br/>formatSignedVolume()"]:::changed

  bin --> candle
  chart --> vd
  chart --> appState
  chart --> cc
  sheet --> appState
  appState --> store
  appState --> dcfg
  appState --> ccfg
  ccfg --> vd
  cc --> util

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow: from klines to the sub-pane

```mermaid
flowchart TD
  A["Binance klines: column 6 volume, column 10 takerBuyVolume"] --> B["Candle.fromBinance()<br/>takerBuyVolume = null when the column is missing"]
  B --> C["ChartScreen: deltas = volumeDelta(volumes, takerBuys)"]
  C --> D{"Delta or CVD enabled?"}
  D -- no --> Z["No sub-pane"]
  D -- yes --> E{"CVD enabled?"}
  E -- yes --> F["cumulativeDelta(deltas, times, reset)"]
  E -- no --> G["cvd = null"]
  F --> H["DeltaPane(deltas or null, cvd or null)"]
  G --> H
  H --> I["CandleChartPainter._paintDelta()"]
  I --> J["Delta: histogram on a scale centered at 0"]
  I --> K["CVD: line scaled to its own bounds in the visible range"]
```

### Flow: CVD accumulation and reset

```mermaid
flowchart TD
  S["total = 0, i = 0"] --> A{"i < n?"}
  A -- no --> done["return out"]
  A -- yes --> B{"i > 0 and reset ≠ none<br/>and sessionStart(t[i]) ≠ sessionStart(t[i-1])?"}
  B -- yes --> C["total = 0"]
  B -- no --> D
  C --> D{"delta[i] == null?"}
  D -- yes --> E["out[i] = null (total unchanged)"]
  D -- no --> F["total += delta[i]<br/>out[i] = total"]
  E --> N["i++"]
  F --> N
  N --> A
```

`sessionStart`: `daily` is 00:00 of the UTC date; `weekly` is 00:00 UTC on that week's Monday.

### Class diagram

```mermaid
classDiagram
  class SubPane {
    <<sealed>>
  }
  class DeltaPane {
    +String deltaLabel
    +List~double~ deltas
    +String cvdLabel
    +List~double~ cvd
    +Color cvdColor
  }
  class CvdReset {
    <<enumeration>>
    none
    daily
    weekly
  }
  class DeltaConfig {
    +bool enabled
    +label String
    +fromJson(json)$ DeltaConfig
    +toJson() Map
  }
  class CvdConfig {
    +bool enabled
    +CvdReset reset
    +int lineColor$
    +label String
    +fromJson(json)$ CvdConfig
    +toJson() Map
  }
  class Candle {
    +double volume
    +double takerBuyVolume
  }
  class AppState {
    +DeltaConfig delta
    +CvdConfig cvd
    +setDelta(config) Future~bool~
    +setCvd(config) Future~bool~
  }
  class CandleChartPainter {
    -_deltaRange(frame, pane)
    -_cvdRange(frame, pane)
    -_paintDelta(canvas, frame, pane)
  }

  SubPane <|-- DeltaPane
  SubPane <|-- VolumePane
  SubPane <|-- RsiPane
  SubPane <|-- MacdPane
  CvdConfig --> CvdReset
  AppState *-- DeltaConfig
  AppState *-- CvdConfig
  ChartScreen ..> DeltaPane : creates
  ChartScreen ..> Candle : volume / takerBuyVolume
  CandleChartPainter ..> DeltaPane : paints
  SettingsStore ..> DeltaConfig : toJson / fromJson
  SettingsStore ..> CvdConfig : toJson / fromJson
```

`DeltaPane.deltas` and `cvd` are really `List<double?>?` (`null` as a whole means the series is off;
at least one must be present). `Candle.takerBuyVolume` is `double?`.

### Data and persistence

| Key | JSON | Default | When corrupt |
| --- | --- | --- | --- |
| `delta` | `{"enabled": bool}` | off | default |
| `cvd` | `{"enabled": bool, "reset": "none" \| "daily" \| "weekly"}` | off, never reset | unknown reset name → `byName` throws → default |

## Impact on Existing Code

- `Candle` gains a nullable `takerBuyVolume`; existing constructor calls need no change.
- `CandleChartPainter`: the MACD range calculation uses the shared `_paddedRange()` / `_unpadded()`,
  and the zero line uses `_drawZeroLine()`; behavior unchanged.
- `_drawAxisLabels()` text color can vary per sub-pane (the CVD scale uses the line color).

## Test Plan

- `test/indicators/volume_delta_test.dart`: Delta formula, missing values, length mismatch; CVD without
  reset, sum kept across missing values, daily / weekly reset, reset after missing values, reset without times.
- `test/data/binance_repository_test.dart`: parsing column 10, `null` when the column is missing.
- `test/util/format_test.dart`: `formatSignedVolume()` adds `+` to positive values.
- `test/state/app_state_test.dart`: defaults, saving, corrupt data, notifying only on change.
- `test/widget/app_flow_test.dart`: `FakeRepository` Delta alternating ±0.5; switching, CVD equals the
  candle's Delta after a daily reset, vertical position relative to volume / RSI, the sub-pane stays
  when only one of the two is on.

## Open Items

- Per-price footprint (`aggTrades` or the WebSocket trade stream).
- CVD resets in UTC; whether the user's time zone or exchange sessions are needed.
- After live updates (WebSocket), Delta/CVD of the last candle must update too.

## Decision Log

- **CVD changed from candles to a connected line and merged with Delta into one sub-pane**: CVD was
  first a separate sub-pane of wickless candles (open = previous sum, close = this candle's sum,
  following ExoCharts). The user asked for a connected line in the Delta sub-pane;
  `cumulativeDelta()` therefore returns only the running sum (`CvdResult` removed) and `CvdPane` was
  merged into `DeltaPane`.
- This document was written after the implementation (the design-first rule was introduced after this feature).
- 2026-11-20: moved from `docs/design/` to `specs/legacy/` and translated to English (`001-spec-kit-integration`).
