# Data Model: Daily Stablecoin Issuance and Redemption

**Feature**: `024-stablecoin-supply-flows` | **Date**: 2026-12-07

## Stablecoin (enum, `lib/models/stablecoin.dart`)

| Value | `asset` (Coin Metrics id) | `symbol` (shown as is) | `color` (ARGB) |
| --- | --- | --- | --- |
| `usdt` | `usdt` | `USDT` | `0xFF4CAF50` |
| `usdc` | `usdc` | `USDC` | `0xFF2196F3` |

- The declaration order is the stacking and legend order (USDT first, research D7).
- `Stablecoin.fromAsset(String)` → the value or null (case ignored).

## StablecoinSupplyRow (`lib/models/stablecoin.dart`)

One parsed row of the source: the raw values one day's flow is computed from.

| Field | Type | Rule |
| --- | --- | --- |
| `day` | `DateTime` | UTC midnight of the row's `time` |
| `issued` | `double` | `IssTotNtv`; finite and ≥ 0, otherwise the row is skipped |
| `supply` | `double` | `SplyCur`; finite and ≥ 0, otherwise the row is skipped |

## StablecoinFlow (`lib/models/stablecoin.dart`)

| Field | Type | Rule |
| --- | --- | --- |
| `issued` | `double` | ≥ 0, coins (= US dollars) created |
| `redeemed` | `double` | ≥ 0, coins destroyed |
| `net` (getter) | `double` | `issued − redeemed` |

- Value equality; `+` adds two flows (weekly sums, research D5).
- Built from rows by `stablecoinFlows()` (research D2): for row `d` with row `d − 1` present,
  `issued = d.issued`, `redeemed = max(0, d.issued − (d.supply − (d − 1).supply))`; the first row and a row after a gap
  give no flow.

## StablecoinSeries (typedef, `lib/models/stablecoin.dart`)

`Map<Stablecoin, Map<DateTime, StablecoinFlow>>`: per coin, the flow of every UTC day that has one. A coin missing from
the answer has an empty map. Immutable once built (unmodifiable maps).

## StablecoinForm and StablecoinConfig (`lib/models/stablecoin_config.dart`)

| Field | Type | Default | JSON |
| --- | --- | --- | --- |
| `enabled` | `bool` | `false` | `"enabled": bool` |
| `form` | `StablecoinForm { issuedRedeemed, net }` | `issuedRedeemed` | `"form": "issuedRedeemed" \| "net"` (unknown → `issuedRedeemed`) |

- `StablecoinConfig.defaults`, `copyWith()`, value equality, `toJson()` / `fromJson()` (a non-bool `enabled` →
  unreadable → the setup's `_config()` falls back to the default config, as for every config).
- Always valid (`isValid` true) — there are no numeric parameters.

## IndicatorSetup (changed, `lib/models/indicator_setup.dart`)

- New field `stablecoins` (`StablecoinConfig`, default `StablecoinConfig.defaults`), in `copyWith()`, `==`, `hashCode`,
  `toJson()` under `"stablecoins"` and `fromJson()` (missing → default; the version stays `"v": 1`).

## ChartPane (changed, `lib/models/pane_order.dart`)

- New value `stablecoins`, appended after `mvrv` in `values` and `defaultOrder`. Stored orders without it get it at the
  end through `parsePaneOrder()`.

## StablecoinState (sealed, `lib/state/stablecoin_feed.dart`)

| Class | Meaning |
| --- | --- |
| `StablecoinLoading` | no series yet (never loaded, or the first load runs; also without a repository) |
| `StablecoinReady(series)` | a series; kept while a reload runs or after it fails |
| `StablecoinFailed(error)` | the last load failed and there is no series |

## StablecoinFeed (`lib/state/stablecoin_feed.dart`)

| Member | Rule |
| --- | --- |
| `StablecoinFeed({OnChainRepository? repository, DateTime Function()? now})` | owned by `FinChartApp`, disposed with it |
| `retryAfter` | `Duration(hours: 1)` |
| `ensure()` | loads when there is no series; otherwise only when some coin's newest day is before yesterday (UTC) and the last attempt is at least `retryAfter` old; shares a running load |
| `retry()` | loads now (shares a running load) |
| `state` | the current `StablecoinState` |

Notifies on load start and end; never after `dispose()`.

## Aligned values (`lib/indicators/stablecoin_flows.dart`, pure)

- `stablecoinForCandles(List<Candle> candles, Duration interval, StablecoinSeries series)` →
  `Map<Stablecoin, List<StablecoinFlow?>>`, each list as long as `candles` (research D5).
- `stablecoinLatest(StablecoinSeries series)` → `({DateTime day, Map<Stablecoin, StablecoinFlow> flows})?`: the latest
  day on which every coin has a flow; null when there is none.
- `stablecoinAxisRange(Map<Stablecoin, List<StablecoinFlow?>> values, StablecoinForm form, int first, int last)` →
  `(double lo, double hi)`: the stacked extremes of candles `first..last` and 0, 8 % padding; `(-1, 1)` without values.

## StablecoinPane (`lib/widgets/candle_chart.dart`, a new `SubPane`)

| Field | Type |
| --- | --- |
| `label` | `String` (the translated title) |
| `values` | `Map<Stablecoin, List<StablecoinFlow?>>` (empty unless ready) |
| `form` | `StablecoinForm` |
| `status` | `StablecoinPaneStatus { ready, loading, unavailable }` |
| `latest` | the `stablecoinLatest()` record or null |
| `dayNote` | `StablecoinDayNote { daily, intraday, weekly }` (how the legend names a candle's day) |
| `onRetry` | `VoidCallback?` |
| `legendTakesTaps` (getter) | `status == unavailable && onRetry != null` |

## Stored data

No new key. `setup.<SYMBOL>` / `defaultSetup` gain `"stablecoins": {"enabled": …, "form": …}` and the pane name
`"stablecoins"` in `"paneOrder"`. Flows are kept in memory only. A downgrade to an older build does not know the pane
name and treats such a setup as unreadable (falls back to the default), the accepted cost of earlier sub-pane additions
(012).
