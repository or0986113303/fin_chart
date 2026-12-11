# Contract: Holder Supply Sub-pane (UI and source)

**Feature**: `029-wallet-count-pane` | **Date**: 2026-12-09

Ids are referenced by `tasks.md` and the tests.

## V. Values

| Id | Rule |
| --- | --- |
| V1 | BTC holding time per day: more than one year = sum of `age_1y_2y` … `age_10y`; less = sum of `age_0d_1d` … `age_6m_1y`, exactly as published (SC-001). |
| V2 | BTC balance per day: under 1, 1-10, 10-100, 100-1 000 from one series each; 1 000 and more = `10K-1K` + `10K`; only days all six series have. |
| V3 | ETH holding time per day: more than one year = `ethActive1y × ethSupply`, less = `ethSupply −` that; only days both have. |
| V4 | Values are in coins; the legend shows them with `formatVolume()` (`14.2M`). |

## A. Alignment

| Id | Rule |
| --- | --- |
| A1 | 15m / 1h / 4h / 1d: the candle's UTC day; the legend says "daily" on intraday charts. |
| A2 | 1w: the newest published day within the candle's seven days. |
| A3 | No day: no value; lines are broken there, never joined across a gap. |
| A4 | The legend without the crosshair names the newest day of the series and its values; with it, the candle's day. |

## P. Pane and switch

| Id | Rule |
| --- | --- |
| P1 | Off by default; `holders-switch` in the indicator sheet after the stablecoin switch, per symbol; `holders-form-time` / `holders-form-amount` while on. |
| P2 | BTC and ETH listings of every market; other coins: the switch disabled with `holdersUnsupported`. |
| P3 | On ETH the amount form is disabled with `holdersBtcOnly` (research D4, owner's answer 2026-12-09). |
| P4 | Pane order, reset, make default and pane heights (028) as for the other sub-panes; off = the chart exactly as before (SC-004). |

## L. Loading and source

| Id | Rule |
| --- | --- |
| L1 | Candles never wait; while a series loads the legend shows `holders-status` "loading". |
| L2 | A failure without a stored series: "unavailable" and `holders-retry`; with one: the stored values stay. |
| L3 | A series is requested only when shown; stored days are used first; a refresh only when the newest day is older than expected, once an hour at most, also across restarts (the last try per series is stored, `holdersAttempts`). |
| L4 | At most 6 requests an hour and 12 a day for the whole app (stored); over it: no request, "unavailable". |
| L5 | `holders-source` credits BGeometrics in the legend. |
