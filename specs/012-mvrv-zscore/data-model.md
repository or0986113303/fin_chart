# Data Model: MVRV Z-Score Sub-Pane

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

## MvrvDay (new, `lib/models/mvrv_day.dart`, pure)

| Field / member | Type | Rule |
| --- | --- | --- |
| `day` | `DateTime` | UTC midnight of the day |
| `marketValue` | `double` | `CapMrktCurUSD`, finite and > 0 |
| `mvrv` | `double` | `CapMVRVCur`, finite and > 0 |
| `realizedValue` | `double` (getter) | `marketValue / mvrv` |

A row of the source with a missing, unparsable or non-positive value is skipped by the parser (no `MvrvDay`).

## mvrvZScore / mvrvForCandles (new, `lib/indicators/mvrv.dart`, pure)

| Function | Contract |
| --- | --- |
| `mvrvZScore(List<MvrvDay> days)` → `Map<DateTime, double>` | `days` in ascending order; for each day `i`, `z_i = (mc_i − realized_i) / σ_i` with `σ_i` the population standard deviation of `mc_0 … mc_i` (Welford); days with `σ_i == 0` (the first day, a constant series) are left out. Keys are UTC midnights |
| `mvrvForCandles(List<Candle> candles, Duration interval, Map<DateTime, double> z)` → `List<double?>` | one entry per candle: `interval ≤ 1 day` → `z[utcDay(candle.time)]`; `interval == 7 days` → the value of the latest key in `[utcDay(start), utcDay(start) + 7 days)`; missing → `null` |
| `mvrvLatest(Map<DateTime, double> z)` → `MvrvLatest?` (record `({DateTime day, double value})`) | the latest key and its value; empty → `null` (FR-011) |
| `mvrvAxisRange(Iterable<double?> visible)` → `(double lo, double hi)` | the range of the non-null values extended to include 0, with 8 % padding as the other sub-panes; never raised to include 7 (the upper zone is drawn only where it falls inside); no values → `(-1, 1)` |

## baseAssetOf (new, `lib/models/mvrv_day.dart`, pure)

`baseAssetOf(String symbol)` → `String?`: removes the longest of `mvrvQuoteSuffixes` from the end of the upper-case
symbol and returns the rest in lower case; `null` when no suffix matches or nothing is left.

`mvrvQuoteSuffixes`: `USDT`, `USDC`, `FDUSD`, `TUSD`, `BUSD`, `USDP`, `DAI`, `USD`, `BTC`, `ETH`, `BNB`, `EUR`, `TRY`,
`BRL`, `JPY`, `GBP`, `AUD`. Examples: `BTCUSDT` → `btc`, `ETHBTC` → `eth`, `BTCFDUSD` → `btc`, `USDT` → `null`.

`mvrvUpperZoneAsset`: `btc` (the only asset with the upper zone at 7, spec FR-005).

## MvrvConfig (new, `lib/models/mvrv_config.dart`)

| Field / member | Type | Rule |
| --- | --- | --- |
| `enabled` | `bool` | default `false` |
| `label` | `String` | `MVRV Z` (an indicator abbreviation, not translated) |
| `isValid` | `bool` | always `true` |
| JSON | `{"enabled": bool}` | missing → `false` |

Constants: `upperZone = 7`, `lowerZone = 0`, `color` (line colour, ARGB).

## IndicatorSetup (changed, `lib/models/indicator_setup.dart`)

New field `mvrv` (`MvrvConfig`, default `MvrvConfig.defaults`) in the constructor, `copyWith`, `==` / `hashCode` and JSON
(key `mvrv`; absent in an older stored setup → default; unreadable → the whole setup unreadable, as for the other
configs). The JSON version stays `"v": 1`.

## ChartPane (changed, `lib/models/pane_order.dart`)

`mvrv` is added to the enum and appended to `defaultOrder` (`price, volume, delta, rsi, macd, mvrv`); older saved orders
get it appended by `parsePaneOrder()`. `AppStrings.paneName(ChartPane.mvrv)` = `MVRV Z`.

## AppState (changed, `lib/state/app_state.dart`)

`setMvrv(String symbol, MvrvConfig config)` → `Future<bool>`: mutator rules of CLAUDE.md (unchanged value → `true`
without notifying or writing; otherwise update the symbol's setup, notify, write `setup.<SYMBOL>`).

## OnChainRepository (new, `lib/data/onchain_repository.dart`)

```text
abstract interface class OnChainRepository
  Future<Set<String>> fetchMvrvAssets()            asset ids with daily MVRV (lower case)
  Future<List<MvrvDay>> fetchMvrvDays(String asset) ascending, whole history
```

Errors: `MarketDataException.network(detail)` / `.status(code, detail)` (unchanged class).

## CoinMetricsRepository (new, `lib/data/coin_metrics_repository.dart`)

| Member | Rule |
| --- | --- |
| constructor | optional `http.Client client`, `String baseUrl = 'https://community-api.coinmetrics.io/v4'` |
| `fetchMvrvAssets()` | `GET /catalog-v2/asset-metrics?metrics=CapMVRVCur&page_size=1000` → `parseMvrvAssets()` |
| `fetchMvrvDays(asset)` | `GET /timeseries/asset-metrics?assets=<asset>&metrics=CapMrktCurUSD,CapMVRVCur&frequency=1d&page_size=10000&start_time=2009-01-01`; follows `next_page_url` while present (not expected for daily data, guarded to 10 pages) → `parseMvrvDays()` |
| `parseMvrvAssets(String body)` | top level: ids of `data[]` entries whose `metrics[]` has `CapMVRVCur` with a `frequencies[]` entry `1d` |
| `parseMvrvDays(String body)` | top level: `data[]` rows → `MvrvDay` (time `YYYY-MM-DDT00:00:00…Z`, decimal strings); unreadable rows skipped; sorted ascending; a body that is not the expected JSON → `FormatException` (reported as a network error) |

## MvrvFeed (new, `lib/state/mvrv_feed.dart`)

`ChangeNotifier`, owned by `FinChartApp`, given to `ChartScreen` and `IndicatorSheet`.

| Member | Rule |
| --- | --- |
| constructor | `OnChainRepository? repository` (null: nothing supported), injectable `DateTime Function() now` |
| `support(String symbol)` | `supported` when `baseAssetOf(symbol)` is in the catalog; `unsupported` when it is not, when the symbol has no base asset, or when there is no repository; `unknown` while the catalog is not loaded or its last load failed |
| `ensureCatalog()` | loads the catalog once per run; after a failure, a later `ensureCatalog()` tries again only when the failure is at least one hour old; `retry()` tries again at once |
| `ensure(String asset)` | fetch when no series, or when the newest day < yesterday (UTC) and the last fetch ≥ 1 h ago; one request in flight per asset |
| `retry(String asset)` | fetch now (also retries a failed catalog) |
| `stateOf(String asset)` | `MvrvState`: `loading` / `ready(Map<DateTime, double> z)` / `failed(Object error)`; ready keeps the old series during a refetch |
| `dispose()` | later results are dropped |

`MvrvSupport` and the sealed `MvrvState` live in the same file.

## MvrvPane (new, `lib/widgets/candle_chart.dart`)

`final class MvrvPane extends SubPane`: `values` (`List<double?>`, per candle), `upperZone` (`bool`), `status`
(`MvrvPaneStatus`: `ready`, `loading`, `unavailable`, `unsupported`), `onRetry` (`VoidCallback?`, used when
`unavailable`), `latest` (`MvrvLatest?`, from `mvrvLatest()` when ready). Painting, range, axis labels and legend:
research D7; a legend candle without a value whose UTC day is after `latest.day` shows `mvrvLatest(value, date)` with
`Key('mvrv-legend-latest')` (FR-011), the date from `formatUtcDate()` in `lib/util/format.dart`.

## ChartScreen / IndicatorSheet (changed)

- `ChartScreen._subPane(ChartPane.mvrv, …)`: when `setup.mvrv.enabled`, builds `MvrvPane` from `MvrvFeed` (support,
  state, `mvrvForCandles()`), calls `ensure()` on open, interval switch and resume.
- `IndicatorSheet`: switch `Key('mvrv-switch')` with title `MVRV Z`; disabled with subtitle `mvrvUnsupported` when
  `support(symbol) == unsupported`; calls `ensureCatalog()` when it opens.

## Stored data (SharedPreferences)

No new key. `setup.<SYMBOL>` and `defaultSetup` (`"v": 1`) gain `"mvrv": {"enabled": false}`; `paneOrder` gains
`"mvrv"`. Older stored setups read with the default and the pane appended. On-chain values are never stored.
