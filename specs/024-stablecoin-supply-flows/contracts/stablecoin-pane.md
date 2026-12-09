# Contract: Stablecoin Sub-Pane

**Feature**: `024-stablecoin-supply-flows` | **Date**: 2026-12-07

Rules the tests verify. Keys are `Key(...)` values of the widgets.

## Source and flows (S)

- **S1** `fetchStablecoinDays()` requests `timeseries/asset-metrics` with `assets=usdt,usdc`,
  `metrics=IssTotNtv,SplyCur`, `frequency=1d`, `page_size=10000`, `start_time=2009-01-01` on the configured base URL,
  follows `next_page_url` only on the same service and at most 10 pages, and returns a `StablecoinSeries`.
- **S2** Rows are grouped by asset (case ignored; unknown assets ignored), ordered by day; a row with an unreadable
  day, or a missing, non-finite or negative `IssTotNtv` / `SplyCur`, is skipped.
- **S3** Flows follow research D2: `issued = IssTotNtv(d)`, `redeemed = max(0, IssTotNtv(d) − (SplyCur(d) −
  SplyCur(d − 1)))`, only when day `d − 1` has a row; `net = issued − redeemed`.
- **S4** A non-200 answer is `MarketDataException.status`, a client failure or an unreadable body
  `MarketDataException.network`.

## Feed (F)

- **F1** `ensure()` without a series loads once; concurrent calls share the load.
- **F2** With a series whose coins all have yesterday (UTC), `ensure()` requests nothing.
- **F3** With a coin lacking yesterday, `ensure()` loads again only when the last attempt is at least 1 h old.
- **F4** A failed load without a series gives `StablecoinFailed`; with a series the series stays ready.
- **F5** `retry()` loads at once; no repository → no request, state loading.

## Alignment (A)

- **A1** Candles of 15m, 1h, 4h and 1d get the flow of their UTC day; null for a day without a flow.
- **A2** Weekly candles get the sum of the flows of the published days in `[start, start + 7 days)`; null when none.
- **A3** `stablecoinLatest()` is the latest day on which both coins have a flow.

## Pane (P)

- **P1** Off by default; `stablecoin-switch` in the indicator sheet turns it on for the symbol; the sub-pane appears at
  once; the switch row shows `stablecoinTitle` and `stablecoinHint`.
- **P2** `stablecoin-form-issued-redeemed` / `stablecoin-form-net` (shown while on) choose the form; the sub-pane redraws at once;
  the choice is stored in the symbol's setup.
- **P3** Issued / redeemed form: per candle, issuance stacked upward (USDT, then USDC), redemption downward (USDT nearest zero);
  net form: positive nets upward, negative downward, same coin order; bars `barW` wide; a zero line.
- **P4** USDT bars and legend parts use `0xFF4CAF50`, USDC `0xFF2196F3`.
- **P5** The axis covers the stacked extremes of the visible candles and 0, with 8 % padding; labels in the short volume
  form.
- **P6** `ChartPane.stablecoins` moves in the pane order like the other sub-panes; stored orders without it get it last.
- **P7** Reset this chart and Make default include the stablecoin config.
- **P8** The pane is offered on every market and symbol.

## Legend (L)

- **L1** With the crosshair on a candle with a flow: `stablecoin-legend-day` names the day (`stablecoinDay(date)`, on
  intraday intervals `stablecoinDaily(date)`, on weekly candles `stablecoinWeek(Monday)`), and `stablecoin-legend-usdt`
  / `stablecoin-legend-usdc` give the amounts: issued / redeemed form `+<issued> / −<redeemed>`, net form the signed net, in the
  short volume form.
- **L2** Without the crosshair, or on a candle without a flow: the latest common day (`stablecoinLatest(date)`) and its
  amounts.
- **L3** Loading: `stablecoin-legend-status` with `stablecoinLoading`; the candles are shown (SC-004).
- **L4** Failed without a series: `stablecoin-retry` with `stablecoinUnavailable`; a tap calls `retry()`.
- **L5** `stablecoin-legend-source` reads `Coin Metrics` in every state.
- **L5a** The MVRV Z legend shows `mvrv-legend-source` reading `Coin Metrics` in every state (FR-008a).
- **L6** Texts follow the chosen language; coin symbols, amounts and the source name are not translated.

## Performance (M)

- **M1** With the pane on, one paint of 1 000 daily or weekly candles takes at most 1 ms more than with it off (SC-003).
