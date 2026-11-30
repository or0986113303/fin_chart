# Contract: Market Sources (018)

What every market repository, the listing key and the screens promise. Service facts and their measurements:
[research.md](../research.md) D3–D6; types: [data-model.md](../data-model.md).

## 1. Listing key

- `Listing.parse(key)`: a key without `:` is Binance spot (upper-cased); `<market id>:<symbol>` for the other markets;
  symbol patterns per market as in data-model.md; anything else → null.
- `Listing.of(m, s)!.key` parses back to the same listing; a Binance spot key is the bare symbol.
- Every stored item of an earlier version is a valid Binance spot key; nothing is rewritten on start.

## 2. Every `MarketRepository` (the existing interface, per market)

| Method | Promise |
| --- | --- |
| `fetchPrices()` | every tradable symbol of the market → price (Hyperliquid: mid price); symbols as the app names them (Hyperliquid spot `BASE/QUOTE`); left out: Bybit dated futures, Hyperliquid delisted perpetuals, Coinbase products not online or trading disabled |
| `fetchCandles(symbol, interval, limit: 1000)` | oldest first, at most `limit`, for `15m` / `1h` / `4h` / `1d` / `1w`; `takerBuyVolume` null outside Binance |
| `fetchDayOpens(symbols)` | the open of the current UTC day per symbol, from the source's daily candle; unknown or rejected symbols left out; one symbol's failure never fails the others; at most 4 requests at once (Hyperliquid 2); when every symbol fails, the error thrown is the most telling one (a failure that is not a rejection wins: `MarketDataException.telling`) |
| `watchPrices(symbols)` | `LiveEvent<PriceUpdate>`, `PriceUpdate.symbol` as the app names it; never an error; reconnects as `LiveConnection` |
| `watchCandles(symbol, interval)` | `LiveEvent<CandleUpdate>` with whole candles; `closed` when the period is finished |
| errors | `MarketDataException.network(detail)` when the server cannot be reached; `.status(code, detail)` for an HTTP status other than 200, or a 200 whose body says it was rejected (Bybit `retCode` ≠ 0, Coinbase `message`) |

## 3. Per source

### Bybit (`BybitRepository('spot' | 'linear')`)

- REST base `https://api.bybit.com/v5/market`; `tickers?category=<c>`, `kline?category=<c>&symbol=<S>&interval=<iv>&limit=<n>`;
  intervals `15m→15`, `1h→60`, `4h→240`, `1d→D`, `1w→W`; klines reversed to oldest first.
- WebSocket `wss://stream.bybit.com/v5/public/<spot|linear>`; one `{"op":"subscribe","args":[topic]}` per topic, after
  every connect; `{"op":"ping"}` every 20 s; topics `tickers.<S>` and `kline.<iv>.<S>`; a ticker message without
  `lastPrice` (linear delta) is skipped; `confirm` → `closed`; acknowledgements and pongs are skipped.

### Hyperliquid (`HyperliquidRepository(MarketKind)`)

- REST `POST https://api.hyperliquid.xyz/info`, JSON body, `Content-Type: application/json`; catalog `meta` /
  `spotMeta` once per run (a failure is retried on the next call); `allMids`; `candleSnapshot` with
  `startTime = now − limit × interval`, `endTime = now`.
- Symbol ↔ API coin: perpetual name as is; spot `BASE/QUOTE` ↔ pair name (`@<n>`, or `PURR/USDC`).
- WebSocket `wss://api.hyperliquid.xyz/ws`; subscriptions only for coins in the catalog (an unknown symbol is never
  sent, its stream stays empty); the catalog is loaded before the first subscription when missing, and a failed load is
  a failed connect (reconnecting, usual backoff); `allMids` filtered to the watched symbols; `{"method":"ping"}` every 30 s;
  `subscriptionResponse` and `pong` are skipped; a candle whose start is later than the previous one closes the previous
  period (emitted `closed` once).

### Coinbase (`CoinbaseRepository()`)

- REST base `https://api.exchange.coinbase.com` (the Exchange API, CORS `*`; research D5 revision): `products` (kept:
  online and not trading disabled) with `products/stats` (`stats_24hour.last`) for the prices;
  `products/<ID>/candles?granularity=<s>&start=<unix s>&end=<unix s>` with at most 300 candles per request, windows
  aligned to candle starts, newest first, at most 5 at once, stopping after a batch with an empty window, joined and
  duplicates by start time removed; granularities 900 (`15m`), 3600 (`1h`, and `4h` built from hours), 86400 (`1d`,
  and `1w` built from days, weeks from Monday 00:00 UTC) with `aggregateCandles()`.
- WebSocket `wss://advanced-trade-ws.coinbase.com`; after every connect `ticker` (prices) or `market_trades`
  (candles) for the product ids, plus `heartbeats`; live candles by `foldTrade()` from a REST seed fetched after every
  connect, and the finished candle fetched once more when its period ends (emitted `closed`), both built like
  `fetchCandles()`.

## 4. Feeds

- Repositories speak source symbols, feeds and `AppState` speak listing keys: per market, every feed turns its keys
  into `Listing.symbol` before calling the repository and every answer (`PriceUpdate.symbol`, the keys of
  `fetchPrices()` / `fetchDayOpens()`) back into listing keys of that market; a symbol it did not ask for is dropped.

- `PriceFeed`: per market in use one fetch, one stream, one day-open loop with its retries; a market's failure sets
  only `errorOf(market)` / `statusOf(market)`; rows of other markets keep their values and updates. Day opens of the
  current UTC day are kept; only rows without one are requested, answers are merged, and rows still missing after a
  successful answer are retried like a failed request.
- Search: the query matches the symbol or the coin ignoring case on both sides (Hyperliquid `kPEPE`); only the typed
  fallback (Binance spot) is upper-cased.
- `AlertMonitor`: one price stream per market with waiting alerts; an alert is evaluated only on prices of its own
  listing (the update's symbol translated into the key of the stream's market before the drawings are looked up).
- `CandleFeed`: unchanged; given the listing's repository and source symbol by `ChartScreen`.

## 5. Screens (keys)

| Key | Where | Meaning |
| --- | --- | --- |
| `row-<KEY>` / `avatar-<KEY>` | watchlist | existing keys, now with listing keys |
| `row-perp-<KEY>` | watchlist row | the perpetual mark (`perpetualMark`), perpetual listings only |
| `row-offline-<KEY>` | watchlist row | the not-live mark while the row's market reconnects (semantics `rowNotLive`) |
| `live-offline` | watchlist app bar | existing; shown while any shown market reconnects |
| `prices-error-<market id>` / `prices-retry-<market id>` | watchlist | one banner per market whose last price fetch failed: `pricesError(<source> · <kind>, errorText(error))`; its retry reloads that market only (replaces the single `prices-error`, 2026-11-30) |
| `search-source-<all|binance|bybit|hyperliquid|coinbase>` | search | source chips, one selected |
| `search-kind-<all|spot|perpetual>` | search | market chips, one selected |
| `search-result-<KEY>` / `search-avatar-<KEY>` | search | a result and its avatar |
| `search-perp-<KEY>` | search result | the perpetual mark |
| `search-failed-<market id>` / `search-retry-<market id>` | search | the failure notice of a market and its retry |
| `chart-title`, `chart-source` | chart | 017; `chart-source` reads `<source> · <kind>` of the listing |
| `alert-row-<KEY>-<id>` | alerts screen | the row's title is `listingTitle()` |

## 6. Routes

- `/chart/<SYMBOL>?interval=<iv>` → Binance spot (FR-003).
- `/chart/<market id>/<URI-encoded symbol>?interval=<iv>` → that market; an invalid market id or symbol → home.
- An unknown interval falls back to `1d`, as today.
