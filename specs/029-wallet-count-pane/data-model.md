# Data Model: Holder Supply Sub-pane ("wallet chart", BTC, ETH)

**Feature**: `029-wallet-count-pane` | **Date**: 2026-12-09

## HolderForm (new enum, `lib/models/holder_supply.dart`)

`holdingTime` (two groups) and `holdingAmount` (five groups). JSON names as the enum names.

## HolderCoin (new enum, same file)

`btc`, `eth`; `fromAsset(String asset)` → the coin for `mvrvAssetOf(key)` values `btc` / `eth`, else null (research D8).
`supports(HolderForm form)`: both forms for `btc`, `holdingTime` only for `eth` (research D4, owner's answer 2026-12-09).

## HolderGroup (new, same file)

The groups of a form, in display order with their colour (from `IndicatorConfig.palette`):

| Form | Groups |
| --- | --- |
| `holdingTime` | `moreThanYear`, `lessThanYear` |
| `holdingAmount` (BTC) | `under1`, `from1To10`, `from10To100`, `from100To1k`, `atLeast1k` |

## HolderDay (new, same file, pure)

| Field | Type | Rule |
| --- | --- | --- |
| `day` | `DateTime` | UTC midnight |
| `values` | `List<double>` | one per group of the form, in group order, every value finite and ≥ 0 |

## HolderSeries (new, same file)

| Field | Type | Rule |
| --- | --- | --- |
| `coin` | `HolderCoin` | |
| `form` | `HolderForm` | |
| `days` | `List<HolderDay>` | ascending, one per day, no duplicates |

- `latest` → the newest day or null.
- `merge(List<HolderDay> newer)` → days of both, `newer` winning on the same day (incremental loads, research D5).
- Versioned JSON `{"v":1,"coin":"btc","form":"holdingTime","days":[["2026-12-08",14180396.8,5742351.9],...]}`;
  `fromJson` returns null for another version, coin or form, or when `days` is not a list; a row with a bad date, the
  wrong number of values or a negative / non-finite value is left out.

## HolderSupplyConfig (new, `lib/models/holder_supply_config.dart`)

| Field | Type | Default | Rule |
| --- | --- | --- | --- |
| `enabled` | `bool` | `false` | |
| `form` | `HolderForm` | `holdingTime` | an unknown stored form reads as the default |

Part of `IndicatorSetup` (`holders`, JSON `"holders":{"enabled":false,"form":"holdingTime"}`), with `copyWith`, `==`, as
`StablecoinConfig` (024); older setups take the default. `ChartPane.holders` is appended after `stablecoins` (older
orders get it appended by `parsePaneOrder()`).

## Parsing (in `lib/data/bgeometrics_repository.dart`, pure top-level functions)

| Function | Input | Output |
| --- | --- | --- |
| `parseHodlWaves(String body)` | the `hodl-waves-supply` answer | `List<HolderDay>` of `holdingTime` (research D2); a row missing any of the 13 bands or with a non-numeric band is left out; a body that is not a JSON list throws `MarketDataException` |
| `parseSingleSeries(String body)` | one `coins-addr-*` / `eth-*` answer | `Map<DateTime, double>`: the one field that is not `d`, `unixTs`, `delayed`, `message`; numbers or decimal strings |
| `combineBalanceBands(List<Map<DateTime, double>> six)` | the six BTC balance series in the order of research D3 | `List<HolderDay>` for the days all six have (research D3) |
| `combineEthHoldingTime(Map active, Map supply)` | `ethActive1y`, `ethSupply` | `List<HolderDay>` (research D2), days both have, share within 0..1 |

## HolderSupplyRepository (new interface, `lib/data/holder_supply_repository.dart`)

`Future<List<HolderDay>> fetchDays(HolderCoin coin, HolderForm form, {DateTime? from})`; errors as
`MarketDataException` (a 429 as `.status(429, ...)`). `int requestCount(HolderCoin coin, HolderForm form)`: the requests
one `fetchDays()` makes (1 BTC by time, 6 BTC by balance, 2 ETH; added in US4 so the feed's budget needs no knowledge of
the source). `BGeometricsRepository` implements it (research D1) with an optional `http.Client` and base URL for tests.

## HoldersFeed (new, `lib/state/holders_feed.dart`, app-wide, owned by `FinChartApp`)

| Member | Rule |
| --- | --- |
| `ensure(HolderCoin coin, HolderForm form)` | never awaited: memory, else the stored series and its stored last try, then a load when the newest day is older than expected (yesterday for BTC, eight days ago for ETH) and the last try for that series was ≥ 1 h ago (also across restarts) and the budget allows; a running load is shared |
| `retry(coin, form)` | loads again now (within the budget); the only way to load within the hour of a stored try |
| `triedRecently` | the error of a series without stored days whose stored last try is less than an hour old (after a restart): "unavailable" with the retry, never an endless "loading" |
| `stateOf(coin, form)` | sealed `HoldersState`: `HoldersLoading`, `HoldersReady(series)` (kept while a refresh runs or fails), `HoldersFailed(error)` (no series) |
| budget | at most `budgetPerHour` 6 and `budgetPerDay` 12 requests, counted with stored timestamps (`holdersRequests`; a time in the future or a day old is dropped); a load needing more than its `requestCount()` of what is left fails with `HoldersFeed.budgetUsed` without requesting; a request that fails still counts |
| refresh | from the newest stored day minus `overlap` 7 (`?startday=`), merged with `HolderSeries.merge()` and stored |
| injectable | repository (null = none: every state failed, nothing requested), store, `now` |

## SettingsStore (changed)

| Key | Value |
| --- | --- |
| `holders.<coin>.<form>` | `HolderSeries` JSON; unreadable → null (loaded again) |
| `holdersRequests` | `{"v":1,"t":[<UTC ms>,...]}`: request times of the last 24 h; unreadable → empty |
| `holdersAttempts` | `{"v":1,"btc.holdingTime":<UTC ms>,...}`: the last try per series (`<coin>.<form>`), written with every try (also one the budget refused); unreadable → empty, an entry with an unknown series or a non-integer left out |

## Alignment (`lib/indicators/holder_supply.dart`, pure)

| Function | Rule |
| --- | --- |
| `holderSupplyForCandles(series, candles, interval)` | `List<List<double>?>` as long as the candles: up to 1 day the candle's UTC day; weekly the newest day within the candle's seven days; else null (research D7) |
| `holderAxisRange(values, first, last)` | min / max of the visible values with 8 % padding; null when none |

## HoldersPane (new `SubPane`, `lib/widgets/candle_chart.dart`)

| Field | Purpose |
| --- | --- |
| `values` | from `holderSupplyForCandles()` |
| `groups` | labels (from `AppStrings`) and colours |
| `status` | `HoldersPaneStatus` `ready` / `loading` / `unavailable` / `unsupported` |
| `latest` | the newest day and its values, for the legend without the crosshair |
| `intraday` | `bool`: candles shorter than a day, so the legend names the whole day (A1); planned as `dayNote`, a bool is enough with one note |
| `onRetry` | the legend's retry when `unavailable` (`legendTakesTaps`, as MVRV Z) |

`SubPane.pane` → `ChartPane.holders`. The legend credits BGeometrics (`AppStrings.holdersSource`).
