# Live Updates and Empty Space Right of the Newest Candle (legacy design format)

- Date: 2026-11-21
- Branch: `005-live-updates`
- Status: Draft, revised on 2026-11-23 after `/speckit-analyze` (see "Revisions after analysis")

> Transition period only (Constitution "Transition Period"). Write this document from the spec
> on your own, without copying from `plan.md`, so `format-comparison.md` can compare the two.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

The chart and the watchlist are snapshots today: data changes only on a manual refresh or an interval
switch. Trading apps (the TradingView mobile app is the reference for features, not for assets) move the
newest candle and the prices as trades happen. Roadmap item 1 asks for exactly this.

What the user sees after this change:

- the newest candle, the last price label, the indicators and their legends change by themselves;
  a new candle starts at each interval boundary;
- watchlist prices change by themselves;
- a small sign in the page when the app is not receiving live data, and automatic recovery without
  gaps;
- the chart can be dragged past the newest candle, leaving an empty area with only grid lines (added
  by the owner as US4).

## Requirements and Constraints

- Functional:
  - live newest candle and new candles on the chart; indicators follow (spec US1);
  - live prices for every watchlist symbol, following additions and removals (US2);
  - not-live sign, automatic reconnect, filling missed candles; the same after the app returns from the
    background (US3);
  - drag, zoom and crosshair are not disturbed by live data; a refresh, interval switch or opening the
    page resets the view as today;
  - empty area right of the newest candle, at most half the chart width, nothing drawn in it except
    grid lines; no candle under the crosshair there (US4).
- Non-functional: chart changes visible within about 3 seconds (the source pushes candle changes every
  2 seconds), watchlist prices within about 2 seconds; Android and Web; works for watchlists of up
  to 50 symbols; mobile data use kept reasonable (no all-market feed).
- Constraints:
  - Binance public market data only, no key. The project notes name the stream host
    `data-stream.binance.vision` and the per-symbol kline stream.
  - Screens never talk to the network directly; everything goes through `MarketRepository`, so tests use
    a fake and another market can be added later.
  - Logic must be testable without UI and without network (Constitution II).
  - Minimal dependencies (Constitution IV); every user-visible text through `AppStrings`.
  - Nothing new is stored.

## Options

### How the live data reaches the app

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Poll the existing REST endpoints every 2 seconds (last 2 candles for the chart, `ticker/price` for the watchlist) | no new package, no connection handling, reuses `fetchCandles()` / `fetchPrices()` | one request every 2 s per page; `ticker/price` returns every symbol (large); request weight limits; "live" is only as fast as the poll |
| B | WebSocket streams through the repository, with a small controller object per page that owns loading, merging and reconnecting | real push data; one connection per page; controllers testable with a fake repository | a WebSocket package for Android + Web; reconnect logic to write |
| C | WebSocket streams handled directly inside `ChartScreen` / `WatchlistScreen` state | fewest new files | the loading, merge and reconnect rules could only be tested through widget tests; screens grow large |

**Choice**: Option B. Push data meets the time goals without load on the source; keeping the rules
in a controller per page follows the testability principle. Option A stays a fallback for a market
without streams (the repository can return no stream at all; the pages then behave as today).

### How the chart knows whether to reset the view

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | The chart compares the old and new candle lists and decides (same first candle time → live update) | no new parameter | a catch-up that returns a shorter window changes the first candle; ambiguous |
| B | The page passes a counter that changes only on loads; any other list change keeps the view | explicit, simple to test | one more parameter on `CandleChart` |

**Choice**: Option B.

### Empty area

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Let the existing scroll offset go below zero (negative = empty candles to the right) | one number still describes the position; painter loops already stop at the newest candle | the meaning of "offset 0" is no longer the left limit; the convention must be rewritten |
| B | A separate right-margin value in pixels next to the offset | old meaning of offset kept | two values for one position; both must be clamped together during zoom |

**Choice**: Option A.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    CS["ChartScreen"]:::changed
    WS["WatchlistScreen"]:::changed
  end
  subgraph controllers["page controllers (state)"]
    CF["CandleFeed"]:::new
    PF["PriceFeed"]:::new
  end
  subgraph widgets
    CC["CandleChart"]:::changed
    VP["ChartViewport (pure)"]:::new
    PA["CandleChartPainter"]
  end
  subgraph data
    MR["MarketRepository"]:::changed
    BR["BinanceRepository"]:::changed
    LC["LiveConnection<br/>reconnect"]:::new
    PS["stream parsers"]:::new
    MG["candle merge (pure)"]:::new
  end
  REST[("Binance REST")]
  WSS[("Binance WebSocket<br/>data-stream.binance.vision")]

  CS --> CF
  WS --> PF
  CS --> CC
  CC --> VP
  CC --> PA
  CF --> MR
  PF --> MR
  CF --> MG
  BR -. implements .-> MR
  BR --> REST
  BR --> LC
  BR --> PS
  LC --> WSS
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram: chart page

```mermaid
flowchart TD
  O["Open chart / switch interval / refresh"] --> L["Controller: start stream, fetch candles"]
  L --> Q{"Stream message while fetching?"}
  Q -- yes --> H["Hold it"]
  Q -- no --> W["Wait for fetch"]
  H --> W
  W --> F{"Fetch ok and still the current request?"}
  F -- "not current" --> D["Drop result"]
  F -- "failed" --> E["Show error and retry button"]
  F -- ok --> M["Apply held messages to the fetched candles<br/>bump the view-reset counter"]
  M --> C["Chart: reset view"]
  U["Stream: candle message"] --> T{"Start time vs newest"}
  T -- same --> R["Replace newest"]
  T -- later --> A["Append"]
  T -- earlier --> I["Ignore"]
  R --> K["Chart keeps view<br/>(aligned stays aligned, scrolled-back keeps its candles)"]
  A --> K
  X["Connection closed or failed"] --> S["Show not-live sign, retry with growing waits ≤ 30 s"]
  S --> Y["Connected again: hide sign"]
  Q60["Connection open but silent for 60 s"] --> RQ["Replace it quietly (no sign)"]
  RQ -- "replacement failed" --> S
  RQ -- "replacement ok" --> Y2["Connected again (sign never shown)"]
  Y --> Z["Fetch again without view reset, apply held messages"]
  Y2 --> Z
  BG["App hidden"] --> P["Stop stream"]
  FG["App shown"] --> Z
```

### Flow diagram: dragging into the empty area

```mermaid
flowchart TD
  G["Drag or zoom"] --> N["New offset = old offset + drag in candles"]
  N --> CL{"offset < −visible / 2 ?"}
  CL -- yes --> LIM["offset = −visible / 2"]
  CL -- no --> MAX{"offset > count − 10 ?"}
  MAX -- yes --> LIM2["offset = count − 10"]
  MAX -- no --> KEEP["keep"]
  LIM --> P["Paint candles first..last only; grid lines full width"]
  LIM2 --> P
  KEEP --> P
  LP["Long press at x"] --> IX{"x right of the newest candle?"}
  IX -- yes --> NONE["No candle selected; legend shows newest"]
  IX -- no --> SEL["Select that candle"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class MarketRepository {
    <<abstract>>
    +fetchCandles(symbol, interval, limit) Future
    +fetchPrices() Future
    +watchCandles(symbol, interval) Stream
    +watchPrices(symbols) Stream
  }
  class LiveEvent {
    <<sealed>>
  }
  class LiveUpdate {
    +value
  }
  class LiveStatusChanged {
    +LiveStatus status
  }
  class LiveResumed
  class CandleFeed {
    +List~Candle~ candles
    +Object error
    +bool loading
    +LiveStatus status
    +int viewResetCount
    +select(interval)
    +reload()
    +pause()
    +resume()
  }
  class PriceFeed {
    +Map prices
    +LiveStatus status
    +setSymbols(symbols)
    +refresh()
    +pause()
    +resume()
  }
  class ChartViewport {
    +double visible
    +double offset
    +pan(delta, count)
    +zoom(visible, count)
    +indexAt(dx, width, count) int
  }
  class ChangeNotifier
  LiveEvent <|-- LiveUpdate
  LiveEvent <|-- LiveStatusChanged
  LiveEvent <|-- LiveResumed
  MarketRepository <|.. BinanceRepository
  ChangeNotifier <|-- CandleFeed
  ChangeNotifier <|-- PriceFeed
  BinanceRepository ..> LiveConnection : creates
  CandleFeed --> MarketRepository
  PriceFeed --> MarketRepository
  ChartScreen --> CandleFeed
  WatchlistScreen --> PriceFeed
  CandleChart *-- ChartViewport
  MarketRepository ..> LiveEvent : streams
```

### Data and persistence

No new settings keys. The view (zoom, offset, empty area) and the live status exist only while the page
is open. The candle message carries the same fields as a REST candle row (including taker buy volume),
so Delta / CVD work for live candles.

## Impact on Existing Code

- `lib/data/market_repository.dart`: two stream methods and the event types.
- `lib/data/binance_repository.dart`: the streams; a new file for reconnecting; parsers for the two
  message kinds.
- `lib/screens/chart_screen.dart`: loading moves into `CandleFeed`; app bar not-live sign; app
  lifecycle.
- `lib/screens/watchlist_screen.dart`: prices come from `PriceFeed`; pause while a chart is on top.
- `lib/widgets/candle_chart.dart`: reset only on the counter; negative offset; crosshair empty-area rule;
  clamping moved to `ChartViewport`.
- `lib/l10n/*`: one text for the not-live sign.
- `pubspec.yaml`: a WebSocket package that works on Android and Web (preferably from the Dart team).
- `test/widget/app_flow_test.dart`: `FakeRepository` needs the two stream methods (no streams by
  default, so existing flows are unchanged); it moves to a shared test support file because the
  controller tests use it too.
- Documents: `specs/architecture.md`, `CLAUDE.md` (chart coordinates, async loading, market data).

## Test Plan

- Unit tests: merge (replace / append / ignore older); message parsers with sample messages;
  `ChartViewport` limits (pan and zoom never exceed half the width of empty area; never before the
  10-candle limit), `indexAt` null in the empty area; reconnect waits and status sequence with a fake
  connection.
- State: `CandleFeed` with a fake repository: messages held during a fetch and applied afterwards; a
  slow fetch of an old interval dropped; catch-up after every reconnect (also the quiet replacement of a
  silent connection) does not bump the view counter; load error shown, live messages not shown (and not
  held) until a load succeeds; pausing during a fetch drops its result. `PriceFeed`: symbol set changes, refresh
  keeps live data, pause / resume.
- Widget flows: live candle visible in the legend; scrolled-back view does not move on a new candle;
  not-live icon appears and disappears; drag into the empty area and long press there; interval switch
  resets the empty area.

## Open Items

Both items below were resolved by the spec and the Spec Kit design; kept here for the comparison.

- ~~Whether a quiet symbol can look like a dropped connection and make the not-live sign appear
  wrongly.~~ Resolved: a connection silent for 60 s is replaced quietly; the sign appears only if the
  replacement fails (spec Edge Cases, FR-008).
- ~~How the chart should behave under the indicator bottom sheet.~~ Resolved: it stays live (research
  Decision 9).

## Revisions after analysis

Changes made on 2026-11-23 after `/speckit-analyze` of the Spec Kit documents, applied here so this
document describes the same design. Neither format had them before the analysis.

- Catch-up on every reconnect: the first design caught up only when the not-live sign went away. The
  quiet replacement of a silent connection never shows the sign, so candles missed on a half-open
  connection would stay missing. Now every reconnect except the first connect triggers a catch-up; the
  connection reports it with its own event (`LiveResumed` in the class diagram), independent of the
  status (spec FR-009).
- Chart time goal relaxed from 2 to 3 seconds (spec SC-001), because the source pushes candle changes
  only every 2 seconds.
- Live messages are not held while a failed load is shown (no fetch is running); the next load fetches
  them. Pausing while a fetch runs drops that fetch's result.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-11-23: implemented as designed (Option B, the counter, the negative offset), with the revisions
  above. Differences found during implementation:
  - The watchlist stream uses `<symbol>@miniTicker` names whose symbol part only is lower case.
  - The page controllers (`CandleFeed`, `PriceFeed`) also restart a load when a reconnect happens during
    it, and keep live messages that arrived during a failed catch-up.
  - The reconnecting connection closes its socket without waiting for it, so that tests on a fake clock
    can cancel it.
  - The watchlist pauses whenever another page is on top (chart or symbol search), not only under a chart.
  - The open items were resolved before implementation (quiet replacement after 60 s; the chart stays
    live under the indicator sheet).
