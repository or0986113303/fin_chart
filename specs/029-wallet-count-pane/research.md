# Research: Holder Supply Sub-pane ("wallet chart", BTC, ETH)

**Feature**: `029-wallet-count-pane` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

The spec leaves one question to research: a keyless source for each coin and classification (Assumptions). The
decisions below settle it and the design questions that follow from it. Requests to the source were counted: the
research used 5 of the day's 15 (one in the earlier hour by another session of the same address).

## D1. Source: BGeometrics (bitcoin-data.com), the free plan without a token

- **Decision**: every series comes from `https://api.bitcoin-data.com/v1/...` without a token:

  | Series | Endpoint | Answer (one object per UTC day, ascending) | Freshness |
  | --- | --- | --- | --- |
  | BTC by holding time | `hodl-waves-supply` | `d` (`yyyy-MM-dd`), `unixTs`, 13 bands as decimal strings in BTC: `age_0d_1d`, `age_1d_1w`, `age_1w_1m`, `age_1m_3m`, `age_3m_6m`, `age_6m_1y`, `age_1y_2y`, `age_2y_3y`, `age_3y_4y`, `age_4y_5y`, `age_5y_7y`, `age_7y_10y`, `age_10y` | yesterday (recorded `/last` on 2026-12-09: `d` 2026-12-08) |
  | BTC by balance | `coins-addr-1-BTC`, `coins-addr-10-1-BTC`, `coins-addr-100-10-BTC`, `coins-addr-1K-100-BTC`, `coins-addr-10K-1K-BTC`, `coins-addr-10K-BTC` | `d`, `unixTs`, one value field per endpoint (recorded: `coinsAddr1btc` = `"1403645.925247150000"`, BTC held by addresses under 1 BTC); the other field names are read as "the one field that is not `d` / `unixTs`" | yesterday |
  | ETH by holding time | `eth-active-1y` and `eth-supply` | `d`, `unixTs` (a number here), `ethActive1y` (recorded `0.5966706089368703`: the share of the supply last active more than one year ago, the chart "Supply Last Active 1y+"), `ethSupply` (recorded `122063617.8159594` ETH); plus `"delayed": true` and a message on recent days | 7 days late on the free plan ("Real-time data (last 7 days) requires an active subscription") |

  Limits per address: 10 requests per hour, 15 per day (`X-RateLimit-*` headers; 429 above). History on the free plan:
  the last four years. `Access-Control-Allow-Origin: *`, so the web build can call it. `?startday=yyyy-MM-dd` returns only
  that day onward; `/last` the newest row. Attribution is required by the free terms (021 research).
  Recorded for T001 on 2026-12-10 (`?startday=2026-10-11`, 9 requests, 6 of the day left): every BTC series 59 days up
  to 2026-12-08; both ETH series 54 days up to 2026-12-03, with no `"delayed"` rows (with `startday` the free plan
  leaves the last 7 days out instead), so the parser accepts `delayed` but never needs it. Value fields of the balance
  series: `coinsAddr1btc`, `coinsAddr10to1btc`, `coinsAddr100to10btc`, `coinsAddr1Kto100btc`, `coinsAddr10Kto1Kbtc`,
  `coinsAddr10Kbtc`; `unixTs` is a string in the BTC series and a number in the ETH series.
- **Rationale**: the only keyless source found with the right series (owner rule from 021: keyless only, even with low
  limits and a shorter history). Coin Metrics Community (already used for MVRV Z and stablecoins) was checked again on
  2026-12-09: for `btc` and `eth` it has `SplyCur` and `AdrBalCnt` but no active-supply (`SplyAct*`) or
  supply-by-balance (`SplyAdrBal*`) metrics.
- **Alternatives considered**: Glassnode, CryptoQuant, Bitquery, Santiment, NewHedge, CoinGlass (keys or paid plans);
  Blockchair (current statistics only, a key for regular use); Hodlometer (keyless, but a composite index with no holder
  supply); Etherscan / Ethplorer (keys, per-address data only); computing from a public node (far beyond an app).

## D2. The two holding-time groups

- **Decision**: BTC: more than one year = the sum of `age_1y_2y` … `age_10y`; less than one year = the sum of
  `age_0d_1d` … `age_6m_1y`. ETH: more than one year = `ethActive1y × ethSupply`; less than one year = `ethSupply − that`,
  for each day both series have.
- **Rationale**: the owner's split at one year (spec Clarifications) falls exactly on a band edge of the BTC answer, and
  ETH's series is defined at one year.
- **Alternatives considered**: `long-term-hodler-supply-btc` / `short-term-hodler-supply-btc` (the common 155-day
  definition, not one year).

## D3. The five balance groups (BTC)

- **Decision**: BTC under 1 = `coins-addr-1-BTC`; 1-10 = `coins-addr-10-1-BTC`; 10-100 = `coins-addr-100-10-BTC`;
  100-1 000 = `coins-addr-1K-100-BTC`; 1 000 and more = `coins-addr-10K-1K-BTC` + `coins-addr-10K-BTC`, for each day
  all six have.
- **Rationale**: the owner's bands (spec Clarifications) are unions of the source's bands.

## D4. ETH by balance: no keyless source (owner: BTC only)

- **Decision** (owner's answer, 2026-12-09): the holding-amount form is offered for BTC only; on an ETH chart the form choice shows the
  amount option disabled with a note that it is available for BTC only. The holding-time form works for both coins.
- **Implementation note** (T020, T021): a setup copied to ETH by "make default" from a BTC chart can hold the balance
  form; the ETH chart then shows the holding time and the sheet shows it selected, the stored form unchanged.
- **Rationale**: BGeometrics has no ETH balance series (its OpenAPI document lists 826 paths; the `eth-*` ones cover
  supply, activity, staking, valuation, fees, never balance bands), and no other keyless source was found (D1).
- **Alternatives considered**: leaving ETH's amount form "unavailable" permanently (looks like an outage); dropping the
  amount form for both coins (loses the BTC part that works). The owner chose this at the design
  confirmation.

## D5. Requests: lazy, incremental, stored on the device, within a budget

- **Decision**: a series is requested only when a chart shows its form for its coin. The days are stored on the device
  (`holders.<coin>.<form>`, the derived group values only) and refreshed with `?startday=` from the newest stored day
  minus 7 days, at most once an hour (the last try per series stored in `holdersAttempts`, so a restart keeps the
  hour; added after the post-implementation `/speckit-analyze`, I2) and only while the newest day is older than expected (yesterday for BTC, eight days
  ago for ETH). An app-side budget of 6 requests an hour and 12 a day (stored timestamps) stays under the source's 10 /
  15, leaving room for the owner's other use; a 429 or an empty budget is a failure ("unavailable", retry later).
  A first load costs 1 request (BTC by time), 6 (BTC by balance) or 2 (ETH by time); later days cost the same per day.
- **Rationale**: SC-005 and FR-009; unlike Coin Metrics, the daily cap is low enough that reloading four years on every
  start would exhaust it in a few starts.
- **Alternatives considered**: keeping values for the run only, as MVRV Z does (every start costs up to 9 requests);
  one request per day without `startday` (640 KB for BTC by time each time).

## D6. One sub-pane kind, two forms, lines on one axis

- **Decision**: a new `ChartPane.holders` and `HoldersPane` with `HolderSupplyConfig` (enabled, form `holdingTime` /
  `holdingAmount`) in `IndicatorSetup`, as `StablecoinConfig` (024). One line per group on one shared linear axis
  fitted to the visible values (with 8 % padding, not including zero), lines broken at days without values.
- **Rationale**: the recorded values are of the same order (BTC by time 14.2 M against 5.7 M; by balance 1.4 M to
  about 4.5 M), so one axis keeps every line readable and comparable; a form switch is the 024 pattern. The new kind
  takes part in the pane order and the pane heights (028) automatically.
- **Alternatives considered**: stacked areas (hide the small changes the user watches); one axis per line (not
  comparable); a logarithmic axis (unnecessary at these ratios).

## D7. Alignment with candles

- **Decision**: pure `holderSupplyForCandles(days, candles, interval)`: up to daily candles, the candle's UTC day; weekly
  candles, the last published day of the candle's seven days; a candle without a day gets null. The latest day for the
  legend is the newest day of the series.
- **Rationale**: holdings are levels (spec US1 s4); the same rules as `mvrvForCandles()` (012) for days.

## D8. Which coin a chart is

- **Decision**: `mvrvAssetOf(key)` (the listing's coin in lower case, 018) equal to `btc` or `eth`; any market and kind.
- **Rationale**: spec Edge Cases; WBTC or stETH are other coins.

## D9. Integration test

- **Decision**: the new repository is a thin wrapper around HTTP; its integration group `holders` runs on the web only
  (021 owner decision) with one request per run: `BGeometricsRepository.fetchDays()` for BTC by holding time from seven
  days back (`hodl-waves-supply?startday=`), so the wrapper's own HTTP path runs, parsed and checked (13 bands, a day in
  the last week), plus a negative control on that answer's body, kept by a recording client (a band removed fails
  parsing). Changed during T022 from `/last`, which would have bypassed the wrapper. Unit tests run on answers
  recorded once into `test/data/fixtures/` (a full `hodl-waves-supply`, the six `coins-addr` series and the two ETH
  series, recorded during implementation within the daily budget).
- **Quota**: every run of `scripts/check.sh` (each phase, each commit) spends one request of the day's 15 through this
  group, so a busy day can run out. A 429 is not skipped or turned into a pass: the case fails with a message naming
  "quota exhausted", the remaining count and the reset time from the `X-RateLimit-*` headers, so the cause is plain
  and the check is run again after the reset. The fixtures of T001 are recorded first thing on a day (9 requests) or
  on a day of their own.
- **Rationale**: Constitution II and III; the daily cap rules out more requests per check run.
