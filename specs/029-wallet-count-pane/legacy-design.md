# Holder Supply Sub-pane (legacy design format)

- Date: 2026-12-09
- Branch: `029-wallet-count-pane`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying `plan.md`,
> so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The owner wants a "wallet chart" under BTC and ETH charts: how many coins long-term holders (over one year) and
short-term holders (under one year) keep, and how many coins sit in small and large wallets (five balance bands per
coin). Traders read a growing long-term share as conviction and growing large-wallet holdings as accumulation. The app
already shows one on-chain series per day under the candles (MVRV Z, 012; stablecoin flows, 024); this is a third.

## Requirements and Constraints

- Functional: a sub-pane per symbol, off by default, for BTC and ETH listings of every market; two forms (holding
  time, holding amount); daily values aligned with candles (weekly: last day of the week, as holdings are levels);
  legend with the day, the values and the source; loading and retry; pane order, reset, make default and pane heights.
- Non-functional: no added paint cost worth noticing (about 1 ms on 1 000 candles); candles never wait for the values.
- Constraints: only a public source without a key or account (owner rule since 021); stay within its request limits;
  Android and web (the source must allow browser requests); everything testable without the network.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Reuse Coin Metrics Community (`OnChainRepository`), values for the run only | no new source, the 012 / 024 pattern unchanged | Community has no active-supply or supply-by-balance metrics for BTC or ETH: the feature cannot be built on it |
| B | BGeometrics free API without a token, values for the run only | has BTC age bands, BTC balance bands and an ETH "last active 1y+" share | 15 requests a day per address: a few app starts with both forms would exhaust it |
| C | BGeometrics free API, days stored on the device, refreshed incrementally once a day, a request budget in the app | works within the limits; restarts cost nothing | new storage keys and a budget to test; ETH data a week late; no ETH balance bands anywhere keyless |

**Choice**: Option C, because it is the only one that can deliver the data and respect the source's daily cap.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen<br/>holders pane, ensure on open"]:::changed
    IS["IndicatorSheet<br/>holders switch, form"]:::changed
  end
  subgraph state
    AS["AppState<br/>holders config per symbol"]:::changed
    HF["HoldersFeed (app-wide)<br/>stored days, refresh, budget"]:::new
  end
  subgraph data
    HR["HolderSupplyRepository"]:::new
    BG["BGeometricsRepository<br/>HTTP + parsers"]:::new
    SS["SettingsStore<br/>stored series, request times"]:::changed
  end
  subgraph widgets
    CC["CandleChart<br/>HoldersPane painting, legend"]:::changed
  end
  CS --> CC
  CS --> HF
  IS --> AS
  HF --> HR
  BG -. implements .-> HR
  HF --> SS
  AS --> SS
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  O["Chart of a BTC / ETH listing with the holders pane on"] --> E["HoldersFeed.ensure(coin, form)"]
  E --> M{"In memory?"}
  M -- no --> S["Read the stored series"]
  M -- yes --> F
  S --> F{"Newest day older than expected<br/>(BTC: yesterday, ETH: 8 days ago)?"}
  F -- no --> R["Ready: values aligned to the candles"]
  F -- yes --> T{"Last try at least 1 h ago<br/>and budget left?"}
  T -- no --> K["Keep what is stored (or unavailable)"]
  T -- yes --> Q["Request from the newest stored day - 7<br/>(BTC time: 1 request, BTC amount: 6, ETH time: 2)"]
  Q --> OK{"Success?"}
  OK -- yes --> W["Merge, store, ready"]
  OK -- no --> X["Stored series kept, else unavailable with retry"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class HolderSupplyRepository {
    <<abstract>>
    +fetchDays(coin, form, from) Future
  }
  class BGeometricsRepository
  HolderSupplyRepository <|-- BGeometricsRepository
  class HoldersFeed {
    +ensure(coin, form)
    +retry(coin, form)
    +stateOf(coin, form) HoldersState
  }
  class HolderSeries {
    +HolderCoin coin
    +HolderForm form
    +List~HolderDay~ days
  }
  class HolderSupplyConfig {
    +bool enabled
    +HolderForm form
  }
  class HoldersPane
  SubPane <|-- HoldersPane
  HoldersFeed --> HolderSupplyRepository
  HoldersFeed --> HolderSeries
  IndicatorSetup *-- HolderSupplyConfig
  ChartScreen ..> HoldersFeed : ensure, state
  ChartScreen ..> HoldersPane : builds
```

### Data and persistence

- `setup.<SYMBOL>`: `"holders":{"enabled":false,"form":"holdingTime"}`, default off; an unknown form reads as holding
  time; the pane order gains `holders` at the end for older setups.
- `holders.btc.holdingTime`, `holders.btc.holdingAmount`, `holders.eth.holdingTime`: versioned JSON, one row per day with
  the group values (not the raw bands); unreadable: loaded again.
- Request times of the last 24 hours, versioned JSON, for the budget; unreadable: empty.

## Impact on Existing Code

- New: repository and parser file, feed, models, alignment function, sub-pane class and painting branch, strings.
- Changed: `IndicatorSetup`, `ChartPane`, `AppState`, `SettingsStore`, `ChartScreen`, `IndicatorSheet`, `FinChartApp`,
  `main.dart`, the integration manifest.
- Compatible both ways with stored data.

## Test Plan

- Unit tests: parsers on recorded answers (sums per group equal the raw bands), ETH product, balance band unions,
  alignment per interval, series JSON and merge, config JSON.
- State / persistence: the feed with a fake repository (stored first, refresh rule, shared loads, budget across
  restarts, failures with and without a stored series).
- Widget flows: switch, forms, unsupported coins, ETH amount form, legend, retry, every market, pane order, timing.
- Integration: one real request on the web.

## Open Items

- ETH by balance has no keyless source: offer the amount form for BTC only, or drop it for both? (owner, 2026-12-09:
  BTC only)
- ETH values arrive a week late on the free plan; is that acceptable, or should ETH wait for another source? (owner,
  2026-12-09: acceptable)

## Decision Log

- 2026-12-09: option C (BGeometrics without a token, days stored on the device, incremental refresh) taken, as in the
  Spec Kit research D1 / D5; the owner chose the balance form for BTC only and accepted ETH a week late.
- 2026-12-10: the display was settled by the Spec Kit documents (lines on one shared axis, D6), which this document had
  left open; ETH with a balance form copied by "make default" shows the holding time.
- 2026-12-11: the refresh decision of the flow diagram was implemented as drawn (memory, stored days, expected day,
  one hour, budget). One addition: the budget needs the number of requests a load makes (1, 6 or 2), so the repository
  interface reports it (`requestCount()`) instead of the feed knowing the source. A request that fails still counts,
  as the source counts it too.
- 2026-12-11 (after `/speckit-analyze`): the hour between tries of the flow diagram is stored too (`holdersAttempts`),
  so a restart keeps it; a series without stored days tried within the hour shows "unavailable" with the retry.
