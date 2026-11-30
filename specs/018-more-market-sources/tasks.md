---

description: "Tasks for 018: more market sources (Bybit, Hyperliquid, Coinbase)"
---

# Tasks: More Market Sources (Bybit, Hyperliquid, Coinbase)

**Input**: Design documents from `/specs/018-more-market-sources/`

**Prerequisites**: plan.md, spec.md, research.md (D1–D15), data-model.md, contracts/market-sources.md, quickstart.md,
legacy-design.md (gaps 1–3 folded into research D4 / D9 / D11)

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1–US4)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit / Write per
  Dart file per message, definitions before their uses

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome); the merge hook runs it again before every merge into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Bundled source icons and the recorded fixtures every parser test reads

- [X] T001 Extract the three source icons from the saved web3icons 4.0.61 modules `.dev/018/src_bybit.svg.js`,
  `.dev/018/src_coinbase.svg.js` and `.dev/018/src_hyper-evm.svg.js` with `svgFromModule()` (a throwaway Dart program
  under `.dev/018/`, not in `lib/` or `tool/`) into `assets/sources/bybit.svg`, `assets/sources/coinbase.svg` and
  `assets/sources/hyperliquid.svg` (research D13); confirm `pubspec.yaml` already declares `assets/sources/` and that
  each file passes `isSvg()`
- [X] T002 [P] Copy the recorded responses from `.dev/018/` into `test/data/fixtures/` (research D3–D5): Bybit
  `tickers` spot and linear, a linear `kline` (BTCUSDT 240) and a spot `kline` (KASUSDT D), the stream transcripts
  `bybit_ws_spot.txt` / `bybit_ws_linear.txt`; Hyperliquid `meta` / `spotMeta` (from the `*AndAssetCtxs` files),
  `allMids`, the BTC 15m and 1d candles, the unknown-coin answer and `hl_ws.txt`; Coinbase `products?product_type=SPOT`,
  the FOUR_HOUR candles, the limit and unknown-product errors and `cb_ws_at.txt`. Large catalogs may be reduced to the
  fields the parsers read, keeping every entry (the base-coin tests run on all of them); file names
  `<source>_<what>.json` / `.txt`
- [X] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass (lock report: no package change)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Markets, listing keys, the hub, the live connection additions and the app wiring every story needs; with
only Binance spot offered the app behaves exactly as before

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

### Tests

- [X] T004 [P] Unit tests for `Market` and `Listing` in test/models/listing_test.dart: every value of data-model.md
  `Market.id` and `Market.fromId`; data-model.md `Listing.key` (bare symbol for Binance spot, `<market id>:<symbol>`
  otherwise) and `Listing.parse` round trips; the symbol patterns of data-model.md `Listing.symbol` per market (case kept
  for Hyperliquid, Binance upper-cased, `:` never accepted, invalid → null); every stored form of an earlier version is
  Binance spot; data-model.md `Listing.coin` (research D8) on every entry of every recorded catalog in
  `test/data/fixtures/` equals the source's own base coin
- [X] T005 [P] Unit tests for the new sources in test/models/market_source_test.dart: four `MarketSource` values with
  `id`, `displayName` and `iconAsset` of data-model.md "Market source"; the asset files exist and pass `isSvg()`;
  `listingOf()` gone (callers use `Listing.parse`)
- [X] T006 [P] Unit tests for `LiveConnection` in test/data/live_connection_test.dart (testWidgets clock): data-model.md
  `LiveConnection.subscribe` messages are sent after every connect, also after a reconnect, before the first message is
  read; data-model.md `LiveConnection.keepAlive` sends its message every interval while connected and stops on close
  and on disconnect; a connection without either behaves and sends exactly as before (Binance); `LiveSocket.send` on a
  closed socket does not throw
- [X] T007 [P] Unit tests for `foldTrade()` in test/data/trade_candle_test.dart: every case of data-model.md "Trade
  folding" (`Trade.time`, `Trade.price`, `Trade.size`), period starts for all five intervals including weekly periods
  from Monday 00:00 UTC
- [X] T008 [P] Unit tests for `MarketHub` in test/data/market_hub_test.dart: data-model.md `MarketHub.repositoryFor`
  (null for a market not offered) and `MarketHub.markets` in `Market` order
- [X] T009 [P] Route tests in test/routing/app_routes_test.dart: data-model.md "Routes": `/chart/<SYMBOL>?interval=`
  is Binance spot, `/chart/<market id>/<encoded symbol>?interval=` for the others (`HYPE%2FUSDC`, `kPEPE`), an invalid
  market id or symbol → `HomeRoute`, an unknown interval → `1d`, `location` round trips for every market
- [X] T010 [P] State tests in test/state/app_state_test.dart: data-model.md "App state": `addSymbol()` accepts listing
  keys of every market and stores `Listing.key`, upper-cases a bare symbol as today, rejects invalid keys; the existing
  tests pass unchanged
- [X] T011 [P] Widget tests in test/widget/coin_avatar_test.dart for data-model.md "Coin avatar": `CoinAvatar(listing:)`
  shows the coin from `Listing.coin` and the source mark of `Listing.market.source` for a key of every market; badge
  letters from the coin (or the symbol); the existing Binance cases keep their assertions with the new parameter
- [X] T012 [P] State tests in test/state/mvrv_feed_test.dart: data-model.md "MVRV feed": `support()` / `ensure()` /
  `stateOf()` by Coin Metrics asset; Bybit perpetual BTCUSDT and Coinbase BTC-USD map to `btc` and share one load with
  Binance BTCUSDT

### Implementation

- [X] T013 Create `Market` (data-model.md `Market.id`, `Market.source`, `Market.kind`, `Market.fromId`) and `Listing`
  (data-model.md `Listing.market`, `Listing.symbol`, `Listing.key`, `Listing.coin`, `Listing.parse`, `Listing.of`,
  `==` / `hashCode`) in lib/models/listing.dart (research D1, D8)
- [X] T014 Add the `bybit`, `hyperliquid`, `coinbase` values to `MarketSource` and remove `listingOf()` in
  lib/models/market_source.dart, moving its callers to `Listing.parse` (data-model.md "Market source")
- [X] T015 [P] Add `LiveSocket.send` (`sendText` in `connectWebSocket()`) and the optional `subscribe` / `keepAlive` to
  `LiveConnection` in lib/data/live_connection.dart (data-model.md `LiveSocket.send`, `LiveConnection.subscribe`,
  `LiveConnection.keepAlive`; research D7); update the fake sockets in test/data/ to record sent messages
- [X] T016 [P] Create `Trade` and `foldTrade()` in lib/data/trade_candle.dart (data-model.md `Trade.time`,
  `Trade.price`, `Trade.size` and the cases of "Trade folding"; research D6)
- [X] T017 [P] Create `MarketHub` in lib/data/market_hub.dart (data-model.md `MarketHub.repositoryFor`, `MarketHub.markets`)
- [X] T018 Change `ChartRoute` to hold a listing key with both URL forms in lib/routing/app_routes.dart (data-model.md
  "Routes"; research D12)
- [X] T019 Validate listing keys in `AppState.addSymbol()` in lib/state/app_state.dart (data-model.md "App state")
- [X] T020 Change `MvrvFeed` to work by asset in lib/state/mvrv_feed.dart, and its callers in
  lib/screens/chart_screen.dart and lib/widgets/indicator_sheet.dart to pass `Listing.coin` lower case (data-model.md
  "MVRV feed")
- [X] T021 Change `CoinAvatar` to `CoinAvatar(listing:)` in lib/widgets/coin_avatar.dart and its callers in
  lib/screens/watchlist_screen.dart, lib/screens/symbol_search_screen.dart and lib/screens/chart_screen.dart
  (data-model.md "Coin avatar")
- [X] T022 Add the `AppStrings` members of data-model.md "Texts" (`perpetualMark`, `searchAll`, `searchFailed()`,
  `searchRetry`, `listingTitle()`, `rowNotLive`) to lib/l10n/app_strings.dart, then implement them in
  lib/l10n/app_strings_zh_hant.dart and lib/l10n/app_strings_en.dart (research D14), with tests in
  test/l10n/app_strings_test.dart (both languages, `listingTitle()` with and without the kind)
- [X] T023 Build the `MarketHub` in `FinChartApp(repository:, markets:)` in lib/app.dart (data-model.md "Market hub":
  `repository` serves Binance spot, `markets` adds or replaces) and pass it to the screens and feeds; `PriceFeed`
  (lib/state/price_feed.dart; data-model.md `PriceFeed(hub:)`, `PriceFeed.setSymbols`) and `AlertMonitor`
  (lib/state/alert_monitor.dart) take the hub and, for this phase, group their keys by market with the existing
  single-market behaviour per group (only Binance spot is offered in this phase, whose keys are its symbols; the
  data-model.md "key translation" follows test-first in T034 for `PriceFeed` and T044 for `AlertMonitor`);
  `ChartScreen` gives `CandleFeed` the
  repository and `Listing.symbol` of its listing; tests that construct the feeds directly change only their constructor
  arguments
- [X] T024 Extend test/support/fake_repository.dart so one `FakeRepository` instance serves one market (same API; an
  optional symbol list per instance for the catalog) and add a helper in test/widget/app_flow_test.dart that builds
  `FinChartApp(markets: {...})` with fakes for several markets (implemented in T030 as `pumpMarkets()` in
  test/widget/market_sources_flow_test.dart: the 018 flows live in their own file next to app_flow_test.dart)
- [X] T025 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: the app runs on Binance spot exactly as before, every listing key parses, and further markets can be
plugged in through `FinChartApp(markets:)`

---

## Phase 3: User Story 1 - Follow a coin from another source (Priority: P1) 🎯 MVP

**Goal**: the five new markets reachable: search, rows with live price and change, charts with live candles

**Independent Test**: search "KAS", choose Bybit spot, add it: the row shows the KAS icon with the Bybit mark, a
price and a change; the chart shows Bybit candles, the title line says Bybit and spot; prices and the newest candle
follow live updates (fakes in widget tests; the real services in the integration groups)

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T026 [P] [US1] Bybit tests in test/data/bybit_repository_test.dart on the fixtures (contract §2, §3 Bybit):
  `parseBybitTickers()` (dated futures with `-` left out), `parseBybitKlines()` (newest-first reversed, limit, intervals
  `15`/`60`/`240`/`D`/`W`), `parseBybitTickerMessage()` (linear deltas without `lastPrice` skipped) and
  `parseBybitKlineMessage()` (`confirm` → `closed`), acknowledgements and pongs skipped; `BybitRepository` with
  `MockClient` and a fake socket: one subscribe message per topic after every connect, ping every 20 s, `retCode` ≠ 0 →
  `MarketDataException.status`, day opens from the D kline with at most 4 requests at once, one rejected symbol left out
- [X] T027 [P] [US1] Hyperliquid tests in test/data/hyperliquid_repository_test.dart on the fixtures (contract §2, §3
  Hyperliquid): catalog parsing (delisted perpetuals left out, mixed case kept, spot `@<n>` ↔ `BASE/QUOTE`), `allMids`
  mid prices, `candleSnapshot` request bodies (`startTime`, `endTime`, intervals) and parsing, the unknown-coin answer
  (HTTP 500 `null`) as a rejection; streams: only catalog coins subscribed (an unknown symbol never sent), `allMids`
  filtered to the watched symbols, a later candle start emits the previous one `closed`, ping every 30 s; the catalog
  loaded before the first subscription and a failed catalog load reported as reconnecting with backoff (legacy gap 3,
  research D4); day opens with at most 2 requests at once
- [X] T028 [P] [US1] Coinbase tests in test/data/coinbase_repository_test.dart on the fixtures (contract §2, §3
  Coinbase): products parsing (aliases, not online and trading disabled left out), candles in three 350-candle windows
  requested at once, joined, duplicates removed, oldest first, all five granularities; `error` bodies →
  `MarketDataException.status`; streams: `ticker` / `market_trades` plus `heartbeats` after every connect, live candles
  by `foldTrade()` from a REST seed fetched after every connect (trades buffered until the seed arrives) and the finished
  candle fetched once more when its period ends (`closed`)
- [X] T029 [P] [US1] `PriceFeed` tests in test/state/price_feed_test.dart with two fake markets (data-model.md
  `PriceFeed.prices`, `PriceFeed.changes`, `PriceFeed.dayOpens`, and "day opens per market"): prices and changes keyed by
  listing key; "key translation": Binance `BTCUSDT` and Bybit perpetual `bybit-perpetual:BTCUSDT` (both `BTCUSDT` at
  their sources) keep separate prices, changes and day opens, and a source symbol not asked for is dropped; one fetch,
  one stream and one day-open loop per market in use; day opens of the current UTC day kept and
  not asked again, only missing rows requested and merged, rows still missing after a successful answer retried after
  2, 4, 8 s, every row asked again after 00:00 UTC (legacy gap 1, research D9)
- [X] T030 [P] [US1] Widget flows in test/widget/market_sources_flow_test.dart with fakes for all six markets: search "KAS" shows
  Bybit spot and Bybit perpetual with icons, source marks and `search-perp-<KEY>`; source chips `search-source-*` and
  kind chips `search-kind-*` narrow the results; `kpepe` and `KPEPE` find Hyperliquid `kPEPE` (legacy gap 2, research
  D11); at most 100 results; a typed symbol confirmed without a result is added as Binance spot; the added row
  `row-<KEY>` shows price, change, `avatar-<KEY>` and, for perpetuals, `row-perp-<KEY>`; opening it shows the market's
  candles on all five intervals and `chart-source` with the source and the translated kind in both languages; a live
  price and a live candle pushed to the fake update the row and the chart; a reconnect of the market shows
  `live-offline` and catches up

### Implementation for User Story 1

- [X] T031 [P] [US1] Create the Bybit stream parsers in lib/data/bybit_stream.dart and `BybitRepository(category)` in
  lib/data/bybit_repository.dart (contract §3 Bybit; research D3)
- [X] T032 [P] [US1] Create the Hyperliquid stream parsers in lib/data/hyperliquid_stream.dart and
  `HyperliquidRepository(kind)` in lib/data/hyperliquid_repository.dart (contract §3 Hyperliquid; research D4)
- [X] T033 [P] [US1] Create the Coinbase stream parsers in lib/data/coinbase_stream.dart and `CoinbaseRepository()` in
  lib/data/coinbase_repository.dart (contract §3 Coinbase; research D5, D6)
- [X] T034 [US1] Make `PriceFeed` fully per market in lib/state/price_feed.dart: data-model.md `PriceFeed.prices`,
  `PriceFeed.changes`, `PriceFeed.dayOpens` keyed by listing key through "key translation", one stream per market, and
  the day-open rules of data-model.md "day opens per market" (research D9, D10)
- [X] T035 [US1] Rebuild the search in lib/screens/symbol_search_screen.dart: catalogs of every market through the hub
  (`fetchPrices()` at once, kept for the screen's lifetime), source and kind chips, matching symbol or coin ignoring
  case, at most 100 results, result keys of contract §5, returns a listing key; typed fallback Binance spot (research D11)
- [X] T036 [US1] Watchlist rows in lib/screens/watchlist_screen.dart: listing keys, `row-perp-<KEY>` with
  `perpetualMark`, the search's listing key passed to `addSymbol()`, `Navigator.pushNamed(ChartRoute(key).location)`
- [X] T037 [US1] Chart page in lib/screens/chart_screen.dart: title and `chart-source` from the listing's market
  (source as is, `marketKind()` translated)
- [X] T038 [US1] Pass the five new markets in lib/main.dart: `BybitRepository('spot')`, `BybitRepository('linear')`,
  `HyperliquidRepository(MarketKind.spot)`, `HyperliquidRepository(MarketKind.perpetual)`, `CoinbaseRepository()`
- [X] T039 [US1] Integration groups `bybit`, `hyperliquid`, `coinbase` in integration_test/src/source_groups.dart,
  registered in integration_test/src/manifest.dart and run by integration_test/device_test.dart and
  integration_test/web_test.dart (research D15; quickstart "Automated" 2): per source catalog with prices (Bybit spot
  KASUSDT, Bybit perpetual BTCUSDT, Hyperliquid perpetual BTC, Hyperliquid spot HYPE/USDC, Coinbase BTC-USD), candles
  of all five intervals, a day open, the catalog with prices answered within 5 s (asserted and its time printed in the
  summary; SC-001), a live price and a live candle within 60 s, and the negative control (an unknown
  symbol left out, the good symbols still arrive); add the wrapper rows (`BybitRepository HTTP / WebSocket`,
  `HyperliquidRepository HTTP / WebSocket`, `CoinbaseRepository HTTP / WebSocket`, `LiveSocket.send`) to
  specs/014-integration-tests/data-model.md and update test/tool/integration_manifest_test.dart for the new groups
- [X] T040 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass
- [X] T041 [US1] Run `scripts/integration_test.sh` (emulator and headless Chrome); on failure read
  `.dev/logs/integration-latest.log`; if the added groups exceed the run's time budget (exit 6), report the measured
  times to the user before changing any budget

**Checkpoint**: User Story 1 works: every new market can be searched, added, listed and charted live

---

## Phase 4: User Story 2 - The same pair on two sources is two entries (Priority: P1)

**Goal**: entries of different markets never share data; everything stored before is Binance spot

**Independent Test**: Binance BTCUSDT with a drawing and an alert, plus Bybit spot and Bybit perpetual BTCUSDT: three
rows with their own prices; a drawing on one chart is absent on the others; old data and links load as Binance spot

### Tests for User Story 2

- [x] T042 [P] [US2] State tests in test/state/app_state_test.dart: three BTCUSDT listings keep separate indicator
  setups (`setup.<KEY>`), remembered views (`view.<KEY>.<iv>`), drawings and alerts (`drawings.<KEY>`) and group
  memberships; removing one leaves the others; adding the same listing twice adds it once, the same symbol of another
  market is a new entry; a store written by the 017 version (watchlist, groups, sorts, setups, views, drawings with
  alerts) loads unchanged as Binance spot (SC-002)
- [x] T043 [P] [US2] Widget flows in test/widget/market_sources_flow_test.dart: three BTCUSDT rows told apart by source and
  perpetual marks with their own prices; a horizontal line drawn on the Bybit perpetual chart is absent on the Binance
  and Bybit spot charts; the old route `/chart/ETHUSDT?interval=4h` opens the Binance spot chart; with an alert on
  Binance `BTCUSDT`, a crossing price pushed to the Bybit perpetual fake (`BTCUSDT` at the source) fires nothing and the
  same price pushed to the Binance fake fires it (key translation, T044); an alert firing on
  one of two same-symbol entries names its source (and `Perp` kind) in the SnackBar and in the notification
  (`FakeAlertNotifier`)

### Implementation for User Story 2

- [x] T044 [US2] In lib/state/alert_monitor.dart, the data-model.md "Alert monitor" key translation (`Listing.symbol`
  to each market's stream, `PriceUpdate.symbol` back to the listing key of that market before `drawingsFor()`;
  contract §4) and `AlertFiring.symbol` holding the listing key; alert firings named by `listingTitle()` in the
  notification title and body and in the in-app SnackBar in lib/app.dart
- [x] T045 [US2] Fix whatever T042 / T043 show still keyed by the bare symbol (expected none outside T044; any change is
  recorded in the legacy-design Decision Log)
- [x] T046 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work; old data is untouched

---

## Phase 5: User Story 3 - Indicators, drawings and alerts on every source (Priority: P2)

**Goal**: every chart tool works on every market; Delta / CVD say "—" without taker buy volume; MVRV follows the coin

**Independent Test**: on a Hyperliquid perpetual chart RSI and MACD show values, Delta and CVD show "—", MVRV Z shows
BTC's values; a line alert fires while the app is hidden, judged on that market's price only

### Tests for User Story 3

- [x] T047 [P] [US3] Widget flows in test/widget/market_sources_flow_test.dart: on a Hyperliquid perpetual BTC chart (fake
  candles without `takerBuyVolume`) RSI / MACD / Bollinger values appear, the Delta pane shows "—", MVRV Z shows the
  same values as Binance BTCUSDT (`FakeOnChainRepository`); a coin without MVRV values shows unsupported; drawing tools
  place and move drawings on a Coinbase chart; the alerts screen rows `alert-row-<KEY>-<id>` show `listingTitle()` for
  every market in both languages
- [x] T048 [P] [US3] `AlertMonitor` tests in test/state/alert_monitor_test.dart: one price stream per market with
  waiting alerts; an alert on Bybit perpetual BTCUSDT fires only on that market's prices (a Binance BTCUSDT price
  crossing the level fires nothing); delivery while hidden and queued without permission per market; a reconnect of one
  market does not resubscribe the others

### Implementation for User Story 3

- [x] T049 [US3] Complete per-market subscriptions in lib/state/alert_monitor.dart (contract §4 `AlertMonitor`):
  delivery while hidden and queued per market, a reconnect of one market leaving the others' subscriptions (the key
  translation is in place from T044)
- [x] T050 [US3] Alerts list titles with `listingTitle()` in lib/screens/alerts_screen.dart
- [x] T051 [US3] Confirm the Delta / CVD "—" path in lib/screens/chart_screen.dart for candles without
  `takerBuyVolume` (no change expected; fix only what T047 shows; record "no change" or the change in the legacy-design
  Decision Log)
- [x] T052 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1–3 work

---

## Phase 6: User Story 4 - One source failing never affects the others (Priority: P3)

**Goal**: a failing market changes only its own rows, charts, search results and alerts

**Independent Test**: with entries of all four sources and one market unreachable, only its rows show the not-live mark
or no price; the search names the source with a retry; the other markets keep updating

### Tests for User Story 4

- [x] T053 [P] [US4] `PriceFeed` tests in test/state/price_feed_test.dart: data-model.md `PriceFeed.statusOf`,
  `PriceFeed.status`, `PriceFeed.errorOf`: a failing fetch or a reconnecting stream of one market sets only its state;
  the other market's prices, changes and updates continue without delay (SC-003: on the fake clock each of its pushed
  updates is visible after the same pump as in a run without the failure); one rejected symbol leaves the rest of
  its market priced
- [x] T054 [P] [US4] Widget flows in test/widget/market_sources_flow_test.dart: with one fake market failing (`pricesError`,
  reconnecting status) only its rows show `row-offline-<KEY>` (semantics `rowNotLive`) or no price, `live-offline`
  shows, the other rows update; the search shows results of the other markets and `search-failed-<market id>` naming
  the source, `search-retry-<market id>` reloads that market only; its chart shows the load error with retry; alerts of
  the other markets still fire

### Implementation for User Story 4

- [x] T055 [US4] Per-market status and errors in lib/state/price_feed.dart (data-model.md `PriceFeed.statusOf`,
  `PriceFeed.status`, `PriceFeed.errorOf`; research D10)
- [x] T056 [US4] `row-offline-<KEY>` on rows of a reconnecting market and `live-offline` for any shown market in
  lib/screens/watchlist_screen.dart
- [x] T057 [US4] Per-market failure notices and retry in lib/screens/symbol_search_screen.dart (`searchFailed()`,
  `searchRetry`; contract §5)
- [x] T058 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: all user stories work

---

## Phase 7: Performance (SC-004)

- [x] T059 Timing test in test/widget/mixed_sources_perf_test.dart (plan Performance Goals, the 017 budget form): a
  200-entry watchlist mixed over all six markets costs at most 1 ms more per row than 200 Binance entries when built and
  scrolled, and live price updates take at most 10 % longer; the search filters the combined catalogs (several
  thousand symbols) per keystroke within one frame budget
- [x] T060 Fix what T059 shows, if anything, in the files it points to (recorded in the legacy-design Decision Log)
- [x] T061 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 8: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [x] T062 Update `specs/architecture.md` as listed in plan.md Design Delta (component diagram, flows, class diagrams,
  Stored Data, Decision Log, the restated market principle) and add 018 to the index in `specs/README.md`
- [x] T063 Dual design documents: update `format-comparison.md` with what the implementation actually changed, and the
  Decision Log of `legacy-design.md`
- [x] T064 Update `CLAUDE.md`: Architecture lines, Market Data (three services), the market principle ("a new market is
  a `MarketRepository` implementation plus a `Market` value and its source icon, without changing screens"),
  integration groups, Roadmap
- [x] T065 Run the manual supplement of quickstart.md "By hand" and record the result in `docs/SESSION_LOG.md`
- [x] T066 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [x] T067 Run `scripts/check.sh`

---

## Phase 9: Follow-up - The price error names its source (2026-11-30)

**Purpose**: spec Clarification of 2026-11-30, FR-009: one watchlist banner per failing market

- [x] T068 [P] Tests: `PriceFeed.refreshMarket()` in test/state/price_feed_test.dart (only that market is fetched; a
  market not in use does nothing); widget flows in test/widget/market_sources_flow_test.dart (two failing markets show
  `prices-error-<market id>` each with its source, kind and own error; a working market shows none; a retry reloads
  only its market and removes its banner); `pricesError(market, detail)` placement in test/l10n/app_strings_test.dart
  and the Binance spot banner of test/widget/app_flow_test.dart in both languages
- [x] T069 `PriceFeed.refreshMarket()` in lib/state/price_feed.dart; `AppStrings.marketName(Market)` (source · kind)
  and `pricesError(market, detail)` in lib/l10n/; one banner per failing market in lib/screens/watchlist_screen.dart;
  the search's failure notice uses `marketName()` too
- [x] T070 Update `specs/architecture.md`, `CLAUDE.md`, the legacy-design Decision Log and the `docs/SESSION_LOG.md`
  note; run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup (T002 fixtures for T004) - BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Foundational
- **US2 (Phase 4)**: Depends on Foundational; its widget flows use the fakes only, so it can follow US1 or run after
  Phase 2; T044 touches `alert_monitor.dart` before T049
- **US3 (Phase 5)**: Depends on Foundational; T049 after T044
- **US4 (Phase 6)**: Depends on US1 (T034 `PriceFeed` per market, T035 search)
- **Performance (Phase 7)**: Depends on US1 and US4 (rows with marks)
- **Documentation and Handoff (Phase 8)**: Depends on all phases

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T004–T012 (different test files); T015–T017 after T013
- Phase 3: T026–T030 (tests); T031–T033 (one source each)
- Phase 4: T042, T043; Phase 5: T047, T048; Phase 6: T053, T054

### Parallel Example: User Story 1

```text
T026 test/data/bybit_repository_test.dart
T027 test/data/hyperliquid_repository_test.dart
T028 test/data/coinbase_repository_test.dart
then
T031 lib/data/bybit_repository.dart + bybit_stream.dart
T032 lib/data/hyperliquid_repository.dart + hyperliquid_stream.dart
T033 lib/data/coinbase_repository.dart + coinbase_stream.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready (Binance unchanged)
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report
4. Add User Story 3, then User Story 4 → Test independently → report
5. Performance and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Open item kept out of 018 (legacy-design "Open Items"): size-prefixed symbols (`1000PEPEUSDT`, `kPEPE`) show the
  fallback badge
