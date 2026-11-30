# Research: More Market Sources (018)

Every service fact below was measured on 2026-11-29 from WSL with the owner's approval (public market data only, no
account, no key). The responses are kept in `.dev/018/` (not committed); the fixtures the tests need are copied from
there into `test/data/fixtures/` during implementation. Cross-origin access was checked with
`Origin: http://localhost:8080`.

## D1. Identity of an entry: the listing key

- **Decision**: every place that holds a symbol today (watchlist, groups, sorts' targets, `setup.<KEY>`,
  `view.<KEY>.<interval>`, `drawings.<KEY>`, alerts inside drawings, routes, feeds) holds a **listing key** string.
  A Binance spot listing's key is its bare symbol, exactly as stored today (`BTCUSDT`); every other listing's key is
  `<market id>:<symbol>` (`bybit-spot:KASUSDT`, `bybit-perpetual:AAVEPERP`, `hyperliquid-perpetual:kPEPE`,
  `hyperliquid-spot:HYPE/USDC`, `coinbase-spot:BTC-USD`). A pure `Listing` value (market + symbol) parses and builds the
  key; `AppState` keeps its `String` parameters, now documented as listing keys.
- **Rationale**: stored data of earlier versions is already valid as Binance spot keys, so nothing is rewritten and
  SC-002 / FR-003 hold by construction; no symbol of any source contains `:` (checked on all 6 catalogs). Keeping
  `String` in `AppState` leaves its ~40 mutators, `SettingsStore` and their tests unchanged; the typed `Listing` is used
  where the market matters (feeds, repositories, screens).
- **Alternatives considered**: (a) a typed `Listing` through `AppState` and `SettingsStore`: the same stored form, about
  a hundred more changed call sites and tests for no behaviour; (b) prefixing old keys too (`binance-spot:BTCUSDT`) with
  a one-time migration: rewrites every stored item and risks SC-002 on a failed write.

## D2. Markets and one repository per market

- **Decision**: `enum Market` with six values (`binanceSpot`, `bybitSpot`, `bybitPerpetual`, `hyperliquidSpot`,
  `hyperliquidPerpetual`, `coinbaseSpot`), each with its `id` (the key prefix above), `MarketSource` and `MarketKind`.
  Each market is served by one `MarketRepository` (the interface is unchanged: symbols as the source names them). A
  `MarketHub` maps markets to repositories; `FinChartApp(repository:)` stays the Binance spot repository and an optional
  `markets:` map adds or replaces others (tests pass `FakeRepository` instances per market).
- **Rationale**: the interface already describes one market; per-market repositories fail, reconnect and are faked on
  their own (FR-009), and every existing test keeps passing `repository: FakeRepository()`.
- **Alternatives considered**: one repository taking listings for all markets: one failure domain, a new interface for
  every implementation and fake.

## D3. Bybit (spot and linear perpetual)

- **REST** `https://api.bybit.com/v5/market/` (CORS: the origin is echoed back, credentials allowed; GET only, so no
  preflight):
  - Prices and catalog: `tickers?category=spot` (494 pairs, 151 KB) and `tickers?category=linear` (954 entries,
    708 KB): `lastPrice` per `symbol`. Linear also lists 40 dated futures, whose symbols contain `-`
    (`BTCUSDT-04DEC26`): they are left out; the rest equals the `LinearPerpetual` instruments plus 7 pre-launch
    perpetuals, which are kept (they trade and have prices).
  - Candles: `kline?category=<c>&symbol=<S>&interval=15|60|240|D|W&limit=1000`: `list` of
    `[startMs, open, high, low, close, volume, turnover]` strings, **newest first** (reversed on parsing). No taker buy
    volume (`takerBuyVolume` null → Delta / CVD "—", FR-007).
  - Day opens: `kline … interval=D&limit=1` per symbol (daily candles start at 00:00 UTC, e.g. `1795910400000`), at
    most 4 requests at once; an unknown symbol answers `retCode` ≠ 0 and is left out.
  - Errors: HTTP 200 with `retCode` ≠ 0 is treated as a rejection (`MarketDataException.status(200, retMsg)`).
- **Live** `wss://stream.bybit.com/v5/public/spot` and `/linear`: after connecting, `{"op":"subscribe","args":[topic]}`
  **one topic per message**: one unknown topic rejects the whole request it is in (measured: `tickers.NOPEUSDT` in a
  batch dropped the good topics too; alone it fails alone). Topics `tickers.<S>` (spot: full snapshots; linear:
  snapshot then deltas, `lastPrice` only when it changed, so deltas without it are skipped) and `kline.<iv>.<S>` (full
  candle, `confirm` = closed). Bybit asks for `{"op":"ping"}` every 20 s.
- **Symbols and base coin**: spot `symbol == baseCoin + quoteCoin` for all 494; linear `== baseCoin + "USDT"` or
  `baseCoin + "PERP"` (USDC perpetuals, `AAVEPERP`) for all 907 perpetuals.

## D4. Hyperliquid (spot and perpetual)

- **REST** `POST https://api.hyperliquid.xyz/info` with a JSON body (CORS `*`, the preflight allows any header):
  - Perpetual catalog: `{"type":"meta"}` `universe[].name` (235, of which 56 `isDelisted`, left out); names are
    mixed case (`kPEPE` = 1 000 PEPE), so Hyperliquid symbols are never upper-cased.
  - Spot catalog: `{"type":"spotMeta"}`: `universe[]` pairs `{name, tokens:[base, quote]}` and `tokens[]` names; pair
    names are internal codes `@<index>` except the canonical `PURR/USDC`. The app's symbol is
    `<base token name>/<quote token name>` (unique for all 358 pairs, only `[A-Za-z0-9]` around the `/`), mapped to the
    API coin (`@107` for `HYPE/USDC`) by the repository from `spotMeta`, loaded once per run.
  - Prices: `{"type":"allMids"}`: mid price per API coin for all markets at once (1 433 keys). Hyperliquid publishes no
    last traded price for all pairs at once, so its rows and alerts use the mid price (spec Assumptions); per-coin trade
    subscriptions were rejected (subscription limits, many more messages).
  - Candles: `{"type":"candleSnapshot","req":{"coin":C,"interval":"15m|1h|4h|1d|1w","startTime":t0,"endTime":t1}}` →
    `[{t, T, o, h, l, c, v, n}]` oldest first, at most 5 000 per answer; `t0 = now − 1000 × interval`. An unknown coin
    answers HTTP 500 with `null`.
  - Day opens: `candleSnapshot` `1d` from today 00:00 UTC per coin (daily candles start at 00:00 UTC). The documented
    limit is 1 200 weight per minute per IP and a candle request costs about 20, so at most 2 at once; a watchlist with
    more than about 50 Hyperliquid entries gets the rest on `PriceFeed`'s retries of the missing rows (D9).
    `metaAndAssetCtxs`' `prevDayPx` is the price 24 h ago (59 849 against the 00:00 UTC open 59 334), not usable.
- **Live** `wss://api.hyperliquid.xyz/ws`: `{"method":"subscribe","subscription":{"type":"candle","coin":C,
  "interval":iv}}` (full candle on every trade; nothing while no trade happens) and `{"type":"allMids"}` (one
  subscription for all coins; the stream filters the watched ones). **An unknown coin breaks the connection's later
  subscriptions without an error** (measured: after `NOPE`, `allMids` was never acknowledged), so the repository
  subscribes only coins of its catalog. The catalog is loaded before the first subscription of every connect when it is
  not loaded yet; a failed catalog load counts as a failed connect (`LiveStatusChanged` reconnecting, the usual backoff),
  never a silent connected stream (legacy design gap 3). `{"method":"ping"}` every 30 s keeps a quiet candle connection open (the server
  closes after 60 s without traffic; its `pong` also feeds `LiveConnection`'s silence timer).
- **Base coin**: the perpetual name; the spot base token name.

## D5. Coinbase (spot: Exchange API REST, Advanced Trade WebSocket)

- **Revised during implementation (T041, owner decision of 2026-11-29)**: the first plan used the Advanced Trade REST
  API (`https://api.coinbase.com/api/v3/brokerage/market/`). Its "origin echoed" CORS was measured from
  `http://localhost:8080` only; the integration run in headless Chrome (random port) showed that it sends
  `access-control-allow-origin` to a few origins only (`localhost:8080` yes; other ports, `127.0.0.1`, `example.com`,
  `*.github.io` no) and the preflight never has it, so the web app could not load Coinbase. The Exchange API answers
  `access-control-allow-origin: *` on every endpoint used here and lists exactly the same 499 online, tradable
  products (the Advanced Trade catalog without its 401 USDC aliases), so REST moved there on both platforms.
- **REST** `https://api.exchange.coinbase.com/` (CORS `*`; GET; public limit 10 requests per second):
  - Catalog: `products`: 847 products `{id, base_currency, quote_currency, status, trading_disabled, ...}`; kept:
    `status == "online"` and not `trading_disabled` (499). `id == base_currency + "-" + quote_currency` for all.
  - Prices: `products/stats`: `{<id>: {stats_24hour: {open, last, ...}}}` for every product at once; the price is
    `last` (`open` is 24 h ago, not 00:00 UTC).
  - Candles: `products/<ID>/candles?granularity=<s>&start=<unix s>&end=<unix s>` → rows `[time, low, high, open, close,
    volume]`, newest first; granularities 60, 300, 900, 3600, 21600, 86400 only (`Unsupported granularity` otherwise);
    a range of up to 300 steps (301 candles) is answered, a longer one is rejected (`exceeds 300`). The app asks windows
    of 299 steps (300 candles) aligned to candle starts, newest first, at most 5 at once, and stops after a batch with
    an empty window (the product's history starts there). `15m` / `1h` / `1d` are native; `4h` is built from hours and
    `1w` from days (`aggregateCandles()`: periods by `periodStart`, weeks from Monday 00:00 UTC; an oldest period
    missing its first candles is left out). 1 000 candles of 4 h = 14 windows of hours, of 1 w up to 24 windows of days
    (fewer for a short history).
  - Day opens: candles of 86400 from today 00:00 UTC per product, at most 4 at once. An unknown product answers 404
    `{"message":"NotFound"}`.
  - Errors: a status other than 200, or a 200 whose body is an object with `message`, is
    `MarketDataException.status`.
- **Live** `wss://advanced-trade-ws.coinbase.com` (no authentication for these channels): subscribe
  `{"type":"subscribe","product_ids":[…],"channel":"ticker"}` (prices: `events[].tickers[].price`),
  `"market_trades"` (trades: price, size, time) and `"heartbeats"` (once a second; without it the server closes channels
  after 60–90 s without updates). An unknown product is ignored without affecting the others.
- **Rejected**: the Advanced Trade REST API (see the revision above: no CORS for most origins); a proxy (a server the
  project does not run); offering Coinbase on Android only (the owner chose the Exchange API).

## D6. Coinbase live candles from trades

- **Decision**: Coinbase streams trades, not candles. `CoinbaseRepository.watchCandles()` keeps the newest candle
  itself: on connect (and after each reconnect) it fetches the newest candle by REST, then folds each later trade into it
  with the pure `foldTrade(candle, trade, interval)` (same period: high / low / close / volume + size; a later period:
  a new candle opened at the trade price; an earlier trade: ignored) and emits it as a `CandleUpdate`. When a period
  ends, the finished candle is fetched again once and emitted closed, so its volume is the exchange's own.
  Since the D5 revision the seed and the finished candle come from the Exchange API's candles, built with
  `aggregateCandles()` for `4h` (hours) and `1w` (days), one request each.
- **Rationale**: keeps the `MarketRepository` contract (every `CandleUpdate` is a whole candle) and `CandleFeed`
  unchanged; high, low and close are exact from the first trade on; only the open candle's volume may count a trade
  twice around the REST answer, corrected when the period closes.
- **Alternatives considered**: the `candles` channel (5-minute candles only; 15 m and longer would need the earlier
  5-minute candles of the period); polling REST every few seconds (late and heavier).

## D7. `LiveConnection` for subscribe-style services

- **Decision**: `LiveSocket` gains `send(String)`; `LiveConnection` gains `subscribe` (messages sent after every
  connect, before the first message is read) and an optional `keepAlive` (interval and message). Binance passes neither
  and behaves as before. `connectWebSocket()` implements `send` with `package:web_socket`'s `sendText`.
- **Rationale**: reconnect, backoff, silence replacement and `LiveResumed` are reused for all four sources.

## D8. Base coin per market (pure)

- **Decision**: `Listing.coin` (upper case except Hyperliquid, whose names are kept): Binance spot `coinOf()` as today;
  Bybit spot the symbol minus the longest known quote suffix of Bybit's spot quotes (`RLUSD`, `USDE`, `XUSD`, `USD1`,
  `USDC`, `USDT`, `PLN`, `ETH`, `USD`, `AED`, `SOL`, `BTC`, `EUR`); Bybit perpetual the symbol minus `USDT` or `PERP`;
  Hyperliquid perpetual the name; Hyperliquid spot the part before `/`; Coinbase the part before `-`. Coin icons
  (`CoinIconFeed.ensure(coin.toUpperCase())`) and MVRV Z (`coin.toLowerCase()` as the Coin Metrics asset) use it.
- **Rationale**: rows show icons before any catalog is loaded; every rule equals the source's own base coin for every
  pair of the recorded catalogs (a unit test checks all of them).

## D9. Change since 00:00 UTC

All four sources start their daily candles at 00:00 UTC (measured), so `DayOpen` keeps its meaning;
`fetchDayOpens()` per repository as in D3–D5, and `PriceFeed`'s retries and midnight refetch apply per market.
Found by the legacy design (gap 1): today `PriceFeed` asks for every symbol after every price fetch and replaces its
opens with the answer, and retries only follow an exception. With Hyperliquid's request budget a successful answer can
lack rows, and a refresh could drop known opens. So, per market: opens that are for the current UTC day are kept and not
asked again; only rows without one are requested; the answer is merged; while rows are still missing after a
successful answer, the missing rows are retried with the same delays (2, 4, 8 s); the midnight refetch asks for all rows
again.

## D10. Feeds per market

- **Decision**: `PriceFeed` groups its listing keys by market: one `fetchPrices()`, one `watchPrices()` and one
  `fetchDayOpens()` per market in use, each with its own status, error and retries; `prices` / `changes` are keyed by
  listing key. `statusOf(market)` drives a not-live mark on that market's rows (`row-offline-<KEY>`); the existing app
  bar indication (`live-offline`) shows while any shown market is reconnecting. `AlertMonitor` keeps one subscription
  per market with waiting alerts. `CandleFeed` is unchanged: `ChartScreen` gives it the repository of its listing's
  market and the source's symbol.
- **Rationale**: FR-009 / SC-003: a failing market changes only its own state.

## D11. Symbol search

- **Decision**: the search loads the catalogs itself through the hub (`fetchPrices()` of every market at once, kept
  for the screen's lifetime), shows source chips (All, Binance, Bybit, Hyperliquid, Coinbase) and market chips (All,
  Spot, Perpetual), matches the query against the symbol and the coin ignoring case on both sides (Hyperliquid
  `kPEPE` is found by `kpepe` and `KPEPE`; legacy design gap 2: the current screen upper-cases the query and compares
  it with the symbol as is), shows at most 100 results, and per failed market a
  notice naming the source with a retry (`search-failed-<market id>`, `search-retry-<market id>`). It returns a listing
  key; typed text confirmed without a result is a Binance spot symbol, as today.
- **Rationale**: the watchlist no longer has one symbol list to pass; per-market loading keeps FR-009.

## D12. Routes

`/chart/<SYMBOL>?interval=<iv>` stays the Binance spot chart (old links and reloads, FR-003);
`/chart/<market id>/<symbol>?interval=<iv>` (symbol URI-encoded; `HYPE%2FUSDC`) for the other markets. `ChartRoute`
holds the listing key.

## D13. Source icons

`assets/sources/bybit.svg` and `assets/sources/coinbase.svg` from web3icons 4.0.61 `exchanges/background`
(1 232 and 572 bytes of module); Hyperliquid is not among web3icons' exchanges, so `assets/sources/hyperliquid.svg` is
the `networks/background/hyper-evm` icon, Hyperliquid's own mark (teal wave on dark green). Same MIT notice
(`assets/licenses/web3icons.txt`); taken out of the modules once with `svgFromModule()` and committed.

## D14. Texts

New `AppStrings` members: `perpetualMark` (the short Traditional Chinese word for perpetual, en Perp; the row and result mark), `searchAll` (chip),
`searchFailed(source)` and `searchRetry`, `listingTitle(symbol, source, kind?)` (alert notifications and the alert
list: `BTCUSDT · Bybit · Perpetual`, spot without the kind), `rowNotLive` (semantics of the row mark). Source names stay
as is; market kinds reuse `marketKind()` (017).

## D15. Tests, wrappers and integration groups

- Unit: each source's parsers on recorded fixtures (catalog, prices, candles, day opens, stream messages, errors);
  `Listing` keys and parsing (all recorded catalogs round-trip, legacy keys); base coin rules on all catalogs;
  `foldTrade`; `LiveConnection` subscribe / keep-alive on the fake clock; the repositories with `MockClient` and fake
  sockets (one topic per message, unknown coins never subscribed, deltas without price skipped, 350-candle windows).
- State / widget: `PriceFeed` and `AlertMonitor` per market (one market failing, per-market retries); `AppState` with
  listing keys (independence, duplicates, legacy data); routes; the search (chips, failures, retry); rows (marks); chart
  (title, candles of the market); alerts (titles); perf test SC-004 (200 mixed entries against 200 Binance entries).
- New thin wrappers (real services, unreachable for `flutter test`): `BybitRepository HTTP / WebSocket`,
  `HyperliquidRepository HTTP / WebSocket`, `CoinbaseRepository HTTP / WebSocket`, and `LiveSocket.send` of
  `connectWebSocket()`: new integration groups `bybit`, `hyperliquid`, `coinbase` (device and web), each with catalog and
  prices, candles of all five intervals, day opens, a live price and a live candle within 60 s, and a negative control
  (an unknown symbol is rejected or left out and does not stop the good ones). The 014 wrapper table gets the rows.
