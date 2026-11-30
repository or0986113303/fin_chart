# More Market Sources: Bybit, Hyperliquid, Coinbase (legacy design format)

- Date: 2026-11-29
- Branch: `018-more-market-sources`
- Status: Confirmed (2026-11-29)

> Required for every feature (Constitution "Dual Design Documents"). Written from `spec.md` and the current code,
> without copying from `plan.md`, so `format-comparison.md` can compare the two.
> Spec Kit artifacts remain authoritative for implementation.

## Background and Goals

Since 017 every row, search result and chart names its source, but the only source is Binance spot. Coins Binance does
not list (KAS was the owner's example) cannot be followed, and perpetual futures are missing. This feature adds Bybit
spot and perpetual, Hyperliquid spot and perpetual, and Coinbase spot. The user sees:

- a search over all six markets, narrowed by source and market kind;
- rows of every market in the same lists and groups, with the source mark (017) and a perpetual mark;
- charts, indicators, drawings and alerts on every market, as for Binance;
- a failing source affecting only its own rows, charts, search results and alerts.

Reference: the TradingView mobile app, where one symbol exists once per exchange (BINANCE:BTCUSDT, BYBIT:BTCUSDT.P).

## Requirements and Constraints

- Functional (spec FR-001–FR-011):
  - six markets, public data only;
  - an entry is source + market + symbol; everything stored before is Binance spot, old links open Binance spot;
  - search with source and kind filters, failure notices with retry;
  - live prices and change since 00:00 UTC on every row; candles on all five intervals with live updates;
  - Delta / CVD show "—" without taker buy volume; MVRV Z follows the base coin;
  - alerts per entry, named by source (and kind) in notifications and the alert list.
- Non-functional:
  - 200 mixed entries as smooth as 200 Binance entries today (SC-004);
  - Android and web, so every service must answer cross-origin requests;
  - up to six live connections for prices (one per market in use) plus one per open chart and the alert monitor's.
- Constraints:
  - screens never call HTTP directly; a market is a `MarketRepository` (architecture principle, restated by the owner
    on 2026-11-29: a repository plus one market value, screens unchanged after this feature);
  - `AppState` mutators and `SettingsStore` keys work on strings today (`watchlist`, `setup.<SYMBOL>`,
    `view.<SYMBOL>.<iv>`, `drawings.<SYMBOL>`, group members);
  - the services differ: candle limits per request, newest-first answers, symbols in mixed case (Hyperliquid `kPEPE`),
    internal pair codes (Hyperliquid spot `@107`), no kline stream on Coinbase, request weight budgets.

## Options

### Identity of an entry

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A string key in the places that hold a symbol today: the bare symbol for Binance spot, `<market>:<symbol>` for the rest | no migration; old data is Binance spot by construction; `AppState` and `SettingsStore` signatures stay | every place that reads a symbol must parse the key; keys contain `:` and `/` |
| B | A structured entry (`{source, kind, symbol}`) stored as JSON, all old keys migrated on the first start | explicit types everywhere | a one-way migration of every stored key; a failed or half-done migration loses data (SC-002); a downgrade loses everything |
| C | Separate stores per source (key prefixes `bybit.watchlist`, ...) | Binance code untouched | groups and one list across sources become merges of several stores; sorting and manual order across sources are hard |

**Choice**: A. FR-003 / SC-002 are guaranteed without any migration code, and the string keys fit every existing
mutator. A parsed value type gives the typed view where it is needed (repository, coin, title).

### Reaching the markets

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | One repository per market, a directory maps the market to its repository; feeds group their keys by market | each market fails, reconnects and retries on its own (FR-009); a new market is one repository | `PriceFeed` and `AlertMonitor` change from one repository to several |
| B | One composite `MarketRepository` that routes each call by key prefix; screens keep one repository | screens and feeds nearly unchanged | a single `LiveStatus` per stream cannot say which market is down; one failing market fails a whole `fetchPrices()`; the search cannot name the failing source |

**Choice**: A. Option B hides exactly the information US4 needs.

### Live candles on Coinbase (no candle stream)

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Build the newest candle from the trade stream, seeded by a REST fetch; fetch the finished candle again when its period ends | live like the other sources | the folded volume can differ slightly until the refetch |
| B | Poll the newest candle every few seconds | simple | request budget, delay, not live |

**Choice**: A.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph screens
    WL["WatchlistScreen"]:::changed
    SS["SymbolSearchScreen"]:::changed
    CS["ChartScreen"]:::changed
    AS["AlertsScreen"]:::changed
  end
  subgraph state
    PF["PriceFeed (per market)"]:::changed
    AM["AlertMonitor (per market)"]:::changed
    CF["CandleFeed"]
    MF["MvrvFeed (by coin)"]:::changed
    ST["AppState (listing keys)"]
  end
  subgraph models
    LI["Listing (market + symbol)"]:::new
    MK["Market (6 values)"]:::new
    SRC["MarketSource (4 values)"]:::changed
  end
  subgraph data
    DIR["MarketDirectory"]:::new
    BN["BinanceRepository"]
    BY["BybitRepository (spot / linear)"]:::new
    HL["HyperliquidRepository (spot / perp)"]:::new
    CB["CoinbaseRepository"]:::new
    LC["LiveConnection (+ subscribe, keep-alive)"]:::changed
  end
  subgraph routing
    RT["ChartRoute (listing key)"]:::changed
  end
  WL --> PF
  WL --> SS
  CS --> CF
  CS --> MF
  AS --> ST
  PF --> DIR
  AM --> DIR
  SS --> DIR
  CS --> DIR
  DIR --> BN
  DIR --> BY
  DIR --> HL
  DIR --> CB
  BY --> LC
  HL --> LC
  CB --> LC
  BN --> LC
  WL --> LI
  CS --> LI
  LI --> MK
  MK --> SRC
  CS --> RT
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram: watchlist prices and day opens per market

```mermaid
flowchart TD
  A["Shown list changes or app resumes"] --> B["Group listing keys by market"]
  B --> C["Per market: open price stream, then fetch prices"]
  C --> D{"Fetch ok?"}
  D -- no --> E["Only this market's rows: no price, not-live mark; retry on refresh"]
  D -- yes --> F["Overlay live prices on this market's rows"]
  F --> G{"Today's open known for every row of this market?"}
  G -- yes --> H["Keep the known opens, no request"]
  G -- no --> I["Fetch opens of the missing rows only (rate budget per market)"]
  I --> J{"Some rows still missing?"}
  J -- yes --> K["Retry the missing rows after 2, 4, 8 s; merge, never replace"]
  J -- no --> L["Changes shown; refetch after 00:00 UTC"]
  K --> L
```

### Flow diagram: a Hyperliquid stream connects

```mermaid
flowchart TD
  A["Connect"] --> B{"Catalog loaded?"}
  B -- no --> C["Fetch meta / spotMeta"]
  C --> D{"Ok?"}
  D -- no --> E["Report reconnecting; back off as LiveConnection"]
  E --> A
  D -- yes --> F["Keep only symbols in the catalog"]
  B -- yes --> F
  F --> G["Subscribe allMids / candle for known coins only"]
  G --> H["Ping every 30 s; skip acknowledgements"]
```

### Flow diagram: Coinbase live candle

```mermaid
flowchart TD
  A["Connect: subscribe market_trades + heartbeats"] --> B["Fetch the newest candles (seed)"]
  B --> C["Fold buffered and new trades into the newest candle"]
  C --> D{"Trade after the period end?"}
  D -- no --> C
  D -- yes --> E["Emit the folded candle closed; start a new one"]
  E --> F["Fetch the finished candle once; replace it"]
  F --> C
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class MarketRepository {
    <<interface>>
    fetchPrices()
    fetchCandles(symbol, interval, limit)
    fetchDayOpens(symbols)
    watchPrices(symbols)
    watchCandles(symbol, interval)
  }
  MarketRepository <|.. BinanceRepository
  MarketRepository <|.. BybitRepository
  MarketRepository <|.. HyperliquidRepository
  MarketRepository <|.. CoinbaseRepository
  class Market {
    <<enumeration>>
    binanceSpot
    bybitSpot
    bybitPerpetual
    hyperliquidSpot
    hyperliquidPerpetual
    coinbaseSpot
    id
    source
    kind
  }
  class Listing {
    market
    symbol
    key
    coin
    parse(key)$
  }
  class MarketDirectory {
    repositoryOf(market)
  }
  Listing --> Market
  Market --> MarketSource
  Market --> MarketKind
  MarketDirectory *-- MarketRepository
  PriceFeed --> MarketDirectory
  AlertMonitor --> MarketDirectory
  ChartScreen ..> Listing : parses its key
  ChartScreen ..> MarketDirectory : repository for CandleFeed
  BybitRepository ..> LiveConnection
  HyperliquidRepository ..> LiveConnection
  CoinbaseRepository ..> LiveConnection
  CoinbaseRepository ..> foldTrade : live candle
```

### Data and persistence

- No new keys. The existing keys hold listing keys: `watchlist`, group members, `setup.<KEY>`, `view.<KEY>.<iv>`,
  `drawings.<KEY>`. A Binance spot key is the bare symbol, so every stored value of an earlier version is valid and
  unchanged.
- A key that does not parse (unknown market, symbol not matching its market's pattern) is treated like a corrupt value
  today: the entry is shown without price and can be removed; nothing is rewritten.
- Keys keep the source's case: Hyperliquid perpetual names are mixed case (`kPEPE`); only Binance keys are upper-cased.
- Day opens and prices stay in memory per run, keyed by listing key.

## Impact on Existing Code

- `lib/models/`: new `Listing` and `Market`; `MarketSource` gains three values and their bundled icons; `coinOf()` moves
  behind `Listing.coin` with a rule per market.
- `lib/data/`: three repositories with top-level parsers; `LiveConnection` gains messages sent after every connect and a
  keep-alive; `LiveSocket` gains `send`; a directory of repositories.
- `lib/state/`: `PriceFeed` and `AlertMonitor` work per market; `MvrvFeed` is asked by coin, not symbol; `CandleFeed`
  unchanged.
- `lib/screens/`: watchlist rows (perpetual and per-market not-live marks), search (catalogs of all markets, filters,
  failure notices), chart (repository and symbol from the listing, title from the listing), alerts list and
  notifications (`listingTitle`).
- `lib/routing/app_routes.dart`: the second chart route form; the old form stays Binance spot.
- `lib/app.dart`, `lib/main.dart`: build the directory with the real repositories.
- `lib/l10n/`: perpetual mark, search filters and failure notice, listing title, row not-live text.
- Compatibility: stored data unchanged; an older build reading a newer store shows other markets' entries as invalid
  symbols (downgrade not supported).

## Gaps Found While Writing This Document

These come from reading the current code against the spec; they are checked against the Spec Kit documents in
`format-comparison.md`.

1. **Day opens are refetched for every symbol and replaced as a whole.** `PriceFeed._fetchDayOpens()` asks for all
   symbols after every price fetch (refresh, resume) and assigns the result to `_dayOpens`. For Hyperliquid a daily
   candle request costs about 20 of 1 200 weight per minute, so more than about 50 entries cannot all be answered in a
   minute; rows left out of a successful answer are never retried (retries only follow an exception), and the next
   refresh may wipe opens that were known. Proposal: per market, keep the opens that are for today, request only the
   missing rows, merge the answer, and retry while rows are missing.
2. **Search matching upper-cases the query.** `SymbolSearchScreen` compares `symbol.contains(query.toUpperCase())`;
   `kPEPE` never matches `kpepe` or `KPEPE`. Proposal: compare ignoring case on both sides; only the typed-symbol
   fallback (Binance spot) upper-cases.
3. **A Hyperliquid stream needs the catalog before it subscribes.** If the catalog fetch fails, the stream must report
   reconnecting and try again with the usual backoff, not stay connected and silent.
4. **Size-prefixed symbols** (Bybit `1000PEPEUSDT`, Hyperliquid `kPEPE`): their base coin as the source names it has no
   icon and no MVRV values. The spec says the coin follows the source's naming, so they get the badge; see Open Items.

## Test Plan

- Unit tests:
  - `Listing.parse` / `key` round trips on every recorded catalog; old keys are Binance spot; invalid keys → null.
  - base coin rule per market on every recorded catalog.
  - parsers of each source on recorded fixtures: catalogs, prices, candles (order, limits), day opens, stream messages,
    rejections.
  - `foldTrade()`: first trade, same period, next period, out-of-order trade, trade older than the seed.
  - `LiveConnection`: messages sent after every connect (also after a reconnect), keep-alive timing.
- State / persistence:
  - `PriceFeed` with two fake markets: one failing leaves the other's prices, changes and status; day opens merged and
    only missing rows requested (gap 1).
  - `AlertMonitor`: one stream per market; an alert fires only on its own listing's prices.
  - `AppState`: three BTCUSDT entries of different markets keep separate setups, views, drawings, groups; legacy data
    loads as Binance spot.
- Widget flows:
  - search: filters, mixed-case match (gap 2), failure notice and retry, at most 100 results.
  - rows: perpetual mark, per-market not-live mark; chart title line; Delta "—"; MVRV on a Bybit BTC perpetual.
  - old chart URL opens Binance spot; new URL with an encoded `HYPE/USDC`.
  - 200 mixed entries timing (SC-004).
- Integration (real services, emulator and Chrome): per source catalog, candles of five intervals, day open, a live
  price and candle, an unknown symbol as negative control.

## Open Items

- Size-prefixed symbols: strip `1000…` / `k` for the coin icon and MVRV only (display unchanged)? Not asked by the spec;
  the badge is acceptable for now.
- Bybit message rate when one subscribe per topic is sent for many symbols: confirm with the integration test using a
  long watchlist.

## Decision Log

Where the implementation differs from this design, and why. (Filled in during and after implementation.)

- 2026-11-29 (T003): `scripts/test.sh` without arguments runs the timing tests (`*_perf_test.dart`) after the other
  tests with `--concurrency=1` (owner choice): the 017 icons timing test failed twice under the load of parallel
  test isolates while passing alone; no budget or measurement changed.
- 2026-11-29 (T004 / T013): a bare (Binance spot) key accepts any non-empty upper-cased text without `:` or white
  space, not only `[A-Z0-9]{1,20}`: earlier versions stored whatever `addSymbol()` upper-cased, so this keeps FR-003
  for every stored entry (data-model.md updated).
- 2026-11-29 (T018 / T020 / T021): `ChartRoute.symbol`, `CoinAvatar.symbol` and `MvrvFeed.support(symbol)` keep their
  names and now hold listing keys, as `AppState`'s `String symbol` parameters do, instead of the `ChartRoute(key)` /
  `CoinAvatar(listing:)` / `support(asset)` of data-model.md: no caller changes. `mvrvAssetOf(key)` (Coin Metrics
  asset) and `iconCoinOf(key)` (icon and badge coin) derive the coin from `Listing.coin`; `badgeLetters()` takes a
  listing key and gives the same letters for a bare symbol. The Binance chart URL keeps its earlier pattern
  (`[A-Z0-9]{1,20}`), so the 017 route tests hold unchanged.
- 2026-11-29 (T023 / T024): Phase 2 gives `PriceFeed` and `AlertMonitor` the hub but hands only Binance spot keys to the
  Binance repository (other keys would reach the Binance stream and could get the whole connection rejected); the
  per-market work and key translation follow test-first in T034 / T044. `MarketHub.repositoryOf()` returns an
  `UnavailableMarketRepository` (every fetch a network error, empty streams) for a market not offered, and
  `ChartScreen` uses it for a key that does not parse, so no listing ever reads another market's data. Tests of one
  market use `binanceHub(repository)` from `test/support/fake_repository.dart`; the multi-market `FinChartApp` helper
  of T024 is added with its first use in T030. The `listingOf()` test of 017 became the equivalent `Listing.parse`
  test (the empty symbol, never storable, is now an invalid key).
- 2026-11-30 (T044 / T049): the key translation of T044 already needed one subscription per market (an alert on Bybit
  perpetual `BTCUSDT` cannot fire from a Binance-only stream), so `AlertMonitor` keeps one stream per market from T044
  on and resubscribes only a market whose source symbols change; the per-market delivery while hidden and queued
  needed no further change (one `_pending` queue, firings carry the listing key). T048's tests passed on the T044
  code; T049 changed nothing. Alert messages name every listing with `titleOf()`, Binance spot included
  (`BTCUSDT · Binance`, FR-008), so the 009 expectations of the bare symbol in the notification title and the
  SnackBar became `titleOf('BTCUSDT')`.
- 2026-11-30 (T045 / T051): no change. T042 / T043 found nothing keyed by the bare symbol outside the alert monitor;
  the Delta / CVD "—" path of `ChartScreen` already holds for candles without `takerBuyVolume` (T047 on Hyperliquid
  perpetual). `FakeRepository.takerBuyVolume = false` gives such candles in tests.
- 2026-11-30 (T053–T057): `PriceFeed` was already per market from T034, so T055 only exposes `statusOf(market)` and
  `errorOf(market)` (added before T053's tests, which would not compile without them; the edit guard blocks further
  edits on analyzer errors). The search's per-market failure notice and retry were built with US1 (T035), so T057
  changed nothing; T054 adds that a retry reloads only that market. `row-offline-<KEY>` is a small cloud icon after
  the title whose semantics label is `rowNotLive`; the watchlist's `prices-error` banner was left unchanged here (the
  first failing market's error) and replaced on 2026-11-30, see below.
- 2026-11-30 (T059 / T060): no change. `test/widget/mixed_sources_perf_test.dart` compares 200 entries spread over the
  six markets with 200 Binance entries, both with letter badges so that only the markets' cost is measured: about
  −120 to 290 µs more per built row, 75 µs per scrolled row (budget 1 000 µs) and live updates 1.06 times as long
  (budget 1.10). The search is measured on `searchListings()` over 6 000 symbols (1 000 per market): at most 1.4 ms per
  keystroke against a frame of 16.7 ms; the list of at most 100 results is built as before.
- 2026-11-30 (T067, owner decision): the watchlist timing tests (017 `watchlist_icons_perf_test.dart` and 018
  `mixed_sources_perf_test.dart`) measured building over the 7 rows of the default test view, so 7–10 ms of timer noise
  in a 50 ms build was 1–1.4 ms per row and failed the 1 ms budget once each inside full runs (1 059 and 1 487 µs),
  while passing alone. Both now use a tall view (800 × 2400 logical px), which builds 32 rows and checks that at least
  25 were built; the budgets (1 ms per row, live within 10 %) are unchanged. Three runs after the change: 018 −375 to
  179 µs per built row, 017 157 to 517 µs.
- 2026-11-30 (T068–T070, owner decision, spec Clarification of the same day): the watchlist shows one banner per market
  whose last price fetch failed (`prices-error-<market id>`), naming it with the new `AppStrings.marketName(market)`
  (`<source> · <kind>`, also used by the search's failure notice instead of its private helper) and its own error;
  its retry (`prices-retry-<market id>`) calls the new `PriceFeed.refreshMarket(market)`. `pricesError()` takes the
  market name first, so the 003 language-switch flow and the strings test now expect `Binance · Spot` in the text.
