# Daily Stablecoin Issuance and Redemption (legacy design format)

- Date: 2026-12-07
- Branch: `024-stablecoin-supply-flows`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec without copying from
> `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

USDT and USDC are created when dollars enter the crypto market through their issuers and destroyed when dollars leave.
Traders watch the daily amounts as a hint of buying power. The owner asked for "the daily USDT and USDC issued and
redeemed amounts" as a sub-pane. The user sees, under the candles of any chart, the coins created (upward) and
destroyed (downward) per UTC day, USDT and USDC in two colours, or the net change instead; the legend gives the day and
the amounts. The MVRV Z sub-pane, from the same provider, gets the same source credit.

## Requirements and Constraints

- Functional: a sub-pane switched per symbol in the indicator sheet, off by default, movable in the pane order, kept
  with reset / make default; two forms (issued and redeemed, net change); per-day values on daily candles, the week's sum
  on weekly candles, the day's values on shorter candles; legend with crosshair day or latest published day; loading,
  unavailable with retry; both languages; the source credited.
- Non-functional: candles never wait for the data; at most 1 ms more per paint on 1 000 candles; one download per run
  and at most hourly refreshes while yesterday is missing.
- Constraints: a public service without a key, reachable from the browser; screens never call HTTP directly; the data is
  the same for every symbol; indicator settings live in `IndicatorSetup`.
- Data: the probe found Coin Metrics Community (already the MVRV provider) publishes per day the coins created
  (`IssTotNtv`) and the supply (`SplyCur`) of `usdt` and `usdc`; redeemed = created − supply change.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Extend the existing on-chain repository with a stablecoin method; a new app-wide feed holds one series in memory; the chart screen aligns it to the candles and hands a new sub-pane to the chart | reuses the client, paging, errors and the integration group of MVRV; one series for all charts; nothing stored | the repository interface grows; one more feed in `FinChartApp` |
| B | A separate `StablecoinRepository` and feed that also stores the days on the device and only fetches days after the newest stored one | small daily requests after the first run; data offline | storage format, versioning and migration for a 1 MB history; the provider has no "since" parameter for these metrics in the same form, so it saves little; more code to test |
| C | Generalise `MvrvFeed` into an on-chain feed keyed by metric set | one feed class | MVRV's catalog and per-asset logic do not apply; risk to a working feature |

**Choice**: Option A, because it is the MVRV path with the least new code, and the history is small enough to load once
per run.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph app
    APP["FinChartApp"]:::changed
  end
  subgraph data
    OCR["OnChainRepository"]:::changed
    CMR["CoinMetricsRepository"]:::changed
  end
  subgraph state
    SF["StablecoinFeed"]:::new
    AS["AppState"]:::changed
  end
  subgraph indicators
    AL["stablecoin alignment (pure)"]:::new
  end
  subgraph screens
    CS["ChartScreen"]:::changed
  end
  subgraph widgets
    CC["CandleChart / painter"]:::changed
    SP["StablecoinPane"]:::new
    IS["IndicatorSheet"]:::changed
  end
  APP --> SF
  SF --> OCR
  CMR -. implements .-> OCR
  APP --> CS
  CS --> SF
  CS --> AL
  CS --> CC
  CC --> SP
  CS --> IS
  IS --> AS
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  O["Chart opens / interval changes / switch turned on"] --> E{"Stablecoin pane on?"}
  E -- no --> X["Nothing"]
  E -- yes --> F["feed.ensure() (not awaited)"]
  F --> H{"Series loaded and yesterday present?"}
  H -- yes --> R["Use series"]
  H -- no --> T{"Last attempt < 1 h ago and series exists?"}
  T -- yes --> R
  T -- no --> L["Download usdt + usdc days"]
  L --> P{"Success?"}
  P -- yes --> C["Compute flows per coin and day"] --> N["notify → chart rebuilds"]
  P -- no --> U{"Earlier series?"}
  U -- yes --> N
  U -- no --> FAIL["Pane shows unavailable + retry"]
  N --> A["Align to candles: day per candle, week sums"] --> D["Draw stacked bars + legend"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class OnChainRepository {
    <<interface>>
    +fetchMvrvAssets()
    +fetchMvrvDays(asset)
    +fetchStablecoinDays()
  }
  OnChainRepository <|.. CoinMetricsRepository
  class StablecoinFeed {
    +ensure()
    +retry()
    +state
  }
  StablecoinFeed --> OnChainRepository
  class StablecoinFlow {
    +issued
    +redeemed
    +net
  }
  class StablecoinConfig {
    +enabled
    +form
  }
  IndicatorSetup *-- StablecoinConfig
  class SubPane {
    <<sealed>>
  }
  SubPane <|-- StablecoinPane
  SubPane <|-- MvrvPane
  StablecoinPane ..> StablecoinFlow
  ChartScreen ..> StablecoinFeed
  ChartScreen ..> StablecoinPane : builds
```

### Data and persistence

- No new key. `setup.<SYMBOL>` / `defaultSetup` gain `"stablecoins": {"enabled": false, "form": "issuedRedeemed"}`; an unknown
  form reads as `issuedRedeemed`; a missing entry reads as the default.
- `ChartPane` gains a value appended at the end; stored orders without it get it last.
- Downloaded days are kept in memory for the run only.

## Impact on Existing Code

- `lib/data/onchain_repository.dart`, `coin_metrics_repository.dart`: new method and parser.
- New model file(s) for the coins, flows and config; new pure alignment file; new feed.
- `indicator_setup.dart`, `pane_order.dart`, `app_state.dart` (mutator).
- `candle_chart.dart`: new sub-pane class, range, axis labels, painting, legend (and tap pass-through for retry); MVRV
  legend gets the source credit.
- `chart_screen.dart`, `indicator_sheet.dart`, `app.dart`, the three strings files.
- Test fake `FakeOnChainRepository` gains the method; integration group `onchain` gains a stablecoin case.

## Test Plan

- Unit tests: parsing (mixed assets, bad rows), flows (first day, gaps, rounding below zero), alignment for each interval
  and partial weeks, config JSON, pane order.
- State / persistence: feed load sharing, hourly rule with a fake clock, failure and retry; `AppState` mutator,
  reset and make default.
- Widget flows: switch and form in both languages, pane order, legend with and without crosshair, weekly and intraday
  wording, loading / retry, every market, MVRV credit; paint time on 1 000 candles.
- Integration: the real history is plausible; removing the supply column empties the result.

## Open Items

- The exact bar layout when both coins have values: stacked or side by side (to be chosen when painting; stacked reads
  better when zoomed out).
- Colours of the two coins.

## Decision Log

- 2026-12-07: MVRV Z credit added to this feature on the owner's request.

Where the implementation differs from this design, and why (2026-12-08):

- Bars: stacked per candle (USDT first; issuance up, redemption down; in the net form each coin's net, positive up and
  negative down), the open item settled as this design leaned, so both coins stay readable at 1 000 candles.
- Colours: USDT `0xFF4CAF50` (green), USDC `0xFF2196F3` (blue) from the indicator palette, apart from the candle bull and
  bear colours (the second open item); the legend amounts use the same colours.
- Legend without the crosshair: the latest day published for *both* coins, not the latest published day, so the two
  amounts always belong to one day (the Spec Kit research D5; the spec was aligned to it).
- Redemption is clamped at zero (`max(0, created − supply change)`), and the net form is `issued − redeemed`, so both
  forms agree on the one day of rounding noise in the history (2021-03-18); this design stated the formula without the
  clamp.
- The source credit is one text, `AppStrings.onChainSource` ("Coin Metrics", not translated), shared by the stablecoin
  and MVRV Z legends.
- Paint cost: first about 0.84–0.9 ms more on 1 000 daily or weekly candles (timing test run alone), within the 1 ms
  budget but with little margin. A probe showed the axis range built the stacked segments of every visible candle three
  times per paint; `stablecoinAxisRange()` now sums the stacked extremes directly, which brought the cost to about
  0.48–0.55 ms. The rest is mostly the bars (up to four rectangles per candle; an empty pane adds about 0.12 ms, a volume
  pane about 0.28 ms). Drawing the bars as vertices instead of paths would save about 0.14 ms more and was not needed.
- Status: Implemented.
