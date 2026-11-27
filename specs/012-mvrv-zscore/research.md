# Research: MVRV Z-Score Sub-Pane

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md)

Probes on 2026-11-26 against the live service (anonymous requests, no account data sent); the raw responses were kept
in the session scratchpad only.

## Decision 1: Data source — Coin Metrics Community API

**Decision**: daily values come from the Coin Metrics Community API (`https://community-api.coinmetrics.io/v4`),
without a key:

- values: `GET /timeseries/asset-metrics?assets=<asset>&metrics=CapMrktCurUSD,CapMVRVCur&frequency=1d&page_size=10000&start_time=2009-01-01`
- supported assets: `GET /catalog-v2/asset-metrics?metrics=CapMVRVCur&page_size=1000` (assets with a `1d` frequency)

Realized value is not served without a key (`CapRealUSD` → `403 forbidden … not available with supplied credentials`),
but follows exactly from the two free metrics: `realized = CapMrktCurUSD / CapMVRVCur`.

Measured:

| Item | Result |
| --- | --- |
| BTC history | 5 975 days, 2010-07-18 … 2026-11-25, one page (`next_page_token` absent), 796 KB, 1.3 s |
| ETH history | 4 128 days, 2015-08-08 … 2026-11-25, one page, 573 KB, 0.9 s |
| Gaps / missing fields | none for BTC and ETH |
| Newest day | the previous UTC day (on 2026-11-26 the newest was 2026-11-25): published after the day ends |
| CORS | `access-control-allow-origin: *` (the web build can call it directly) |
| Rate limit | `x-ratelimit-limit: 6000;w=20` (sliding 20 s window): far above this feature's needs |
| Catalog | 125 assets with daily `CapMVRVCur` (btc, eth, ada, bnb, doge, ltc, link, dot, …; also ids such as `avaxc`, `matic_eth`) |
| Number format | decimal strings (`"1212426296365.84…"`), parsed with `double.parse` |

**Rationale**: free, no key (the spec excludes a paid key), whole history in one request per asset, served to browsers,
and the same source covers every asset in its catalog (the owner chose "every asset the source has").

**Alternatives considered**:

- Binance: has no on-chain values.
- Sites that publish the Z-Score itself (chart pages such as the reference): rendered in the browser, no documented
  public API; scraping is fragile and their terms are unclear.
- Third-party "bitcoin data" APIs with a precomputed Z-Score: BTC only or tight anonymous limits; would not cover the
  owner's "every asset" choice.

## Decision 2: Z-Score computed in the app, standard deviation over the days up to each day

**Decision**: a pure function computes, for each published day `i`,
`z_i = (mc_i − mc_i / mvrv_i) / σ_i`, where `σ_i` is the population standard deviation of `mc_0 … mc_i` (an expanding
window, updated incrementally with Welford's method); `σ_i = 0` (first day, or a constant series) gives no value.

Sample BTC values from this source (expanding window, 2026-11-26):

| Day | Z (expanding) | Z (σ of all history) | MVRV |
| --- | --- | --- | --- |
| 2011-06-08 | 7.68 | 0.00 | 7.39 |
| 2013-12-04 | 7.71 | 0.02 | 4.72 |
| 2017-12-17 | 8.85 | 0.40 | 4.25 |
| 2018-12-15 | −0.49 | −0.04 | 0.69 |
| 2021-04-13 | 5.38 | 1.35 | 3.43 |
| 2021-11-10 | 3.28 | 1.24 | 2.72 |
| 2022-11-21 | −0.32 | −0.14 | 0.78 |
| 2026-11-25 | 0.23 | 0.23 | 1.14 |

**Rationale**: the spec's FR-003 ("all days up to and including that day"). The all-history variant flattens early
cycles to about 0 and changes every past value each day, which matches neither the spec nor the commonly published
charts. Welford keeps the 1e12-sized market values numerically stable over 6 000 days.

**Known difference** (to tell the owner at design confirmation): other sites use other realized-value data (their own
on-chain accounting), so values differ in level; with this source the 2021 tops reach 5.4 and 3.3, below the 7 zone.
This supports the owner's choice to draw the upper zone for BTC only and as an orientation, not a signal. SC-002
compares with a reference computation on the same data, not with another site.

**Alternatives considered**: the precomputed metric of the source (none is served for free); a rolling window (e.g.
4 years): not the indicator's definition.

## Decision 3: Which symbols are supported — base asset matched against the catalog

**Decision**: `baseAssetOf(symbol)` (pure) removes the longest known quote currency suffix (`USDT`, `USDC`, `FDUSD`,
`TUSD`, `BUSD`, `DAI`, `USD`, `BTC`, `ETH`, `BNB`, `EUR`, `TRY`, `BRL`, `JPY`, … listed in the data model) and lower-cases
the rest; the symbol is supported when that id is in the catalog set. Catalog ids with a suffix (`matic_eth`, `avaxc`)
never match a symbol; those assets stay unsupported.

The catalog is requested once per app run, the first time it is needed (the indicator sheet opens, or a chart opens with
MVRV Z on), and kept in memory. While it is loading or after it failed, support is "unknown": the switch stays enabled
without a reason; turning it on fetches the values, and a failure shows the unavailable message with retry. A failed
catalog is tried again by the next `ensureCatalog()` once the failure is at least one hour old (so reopening the sheet
does not hammer a failing service), and at once by a retry.

**Rationale**: the catalog decides support, as the owner asked ("every asset the source has"); a suffix list is enough
for the exchange's symbols (the app already lists them from the price ticker, which has no base asset field).

**Alternatives considered**: Binance `exchangeInfo` `baseAsset` (exact, but a large extra request and a new market data
method for one string); a hard-coded asset list (stale as the source adds assets).

## Decision 4: Loading and freshness — an app-wide feed, refetched while yesterday is missing

**Decision**: an app-wide `MvrvFeed` (`ChangeNotifier`, owned by `FinChartApp` like `AlertMonitor`) keeps, per asset,
the computed series, the time of the last fetch and the last error. A screen asks `ensure(asset)`: it fetches when there
is no series yet, or when the series' newest day is before yesterday (UTC) **and** the last fetch is at least one hour
old; requests for an asset in flight are shared. `retry(asset)` fetches at once. Nothing is stored on disk.

This refines FR-007's "at most once per asset per UTC day": the source publishes day D some time after D ends, so a
fetch shortly after 00:00 UTC may not have D yet; one more fetch per hour until it arrives keeps the newest day current
(typically one or two requests per asset per day, never more than 24). The spec is updated with this wording.

**Rationale**: values are shared by every chart of the same asset (BTCUSDT and BTCFDUSD) and by interval switches;
keeping the feed app-wide avoids refetching 0.8 MB on every chart open. Calls happen on chart open, interval switch,
app resume and retry; no timer is needed, because an intraday chart crossing midnight shows "—" for the new day anyway
(spec US2 scenario 3) until the next of those events.

**Alternatives considered**: a feed per chart screen (refetches on every open); `SharedPreferences` cache (≈ 0.5 MB
JSON per asset in browser storage, slows startup; the spec leaves it to planning, and the measured 1 s fetch does not
need it); a midnight timer like `PriceFeed` (would still miss the late publication).

## Decision 5: A separate on-chain repository, not a `MarketRepository` method

**Decision**: a new interface `OnChainRepository` (`fetchMvrvAssets()`, `fetchMvrvDays(asset)`) with
`CoinMetricsRepository` (package `http`, injectable `http.Client` and base URL, top-level `parseMvrvAssets()` /
`parseMvrvDays()`), errors as the existing `MarketDataException` (`network` / `status`, rendered by `errorText()`).
`FinChartApp` takes an optional `onChain` (main passes `CoinMetricsRepository()`); without it nothing is supported, so
existing widget tests never touch the network. Tests use `FakeOnChainRepository`.

**Rationale**: `MarketRepository` is one market's candles and prices ("a new market is a new `MarketRepository`"); the
on-chain values come from another service and serve every market. Screens still never call HTTP directly.

**Alternatives considered**: add methods to `MarketRepository` (every market implementation and fake would need them).

## Decision 6: Candle alignment — by UTC day, weekly by the last published day

**Decision**: a pure `mvrvForCandles(candles, interval, series)` returns one `double?` per candle: for intervals of one
day or less, the value of the candle's UTC day (`DateTime.utc(y, m, d)` of the start); for the weekly interval, the
value of the latest published day in `[start, start + 7 days)`; otherwise null. The series is a day → value map, so the
cost is O(candles) (O(7 × candles) weekly).

**Rationale**: FR-004; the existing indicators also return `List<double?>` as long as the candles, with null breaking
the line, so the painter needs no new concept.

## Decision 7: Painting and the legend

**Decision**: `MvrvPane extends SubPane` (values per candle, `upperZone` bool true for BTC only, a `status`
loading / unavailable / unsupported / ready). `_range()` covers the visible values and always 0, never forced up to 7;
zones are filled where they intersect the pane (`> 7` light red for BTC, `< 0` light green), a zero line, the Z line in
one colour with breaks at nulls. `_SubPaneLegend` shows `MVRV Z 0.23` (two decimals, `—` without a value) or the status
text; when unavailable, the legend row is a tappable retry (`Key('mvrv-retry')`), the one sub-pane legend that is not
`IgnorePointer`.

**Rationale**: follows the existing sub-pane pattern (sealed `SubPane` makes the analyzer list every place to extend);
a retry inside the pane is where the message is.

**Alternatives considered**: retry only through the app bar reload (reloads candles too and is not where the message
is).

## Decision 8: Settings — `MvrvConfig` in `IndicatorSetup`, `ChartPane.mvrv` appended

**Decision**: `MvrvConfig { enabled }` (default off) is a new field of `IndicatorSetup` with JSON key `mvrv` (missing in
older stored setups → default), and `ChartPane.mvrv` is appended to `defaultOrder` (older saved orders get it appended by
`parsePaneOrder()`). `AppState.setMvrv(symbol, config)` follows the mutator rules. "Reset this chart" and "Make
default" cover it through `IndicatorSetup`.

**Rationale**: CLAUDE.md: "A new indicator setting goes into `IndicatorSetup` …, not into a new key"; "A new sub-pane
type also needs a `ChartPane` value".

## Decision 9: No new package (Constitution IV)

`http` (already used for Binance) is enough; JSON through `dart:convert`. N/A.

## Decision 10: Verification

- Unit: `mvrvZScore()` against hand-computed values (three days), σ = 0, Welford vs direct computation on 6 000
  synthetic days; `mvrvForCandles()` for 1h, 1d, 1w, gaps and days before the series; `baseAssetOf()`; parsers with
  recorded response shapes (`MockClient`), the 403 error shape, unreadable rows skipped; `MvrvConfig` / `IndicatorSetup`
  JSON and older setups; `MvrvFeed` freshness (fake clock: no refetch the same day, hourly refetch while yesterday is
  missing, shared in-flight request, retry).
- Widget: switch on → sub-pane and legend; unsupported asset → disabled switch with reason, no request; error →
  message and retry; pane order and restart; English and Traditional Chinese.
- SC-002: a test computes five sampled days of a recorded BTC fixture with an independent two-pass formula and compares
  with the sub-pane values to two decimals.
- SC-004: the paint test gets a case with the MVRV pane on 1 000 candles (same 2 ms limit).
- By hand (quickstart): real data on the web and on Android, values against a direct calculation.
