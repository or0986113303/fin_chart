# MVRV Z-Score Sub-Pane (legacy design format)

- Date: 2026-11-26
- Branch: `012-mvrv-zscore`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

The owner wants the MVRV Z-Score (reference: the CoinGlass Bitcoin MVRV Z-Score page) next to the candles. It measures
how far the market value of a coin is above its realized value (what holders paid), in standard deviations of the
market value's history; Bitcoin tops have come with high values and bottoms with values below zero. The owner decided:
a sub-pane like RSI and MACD, every asset the on-chain data covers, every interval; the upper zone (7) only for BTC, the
zero line and lower zone for all.

## Requirements and Constraints

- A per-symbol switch "MVRV Z" in the indicator sheet; the sub-pane takes part in the pane order, reset and default.
- Z for a day = (market value − realized value) / standard deviation of market value over all days up to that day.
- Intraday candles use their UTC day's value; weekly candles the last published day of their week; no value → "—".
- Unsupported assets: disabled switch with a reason, no request.
- Loading never blocks the candles; failures show a message with retry.
- Constraints: the exchange (Binance) has no on-chain data, so a second public source without a key is needed;
  indicators are pure functions returning `List<double?>` as long as the candles; screens never call HTTP directly;
  texts through `AppStrings`.

## Options

### Data source

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A public on-chain API with daily market value and MVRV (Coin Metrics Community API), Z computed in the app | free, no key, many assets, whole history in one call | the app computes the Z-Score; values differ from sites that use other realized-value data |
| B | An API that serves the Z-Score ready-made | no computation | the free ones cover BTC only or need a key; would not meet "every asset" |

**Choice**: Option A.

### Where the values live

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Add `fetchMvrv()` to `MarketRepository` | one data interface | the exchange implementation and every fake must implement a method its market does not have |
| B | A separate `OnChainSource` interface with one implementation, and a cache object shared by the app | clean split by data source; fake in tests | one more object passed down from the app |

**Choice**: Option B.

### When to load

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Load on chart open, keep for the app run, reload when the cached copy is from an earlier UTC day | simple; one request per asset per day | the previous day is published some time after midnight; a load just after midnight misses it for the whole day |
| B | Persist the values in `SharedPreferences` and append new days | fast start, less traffic | about half a megabyte of JSON per asset in browser storage; merge logic; the spec does not need it |

**Choice**: Option A, with the cached copy also treated as stale while it lacks yesterday's value (checked again on the
next chart open or interval switch).

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph app
    APP["FinChartApp"]:::changed
  end
  subgraph screens
    CS["ChartScreen"]:::changed
  end
  subgraph widgets
    SHEET["IndicatorSheet"]:::changed
    CC["CandleChart / painter: MvrvPane"]:::changed
  end
  subgraph state
    CACHE["MvrvCache (app-wide)"]:::new
    AS["AppState: setup.mvrv"]:::changed
  end
  subgraph data
    SRC["OnChainSource"]:::new
    CM["CoinMetricsSource (http)"]:::new
  end
  subgraph indicators
    Z["mvrvZScore() / alignToCandles() (pure)"]:::new
  end
  APP --> CACHE
  APP --> CS
  CS --> CACHE
  CS --> Z
  CS --> CC
  SHEET --> AS
  SHEET --> CACHE
  CACHE --> SRC
  CM -. implements .-> SRC
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["Chart opens / interval switch"] --> B{"MVRV Z on for the symbol?"}
  B -- no --> Z0["No sub-pane"]
  B -- yes --> C{"Asset in the catalog?"}
  C -- no --> U["Sub-pane: not available for this asset"]
  C -- "unknown (catalog not loaded)" --> D
  C -- yes --> D{"Cached copy fresh? (today's load and has yesterday)"}
  D -- yes --> P["Align values to candles → paint"]
  D -- no --> L["Load whole history (async); candles shown meanwhile"]
  L --> OK{"Loaded?"}
  OK -- yes --> ZS["Compute Z-Score once → cache"] --> P
  OK -- no --> E["Sub-pane: unavailable, tap to retry"]
  E -- tap --> L
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class OnChainSource {
    <<interface>>
    +supportedAssets() Future~Set~
    +dailyMvrv(asset) Future~List~
  }
  class CoinMetricsSource
  class MvrvCache {
    +statusOf(asset)
    +zScores(asset) Map
    +load(asset)
    +retry(asset)
  }
  class MvrvConfig {
    +bool enabled
  }
  class IndicatorSetup {
    +MvrvConfig mvrv
  }
  class SubPane {
    <<sealed>>
  }
  class MvrvPane {
    +List~double~ values
    +bool upperZone
    +status
  }
  OnChainSource <|.. CoinMetricsSource
  MvrvCache --> OnChainSource
  IndicatorSetup *-- MvrvConfig
  SubPane <|-- MvrvPane
  ChartScreen ..> MvrvCache : load, zScores
  ChartScreen ..> MvrvPane : builds
  IndicatorSheet ..> MvrvCache : supported?
```

### Data and persistence

- `IndicatorSetup` gains `mvrv: {"enabled": false}`; older stored setups read with the default.
- The pane order gains `mvrv` at the end; older saved orders get it appended.
- On-chain values are held in memory only.

## Impact on Existing Code

- `lib/models/indicator_setup.dart`, `lib/models/pane_order.dart`: new config and pane.
- `lib/state/app_state.dart`: a mutator for the switch.
- `lib/widgets/candle_chart.dart`: `MvrvPane` and the painter / legend branches.
- `lib/widgets/indicator_sheet.dart`: the switch and its disabled state.
- `lib/screens/chart_screen.dart`: building the pane, starting loads.
- `lib/app.dart`, `lib/main.dart`: create the source and the cache.
- `lib/l10n/`: texts for "not available", "loading", "unavailable – retry" in both languages.
- New: `lib/data/on_chain_source.dart`, `lib/data/coin_metrics_source.dart`, `lib/state/mvrv_cache.dart`,
  `lib/indicators/mvrv.dart`, `lib/models/mvrv_config.dart`.
- Stored data: compatible; nothing migrates.

## Test Plan

- Unit tests: Z-Score on a few hand-computed days and the zero-deviation case; alignment for 1h, 1d, 1w and gaps;
  parsing of the source's JSON (good, bad rows, error status); base asset from symbols.
- State / persistence: the switch per symbol, reset and default; the cache loads once, shares a load in flight,
  treats a copy without yesterday as stale, retries.
- Widget flows: switch on → sub-pane with value; unsupported asset → disabled switch; failure → retry; pane order;
  restart; both languages; paint cost with the pane on.

## Open Items

- How the symbol's base asset is found (strip known quote currencies, or ask the exchange for its symbol list with base
  assets): to be settled in implementation; stripping is enough for USDT-quoted pairs.
- How often a stale copy is checked again during one day: on chart open and interval switch only, or also on a timer.

## Decision Log

Where the implementation differs from this design, and why.

- Names: `OnChainSource` / `CoinMetricsSource` / `MvrvCache` became `OnChainRepository` / `CoinMetricsRepository` /
  `MvrvFeed` (the project's existing repository and feed naming); the roles are as drawn.
- Base asset (open item 1): settled as `baseAssetOf()` in a new `lib/models/mvrv_day.dart` (longest known quote suffix,
  lower-cased, matched against the catalog), a file this design did not list.
- Staleness (open item 2): no timer; a copy without yesterday (UTC) is fetched again on chart open, interval switch,
  coming back to the app and a retry, at most once an hour.
- Weekly alignment: a weekly candle takes the latest published day of its seven UTC days, so the current week shows a
  value before its last day is published.
- Added after an owner report (2026-11-27, FR-011): on short intervals the whole visible range can lie after the latest
  published day (Coin Metrics publishes about a day late; 120 candles of 15m cover 30 hours), which left the pane
  empty. The legend of such a candle shows the latest published value and its UTC date after the dash
  (`mvrvLatest()`, `formatUtcDate()` in `lib/util/format.dart`, `AppStrings.mvrvLatest()`); nothing is drawn or
  estimated. Neither format foresaw it.
- The flow diagram above checks the catalog when a chart opens; the implementation first loaded the values without the
  catalog (support stayed "unknown") until Phase 5, which added `ensureCatalog()` before `ensure()` so a copied default
  on an unsupported asset makes no request. The diagram was right.
