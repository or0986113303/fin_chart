# Feature Specification: MVRV Z-Score Sub-Pane

**Feature Branch**: `012-mvrv-zscore`

**Created**: 2026-11-26

**Status**: Draft

**Input**: User description: "MVRV, ref: https://www.coinglass.com/zh-TW/pro/i/bitcoin-mvrv-zscore"

Decisions taken with the owner before writing (2026-11-26): the indicator is a chart sub-pane like RSI and MACD (not a
separate page); every symbol whose asset has the on-chain data is supported (not only BTC); it is shown on every
interval.

## Background

MVRV compares an asset's market value (price × circulating supply) with its realized value (each coin valued at the
price when it last moved on chain). The MVRV Z-Score expresses the gap between the two in standard deviations of the
market value over the asset's whole history:

`Z = (market value − realized value) / standard deviation of market value (all days up to that day)`

High values (historically above about 7 for Bitcoin) have marked cycle tops, values below 0 cycle bottoms. The values
are on-chain, published once per day, and not available from the exchange that supplies candles and prices.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See the MVRV Z-Score of BTC under the daily chart (Priority: P1)

The owner opens BTCUSDT on the daily interval, opens the indicator settings and turns on "MVRV Z". A sub-pane appears
under the candles with the Z-Score line aligned to the candles by day, a shaded upper zone (overvalued) and lower zone
(undervalued), axis labels and a legend with the value of the candle in view or under the crosshair. The setting
belongs to the symbol like the other indicators and is kept after a restart.

**Why this priority**: this is the indicator the owner asked for, on the asset and interval it is made for; everything
else extends it.

**Independent Test**: on BTCUSDT 1d turn on MVRV Z: the sub-pane shows a line whose value for a chosen day equals the
published value for that day (within rounding); long-press a candle: the legend shows that day's Z-Score; restart: the
sub-pane is still on for BTCUSDT and off for ETHUSDT unless turned on there.

**Acceptance Scenarios**:

1. **Given** BTCUSDT on 1d with MVRV Z off, **When** the owner turns it on in the indicator settings, **Then** a sub-pane
   with the Z-Score line, the two zones and the right-hand axis appears in the pane order, and the legend shows
   "MVRV Z" with the value of the newest candle in view.
2. **Given** the sub-pane is shown, **When** the owner long-presses a candle, **Then** the legend shows the Z-Score of
   that candle's day; **When** the owner pans or zooms, **Then** the line stays aligned with the candles.
3. **Given** the sub-pane is shown, **When** the owner moves it up or down in the pane order or turns it off, **Then**
   the chart changes as for the other sub-panes, and the choice is kept for the symbol after a restart.
4. **Given** the newest candle's day has no published value yet (on-chain values arrive after the day ends), **Then**
   the line ends at the last published day and the legend shows "—" for later candles.
5. **Given** the on-chain values cannot be loaded (network or service error), **Then** the sub-pane shows that the
   values are unavailable and offers a retry; the candles, other indicators and live updates keep working.

---

### User Story 2 - The same values on every interval (Priority: P2)

The owner switches between 15m, 1h, 4h, 1d and 1w with MVRV Z on. On intervals shorter than a day each candle shows the
value of its UTC day, so the line is a series of steps; on the weekly interval each candle shows the value of the last
day of its week that has one.

**Why this priority**: the indicator is daily, but the owner reads it next to the interval being traded; without this
the sub-pane would be empty or misleading on most intervals.

**Independent Test**: on BTCUSDT pick a day D; on 1h every candle of D shows D's value in the legend; on 1d the candle of
D shows the same value; on 1w the candle of D's week shows the value of the last published day of that week.

**Acceptance Scenarios**:

1. **Given** MVRV Z on for BTCUSDT, **When** the owner switches to 1h, **Then** the 24 candles of one UTC day share that
   day's value and the line changes only at 00:00 UTC.
2. **Given** MVRV Z on, **When** the owner switches to 1w, **Then** each weekly candle shows the value of the last day of
   its week with a published value.
3. **Given** a live interval shorter than a day, **When** a new UTC day begins, **Then** the new candles show "—" until
   that day's value is published and loaded, and the earlier candles keep their values.

---

### User Story 3 - Other assets with on-chain data (Priority: P3)

The owner opens another symbol, for example ETHUSDT. If the on-chain data covers the symbol's asset, MVRV Z can be
turned on exactly as for BTC. If it does not (for example a pair whose asset has no on-chain series), the switch is shown
disabled with a short reason, so the owner knows why it is missing.

**Why this priority**: useful beyond Bitcoin, but most readers of MVRV look at BTC first.

**Independent Test**: on ETHUSDT turn on MVRV Z: values appear for ETH; on a symbol whose asset has no data the switch is
disabled and says the indicator is not available for that asset.

**Acceptance Scenarios**:

1. **Given** a symbol whose base asset has on-chain MVRV data, **When** the owner turns MVRV Z on, **Then** the sub-pane
   shows that asset's values (BTC's are never shown for another asset) with the zero line and the lower zone, and
   without the upper zone, which is drawn for BTC only.
2. **Given** a symbol whose base asset has no MVRV data, **When** the owner opens the indicator settings, **Then** the
   MVRV Z switch is disabled with a reason, and no request for that asset's values is made.
3. **Given** "Make default" with MVRV Z on, **When** the owner opens a symbol without data for the first time, **Then**
   the copied setting stays on but nothing is drawn and the settings show why (turning it on again elsewhere still
   works).

---

### Edge Cases

- History shorter than the chart: candles before the first published day show "—"; the line starts at the first day.
- A gap in the published values (a missing day): candles of that day show "—"; the line is broken over the gap.
- Candles after the latest published day (today, and usually yesterday until the source publishes it): the line ends at
  the latest published day and nothing is estimated, but the legend of such a candle shows the latest published value
  with its UTC date (FR-011). On short intervals (for example 15m, where 120 candles cover 30 hours) the whole visible
  range can lie after it, so without this the sub-pane would look broken (owner report, 2026-11-27).
- The market value never varied (one published day, or a constant series): the standard deviation is zero; the Z-Score
  of those days is not defined and shows "—".
- Values far outside the zones (for example 10 or −1): the axis widens to include them; the zones keep their fixed
  levels. When the visible values stay far below 7 (BTC), the upper zone is out of view rather than forcing the axis up
  to 7.
- Symbols quoted in another currency than USD stablecoins (for example ETHBTC): the base asset (ETH) decides support;
  the Z-Score does not depend on the quote currency.
- The app is hidden or offline when the day changes: on return the values are fetched again as for the other data,
  without duplicating or losing days.
- The language changes: labels follow the language; numbers are not translated.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The indicator settings MUST offer an "MVRV Z" switch per symbol, stored with the symbol's other indicator
  settings, included in "Reset this chart" and "Make default", and off by default.
- **FR-002**: When on, the chart MUST show an MVRV Z-Score sub-pane in the symbol's pane order (new sub-panes are
  appended after the existing ones in previously saved orders), movable like the other sub-panes.
- **FR-003**: The Z-Score of a day MUST be `(market value − realized value) / σ`, where σ is the population standard
  deviation of the asset's daily market value over every published day up to and including that day.
- **FR-004**: Each candle MUST show the value of a day: the candle's own UTC day for intervals of one day or less, the
  last published day within the candle's week for the weekly interval; candles without such a day show "—" and break
  the line.
- **FR-005**: The sub-pane MUST draw a zero line and shade a lower zone from 0 downward for every asset (below 0 the
  market value is under the realized value, a meaning that follows from the formula); it MUST shade an upper zone from
  7 upward for BTC only (an empirical Bitcoin level that has no basis for other assets, which get no upper zone). It
  MUST show axis labels for its range (always including 0 and the line's visible extremes), and its legend MUST show
  "MVRV Z" and the value of the candle in view or under the crosshair with two decimals.
- **FR-006**: Support MUST be decided by the symbol's base asset: every base asset with published MVRV data is
  supported; for others the switch MUST be disabled with a reason and no request made.
- **FR-007**: On-chain values MUST be loaded only for symbols whose MVRV Z is on, shared by every chart of the same
  asset while the app runs; they are loaded again only when the previous UTC day's value is still missing and the last
  load is at least one hour old, or on a retry (values are published some time after their day ends). Loading MUST NOT
  block the candles or delay their display.
- **FR-008**: When the values cannot be loaded, the sub-pane MUST say so and offer a retry; the rest of the chart MUST
  keep working.
- **FR-009**: The values MUST be the asset's published daily values (no estimate for the current, unfinished day).
- **FR-011**: When the legend's candle has no value and starts after the latest published day, the legend MUST show
  the latest published value (2 decimals) and its UTC date after the "—"; nothing is drawn for that candle (FR-009).
- **FR-010**: Every new user-visible text (switch label, reason, unavailable message, retry) MUST exist in Traditional
  Chinese and English; "MVRV Z" and numbers are not translated.

### Key Entities *(include if feature involves data)*

- **MVRV day**: an asset, a UTC day, the market value and the realized value (or the MVRV ratio from which it follows).
- **MVRV Z-Score series**: per asset, the Z-Score of each published day, derived from all MVRV days up to it.
- **MVRV Z setting**: part of a symbol's indicator setup: on or off.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The owner turns on MVRV Z for BTCUSDT in at most three taps from the chart (settings, switch, close).
- **SC-002**: For at least five sampled days across BTC's history the shown Z-Score matches a reference computation of
  the formula on the same published data to two decimals.
- **SC-003**: With MVRV Z on, the candles appear as quickly as with it off (the chart never waits for on-chain values);
  the sub-pane fills within 5 seconds on a normal connection.
- **SC-004**: Turning on MVRV Z adds no more than 2 ms per chart paint, as for the other sub-panes.
- **SC-005**: An on-chain service failure never hides or freezes the candles, other indicators or live updates.

## Assumptions

- A free on-chain data source without an account key provides daily market value and MVRV (or realized value) per
  asset for the whole history; the exact source and its limits are chosen in planning. A paid key is out of scope.
- Zone levels (owner's choice, 2026-11-26): 0 for every asset, because it follows from the formula (market value below
  realized value); 7 for BTC only, because it is an empirical level from Bitcoin's earlier cycles (and recent cycle
  tops have stayed lower), with no basis for other assets. Adjustable levels are out of scope.
- The Z-Score is drawn on a linear axis; the price chart is unchanged (no log scale is added by this feature).
- Values are daily and UTC like the existing change since 00:00 UTC; no intraday estimate is made.
- Values are kept in memory while the app runs; keeping them across restarts is a planning decision (not a user
  requirement).
- Alerts on the MVRV Z-Score are out of scope (alerts stay on lines).
- The base asset of a symbol is the symbol without its quote currency, as listed by the exchange.
