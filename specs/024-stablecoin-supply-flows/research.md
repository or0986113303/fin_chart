# Research: Daily Stablecoin Issuance and Redemption

**Feature**: `024-stablecoin-supply-flows` | **Date**: 2026-12-07

The candidate services were probed on 2026-12-07 with the owner's approval (9 public read-only requests, no personal
data); the raw answers are in `.dev/024-sources/` (not committed; the test fixture is cut from them, D9).

## D1. Data source: Coin Metrics Community, `IssTotNtv` and `SplyCur` of `usdt` and `usdc`

**Decision**: one request to the Coin Metrics Community API, the service the MVRV Z-Score already uses (012):

```text
GET https://community-api.coinmetrics.io/v4/timeseries/asset-metrics
    ?assets=usdt,usdc&metrics=IssTotNtv,SplyCur&frequency=1d&page_size=10000&start_time=2009-01-01
```

`IssTotNtv` is the number of coins created that UTC day; `SplyCur` the supply at the end of the day. The redeemed
amount follows from them (D2). `next_page_url` is followed on the same service, at most 10 pages, as for MVRV.

**Findings** (answers of 2026-12-07):

- Both assets are listed with `IssTotNtv`, `IssTotUSD` and `SplyCur` at daily frequency, community access, no key,
  `access-control-allow-origin: *`.
- `usdt`: 4 445 days from 2014-10-06, `usdc`: 3 048 days from 2018-08-03, both up to 2026-12-06 (yesterday) on
  2026-12-07; no day lacks a value; together 7 493 rows, one page, about 1 MB (0.5 MB per asset alone).
- `usdt` and `usdc` are Coin Metrics' totals over the blockchains it covers: on the days checked the issuance of `usdt`
  equals the sum of `usdt_eth` and `usdt_trx` (plus `usdt_omni` / `usdt_avaxc`), and its supply (180.07 B) exceeds
  Ethereum + Tron (174.50 B) by the other chains. `usdc` likewise sums `usdc_eth`, `usdc_trx`, `usdc_avaxc`.
- `IssTotNtv` is never negative (0 of 7 493 rows), so it is the gross creation, not a net change.
- The implied redemption `IssTotNtv − (SplyCur(d) − SplyCur(d − 1))` is never below −1 coin except on one day
  (2021-03-18: −20 USDT, −291 USDC), so it is the gross destruction up to rounding.
- USDT issuance comes in large batches (e.g. 1 000 M on 2026-08-10, 3 000 M on 2026-08-21) on 487 of 4 445 days, the
  pattern of Tether minting into its treasury; USDC is issued on most days (2 829 of 3 047 on Ethereum).
- The supply moves consistently with the independent DefiLlama circulating series (USDT 2026-08-22 → 2026-12-06:
  Coin Metrics 189.16 B → 180.07 B, DefiLlama 183.18 B → 171.98 B).

**Rationale**: the only key-free source found that gives issuance and redemption separately (the spec's default form)
for both coins, with the whole history, cross-origin access for the web build, and an existing, integration-tested
client in the app.

**Alternatives considered**:

- DefiLlama Stablecoins (`stablecoins.llama.fi/stablecoincharts/all?stablecoin=1|2`, CORS `*`, 3 296 days for USDT):
  only the circulating supply per day; `totalMintedUSD` is 0 on every day. Only the net change follows; kept as the
  fallback should Coin Metrics drop the metrics.
- Tether transparency, Circle's API and public blockchain nodes (mint / burn events per contract): not probed, since
  Coin Metrics already answers the question; events per chain would need many requests per day of history.
- Keyed services (Glassnode, CryptoQuant, Dune, Etherscan): excluded by FR-008.

**Meaning of the amounts (spec refinement)**: these are coins created and destroyed on chain. Tether creates coins in
its treasury before selling them, so a USDT issuance is the day of the mint, not necessarily the day the money arrived;
traders follow exactly these mint and burn events. Recorded in the spec's Assumptions.

## D2. Redemption and net change from issuance and supply

**Decision**: for a coin and a UTC day `d` whose day `d − 1` is also published:

```text
issued(d)   = IssTotNtv(d)
redeemed(d) = max(0, IssTotNtv(d) − (SplyCur(d) − SplyCur(d − 1)))
net(d)      = issued(d) − redeemed(d)
```

The first published day, and a day whose previous day is missing, has no flow (no previous supply to compare with).
A row whose `IssTotNtv` or `SplyCur` is missing, not finite or negative is skipped. One coin is one US dollar (spec
Assumptions), so `IssTotNtv` is used rather than `IssTotUSD` (which multiplies by a market price of about 1).

**Rationale**: the clamp turns rounding noise (the one day of D1) into zero without inventing an issuance;
`net = issued − redeemed` makes the two forms agree on every day, and equals the supply change on all other days.

**Alternatives considered**: `net = SplyCur(d) − SplyCur(d − 1)` (disagrees with the bars on the clamped day);
`IssTotUSD` (off-peg noise of a few basis points with no benefit).

## D3. Repository: `OnChainRepository.fetchStablecoinDays()`

**Decision**: add `Future<StablecoinSeries> fetchStablecoinDays()` to `OnChainRepository`, implemented by
`CoinMetricsRepository` with the pure top-level `parseStablecoinDays(body)` (rows into per-coin day lists) and the pure
`stablecoinFlows(rows)` of D2. Errors are `MarketDataException` as for MVRV.

**Rationale**: the same service, client, paging and error mapping as MVRV; one interface keeps `FinChartApp(onChain:)`
the single way to give on-chain data (tests already pass `FakeOnChainRepository`). The HTTP call stays in the thin
wrapper `CoinMetricsRepository`, already covered by the integration group `onchain`, which gains stablecoin cases (D10).

**Alternatives considered**: a separate `StablecoinRepository` interface (a second constructor argument and fake for
the same service); adding the metrics to the MVRV request (different assets and lifetimes).

## D4. App-wide `StablecoinFeed`

**Decision**: a `ChangeNotifier` owned by `FinChartApp`, next to `MvrvFeed`, from the same `onChain` repository:

- `ensure()`: loads when there is no series, or when a coin lacks yesterday (UTC) and the last attempt is at least one
  hour old (FR-006); concurrent calls share one load.
- `retry()`: loads now.
- `state` → sealed `StablecoinState`: `StablecoinLoading`, `StablecoinReady(series)` (kept while a reload runs or
  fails), `StablecoinFailed(error)` (no earlier series).
- Injectable `now`; without a repository the state stays loading and nothing is requested (as `MvrvFeed`).
- Nothing is stored on the device (spec Assumptions; about 1 MB per run, one request per hour at most while yesterday
  is missing).

**Rationale**: the MVRV feed's behaviour, which the spec asks for (US3), without its catalog and per-asset map: there is
one series for the whole app.

**Alternatives considered**: generalising `MvrvFeed` over a value type (its catalog and per-asset keys do not apply);
storing days on the device (an hourly-bounded 1 MB request is acceptable for a sub-pane the user turns on, as for MVRV).

## D5. Alignment with candles

**Decision**: pure `stablecoinForCandles(candles, interval, series)` → per coin a `List<StablecoinFlow?>` as long as
the candles:

- interval of one day or less: the flow of the candle's UTC day (FR-003), null when that day has no flow;
- weekly: the sum of the flows of the published days in `[start, start + 7 days)`, null when none is published (the
  current week sums the days published so far);
- the empty area right of the newest candle has no candles, so nothing is drawn there.

`stablecoinLatest(series)` gives the latest day on which both coins have a flow (the legend without crosshair, FR-004);
when only one coin has a newer day, the legend still names the common day so both amounts belong to one day.

**Rationale**: flows add up over a week, unlike the MVRV level (spec Assumptions); the daily rule is the MVRV rule.

## D6. Settings: `StablecoinConfig` in `IndicatorSetup`, `ChartPane.stablecoins`

**Decision**: `StablecoinConfig { enabled = false, form = StablecoinForm.issuedRedeemed }` with `StablecoinForm { issuedRedeemed, net }`;
JSON `{"enabled": bool, "form": "issuedRedeemed" | "net"}` under `stablecoins` in the `"v": 1` setup (an unknown form reads as
the default form; a missing `stablecoins` reads as the default config). `ChartPane.stablecoins` is appended after
`mvrv`; stored orders without it get it at the end (existing `parsePaneOrder()` rule). Per symbol, reset and make
default as every indicator (FR-002). Mutator `AppState.setStablecoins(symbol, config)` with the usual rules.

**Rationale**: the project convention for a sub-pane indicator (CLAUDE.md "Passing state" / "Wiring indicators"); the
owner's answer keeps the per-symbol model even though the data is market-wide (spec US2).

**Alternatives considered**: an app-wide switch like the moon phases (023): rejected by the spec, the sub-pane takes
height and its position belongs to each chart's pane order.

## D7. Painting: stacked bars per candle, coins by colour

**Decision**: `StablecoinPane` (a new `SubPane`) holds the two aligned lists, the form, the status, the latest day and
the retry callback. Per candle with a value:

- issued / redeemed form: issuance stacked upward from the zero line (USDT at the bottom, USDC on top), redemption stacked downward
  (USDT nearest to zero, USDC below);
- net form: each coin's net as a bar, positive values stacked upward and negative ones downward in the same coin order;
- bar width `f.barW`, as the volume bars, so the bars stay visible at every zoom; a zero line;
- colours from `IndicatorConfig.palette`: USDT `0xFF4CAF50` (green), USDC `0xFF2196F3` (blue); hues far apart, and
  neither is the candle bull `0xFF26A69A` or bear `0xFFEF5350` (direction is told by the side of the zero line, not by
  colour); the legend uses the same colours (FR-001);
- axis: from `min(0, lowest stacked bottom)` to `max(0, highest stacked top)` of the visible candles with the 8 %
  padding of the other sub-panes, labels in the short volume form (`formatVolume()` / `formatSignedVolume()`).

**Rationale**: side-by-side half-width bars disappear below one pixel at 1 000 candles; stacking keeps both coins and
the total readable at every zoom and keeps one draw call per coin and direction.

**Alternatives considered**: side-by-side bars (unreadable when zoomed out); lines (flows are discrete days, and the
weekly sums would look like levels); one combined bar (rejected by the owner).

## D8. Legend, texts and attribution

**Decision**: the legend reads `<stablecoinTitle> <day> USDT +1.20B / −350M  USDC +3.00B / −2.50B` in the issued / redeemed form and
`… USDT +850M  USDC +500M` in the net form, each coin's part in its colour:

- with the crosshair: the candle's UTC day (`formatUtcDate()`), or `week of <Monday>` on weekly candles, and its flows;
- without: the latest common published day (D5) with the word "latest";
- intraday intervals add "daily" to the day (spec US1 scenario 5);
- loading / unavailable with retry (`stablecoin-retry`, the second legend that takes taps, as `mvrv-retry`);
- the source is credited in the legend as `Coin Metrics` (FR-008), shown as is like other source names.

New `AppStrings` members (both languages): `stablecoinTitle` (switch and pane name), `stablecoinHint`,
`stablecoinFormFlows`, `stablecoinFormNet`, `stablecoinLoading`, `stablecoinUnavailable`, `stablecoinDay(date)`,
`stablecoinWeek(date)`, `stablecoinDaily(date)`, `stablecoinLatest(date)`, `paneName(ChartPane.stablecoins)`. Coin
symbols, amounts and the source name are not translated.

**MVRV Z credit (FR-008a, owner's decision of 2026-12-07)**: the MVRV Z legend (012) did not credit Coin Metrics. It
gains the same `Coin Metrics` text (`mvrv-legend-source`) after its value or status in every state; the source name is
one concrete getter `AppStrings.onChainSource` (`Coin Metrics`, defined once in the abstract class, not translated) so
both legends read the same and no widget holds a string literal.

## D9. Tests and fixtures

**Decision**:

- `test/data/fixtures/coin_metrics_stablecoins.json`: the rows of both coins from 2026-08-01 to 2026-12-06 (128 days
  each, so every day from 2026-08-02 has its previous day; the USDT batches of 2026-08-10 and 2026-08-21 inside), cut from the recorded answer; SC-001 compares the parsed flows on every
  day with values computed in the test by the D2 formulas from the raw strings, plus three days checked by hand.
- Pure unit tests: `parseStablecoinDays()` (order, interleaved assets, bad rows, unknown assets), `stablecoinFlows()`
  (first day, gaps, clamp, net), `stablecoinForCandles()` (15m / 1h / 4h / 1d / 1w, partial week, missing days),
  `stablecoinLatest()`, the axis range, `StablecoinConfig` JSON and `IndicatorSetup` round trips, `parsePaneOrder()`
  with the new pane.
- `StablecoinFeed` tests with `FakeOnChainRepository` (gates, errors, hourly refetch on the injectable clock, retry,
  dispose).
- Widget tests: the switch and form in the sheet (both languages), the pane order, the legend (crosshair, latest,
  weekly, daily note, loading, unavailable and retry), US2 persistence, every market; painter tests with
  `TestRecordingCanvas` for the stacking and colours.
- `test/widget/stablecoin_perf_test.dart`: SC-003 (≤ 1 ms per paint on 1 000 daily and weekly candles); SC-004: the
  candles show while the fake's gate holds the stablecoin load or it fails.

## D10. Integration coverage of the wrapper

**Decision**: the `onchain` group (Android emulator and headless Chrome) gains:

- the real stablecoin history: both coins at least 2 500 days, ascending, yesterday or the day before present, every
  flow of the last 30 days with issued and redeemed ≥ 0 and below 100 B;
- a negative control: a real answer with `SplyCur` removed from every row yields no flows.

The manifest entry `CoinMetricsRepository HTTP` stays the covered wrapper; no new wrapper.

## D11. Dependencies

No new package: `http`, `material_ui` and the existing formatting cover everything (Constitution IV).
