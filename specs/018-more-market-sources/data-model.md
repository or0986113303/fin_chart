# Data Model: More Market Sources (018)

## Market source (changed, `lib/models/market_source.dart`, pure)

| Value | `id` | `displayName` | `iconAsset` |
| --- | --- | --- | --- |
| `binance` | `binance` | `Binance` | `assets/sources/binance.svg` (017) |
| `bybit` | `bybit` | `Bybit` | `assets/sources/bybit.svg` |
| `hyperliquid` | `hyperliquid` | `Hyperliquid` | `assets/sources/hyperliquid.svg` |
| `coinbase` | `coinbase` | `Coinbase` | `assets/sources/coinbase.svg` |

`MarketKind` (`spot`, `perpetual`) is unchanged. `listingOf(symbol)` of 017 is replaced by `Listing.parse(key)`.

## Market (new, `lib/models/listing.dart`, pure)

`enum Market` with `id`, `source`, `kind`:

| Value | `id` (key prefix) | Source | Kind |
| --- | --- | --- | --- |
| `binanceSpot` | `binance-spot` | binance | spot |
| `bybitSpot` | `bybit-spot` | bybit | spot |
| `bybitPerpetual` | `bybit-perpetual` | bybit | perpetual |
| `hyperliquidSpot` | `hyperliquid-spot` | hyperliquid | spot |
| `hyperliquidPerpetual` | `hyperliquid-perpetual` | hyperliquid | perpetual |
| `coinbaseSpot` | `coinbase-spot` | coinbase | spot |

`Market.fromId(id)` → the market or null.

## Listing (new, `lib/models/listing.dart`, pure; research D1, D8)

| Field / member | Meaning |
| --- | --- |
| `market` | `Market` |
| `symbol` | the symbol as the source names it (Hyperliquid spot: `BASE/QUOTE` of token names) |
| `key` | Binance spot: `symbol`; otherwise `'<market.id>:<symbol>'` |
| `coin` | base coin (research D8); null only for a Binance symbol without a known quote suffix |
| `==` / `hashCode` | by `market` and `symbol` |

Validation (`Listing.parse(key)` → `Listing?`; `Listing.of(market, symbol)` → `Listing?`):

| Market | Symbol pattern | Notes |
| --- | --- | --- |
| binanceSpot | `^[^\s:]{1,40}$` after upper-casing | a key without `:` is Binance spot; parsing upper-cases it, as `AppState.addSymbol()` does today. As wide as what earlier versions accepted (any non-empty upper-cased text), so every stored entry parses (FR-003; implementation decision 2026-11-29); an unknown symbol simply gets no price, as today |
| bybitSpot, bybitPerpetual | `^[A-Z0-9]{1,30}$` | |
| hyperliquidPerpetual | `^[A-Za-z0-9]{1,20}$` | case kept (`kPEPE`) |
| hyperliquidSpot | `^[A-Za-z0-9]{1,20}/[A-Za-z0-9]{1,20}$` | case kept |
| coinbaseSpot | `^[A-Z0-9]{1,20}-[A-Z0-9]{1,20}$` | |

An unknown market id, an empty or invalid symbol gives null. `Listing.parse(l.key) == l` for every valid listing.

## Market hub (new, `lib/data/market_hub.dart`)

| Member | Meaning |
| --- | --- |
| `MarketHub(Map<Market, MarketRepository>)` | the repositories by market |
| `repositoryFor(Market)` | the repository, or null when the market is not offered (tests) |
| `markets` | the offered markets in `Market` order |

`FinChartApp(repository: binance, markets: {...}?)`: `repository` serves `binanceSpot` (as today); `markets` adds or
replaces markets. `main.dart` passes Bybit, Hyperliquid and Coinbase repositories for their five markets.

## Repositories (new, `lib/data/`; contract in [contracts/market-sources.md](contracts/market-sources.md))

| Class | Markets | Notes |
| --- | --- | --- |
| `BybitRepository(category)` | bybitSpot (`spot`), bybitPerpetual (`linear`) | parsers `parseBybitTickers()`, `parseBybitKlines()`, `parseBybitTickerMessage()`, `parseBybitKlineMessage()` top-level |
| `HyperliquidRepository(kind)` | hyperliquidSpot, hyperliquidPerpetual | catalog loaded once per run (`meta` / `spotMeta`), symbol ↔ API coin; parsers top-level |
| `CoinbaseRepository()` | coinbaseSpot | parsers top-level; live candles through `foldTrade()` |

## Trade folding (new, `lib/data/trade_candle.dart`, pure; research D6)

`Trade {time (UTC), price, size}`; `foldTrade(Candle? newest, Trade trade, Duration interval) → Candle?`:

| Case | Result |
| --- | --- |
| `newest` null | null (no seed yet; the trade waits for the seed) |
| trade in `newest`'s period | `newest` with high = max, low = min, close = price, volume + size |
| trade in a later period | a new candle at the period start of the trade: open = high = low = close = price, volume = size |
| trade before `newest`'s period | null (ignored) |

Weekly periods start on Monday 00:00 UTC; the others are multiples of the interval since the epoch:
`periodStart(time, interval)` (public, also used by the Coinbase stream to know when a period ends).

## Live connection (changed, `lib/data/live_connection.dart`; research D7)

| Member | Change |
| --- | --- |
| `LiveSocket.send(String)` | new; `connectWebSocket()` calls `sendText` |
| `LiveConnection.subscribe` | new, optional: `FutureOr<List<String>> Function()`; asked and sent after every connect, before the connection counts as live; a throw counts as a failed connect (reconnecting, backoff; Hyperliquid's catalog, research D4) |
| `LiveConnection.keepAlive` | new, optional: `({Duration every, String message})`; sent while connected |

## Price feed (changed, `lib/state/price_feed.dart`; research D10)

| Member | Change |
| --- | --- |
| `PriceFeed(hub: MarketHub, ...)` | takes the hub instead of one repository |
| `setSymbols(Set<String> keys)` | listing keys; grouped by market |
| `prices`, `changes`, `dayOpens` | keyed by listing key |
| `statusOf(Market)` | `LiveStatus?` of that market's stream |
| `status` | the worst status of the markets in use (`reconnecting` if any is) |
| `errorOf(Market)` | the last fetch error of that market, or null |
| `refreshMarket(Market)` | fetches that market's prices again (its banner's retry, 2026-11-30); a market not in use does nothing |
| key translation | per market, listing keys are turned into `Listing.symbol` for `fetchPrices()` / `watchPrices()` / `fetchDayOpens()`, and the answers' source symbols (`PriceUpdate.symbol`, map keys) back into listing keys with `Listing.of(market, symbol)`; a source symbol not among the market's watched listings is dropped |
| day opens per market | opens for the current UTC day are kept and never asked again; a fetch asks only for rows without one and merges the answer; rows still missing after a successful answer are retried with `dayOpenRetryDelays` (2, 4, 8 s), as a failed fetch is; the midnight refetch asks for every row (research D9) |

## Alert monitor (changed, `lib/state/alert_monitor.dart`)

One `watchPrices()` per market with waiting alerts, given the `Listing.symbol` of those listings; each
`PriceUpdate.symbol` is turned back into the listing key of its market (`Listing.of(market, symbol).key`) before
`drawingsFor()` is asked, so a price is only ever evaluated against alerts of its own listing (a Bybit perpetual
`BTCUSDT` price never reaches Binance `BTCUSDT` alerts). `AlertFiring.symbol` holds the listing key.

## MVRV feed (changed, `lib/state/mvrv_feed.dart`)

`ensure(asset)`, `stateOf(asset)`, `retry(asset)` take the Coin Metrics asset, `mvrvAssetOf(key)` = `Listing.coin` lower
case; `support(key)` takes the listing key and uses `mvrvAssetOf()` (implementation decision, legacy-design Decision Log).

## Coin avatar (changed, `lib/widgets/coin_avatar.dart`)

`CoinAvatar(symbol: key, ...)` (name kept, holds the listing key): the coin from `iconCoinOf(key)` (`Listing.coin` upper
case), the source mark from `Listing.market.source`, badge letters by `badgeLetters(key)` from the coin or the symbol.

## Routes (changed, `lib/routing/app_routes.dart`; research D12)

`ChartRoute(symbol: key, interval)` (name kept, holds the listing key): `location` = `/chart/<SYMBOL>?interval=` for Binance spot, otherwise
`/chart/<market id>/<URI-encoded symbol>?interval=`; `parse()` accepts both, anything invalid → `HomeRoute`.

## App state (changed, `lib/state/app_state.dart`)

All `String symbol` parameters are listing keys (documentation only); `addSymbol(key)` validates with `Listing.parse()`
(a bare symbol is upper-cased as today) and stores `listing.key`. No other behaviour changes.

## Stored data

No new key and no format change. Values and key suffixes that held a symbol now hold a listing key:
`watchlist`, `groups` (members), `setup.<KEY>`, `view.<KEY>.<interval>`, `drawings.<KEY>`; data of earlier versions are
Binance spot keys as they are (FR-003, SC-002).

## Texts (new `AppStrings` members; research D14)

The Traditional Chinese texts are written in `lib/l10n/app_strings_zh_hant.dart` only (the language check accepts CJK
nowhere else); the column says what they mean.

| Member | zh-Hant (meaning) | en |
| --- | --- | --- |
| `perpetualMark` | the short word for perpetual | Perp |
| `searchAll` | "all" | All |
| `searchFailed(source)` | "could not search" + source | Could not search `$source` |
| `searchRetry` | "retry" | Retry |
| `listingTitle(symbol, source, kind)` | `$symbol · $source` or `$symbol · $source · $kind` | same form |
| `rowNotLive` | "not live" | Not live |
