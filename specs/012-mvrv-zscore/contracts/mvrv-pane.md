# Contract: MVRV Z-Score Sub-Pane

**Feature**: [../spec.md](../spec.md) | **Data model**: [../data-model.md](../data-model.md)

## Pure functions

| Function | Contract |
| --- | --- |
| `mvrvZScore(days)` | `(mc − mc / mvrv) / σ`, σ = population standard deviation of market values up to the day; no entry where σ = 0 |
| `mvrvForCandles(candles, interval, z)` | `≤ 1 day`: the candle's UTC day; `7 days`: latest day with a value in the candle's week; else `null` |
| `mvrvAxisRange(visible)` | covers the non-null values and 0 with 8 % padding; never raised to 7 |
| `baseAssetOf(symbol)` | longest quote suffix removed, lower case; `null` without a known suffix |
| `parseMvrvAssets(body)` | assets with daily `CapMVRVCur` |
| `parseMvrvDays(body)` | ascending `MvrvDay`s; unreadable rows skipped; malformed body → `FormatException` |

## External service (Coin Metrics Community API, no key)

| Request | Used for | Expected |
| --- | --- | --- |
| `GET /v4/catalog-v2/asset-metrics?metrics=CapMVRVCur&page_size=1000` | supported assets | `200`, `data[].asset`, `data[].metrics[].frequencies[].frequency` |
| `GET /v4/timeseries/asset-metrics?assets=<id>&metrics=CapMrktCurUSD,CapMVRVCur&frequency=1d&page_size=10000&start_time=2009-01-01` | values | `200`, `data[]` rows `{asset, time, CapMrktCurUSD, CapMVRVCur}` (decimal strings); `next_page_url` when more |
| any error status | — | `MarketDataException.status(code, detail)`; transport errors `.network(detail)` |

Requests carry no user data. At most one request per asset in flight; refetch rules in data-model.md `MvrvFeed`.

## IndicatorSheet

| Key | Shown | Behaviour |
| --- | --- | --- |
| `mvrv-switch` | always | title `MVRV Z`; toggles `setMvrv(symbol, …)`; disabled with subtitle `mvrvUnsupported` when the symbol's asset is unsupported |

## Chart sub-pane

| Situation | Sub-pane | Legend |
| --- | --- | --- |
| values loaded | Z line (breaks at `null`), zero line, lower zone `< 0`; upper zone `> 7` for BTC only; axis covers visible values and 0 | `MVRV Z <value, 2 decimals>` or `MVRV Z —`; a candle after the latest published day: `MVRV Z —` + `mvrvLatest(value, date)` (`Key('mvrv-legend-latest')`, FR-011) |
| loading (no series yet) | empty | `MVRV Z` + `mvrvLoading` |
| failed (no series) | empty | `mvrvUnavailable` as a button `Key('mvrv-retry')` → `MvrvFeed.retry()` |
| failed with an older series | the older series | as loaded (the newest days show `—`) |
| unsupported asset, setting on (copied default) | empty | `MVRV Z` + `mvrvUnsupported` |

The pane takes part in the pane order (`ChartPane.mvrv`, name `MVRV Z`) like the other sub-panes.

## AppStrings (zh-Hant and en)

| Member | en |
| --- | --- |
| `mvrvUnsupported` | Not available for this asset |
| `mvrvLoading` | Loading… |
| `mvrvUnavailable` | Values unavailable – tap to retry |
| `mvrvLatest(String value, String date)` | Latest {value} ({date}) |

`paneName(ChartPane.mvrv)` returns `MVRV Z` in both languages (abbreviation, not translated).
