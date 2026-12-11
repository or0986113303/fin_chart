# Feature Specification: Holder Supply Sub-pane ("wallet chart", BTC, ETH)

**Feature Branch**: `029-wallet-count-pane`

**Created**: 2026-12-09

**Status**: Implemented

**Input**: User description: "Wallet count chart, BTC and ETH" (in Traditional Chinese in the request). The second half
of the request of 2026-12-09 whose first half shipped as 028: "a wallet count chart, for now BTC and ETH only (a
sub-pane; classified by holding time and by holding amount)". Owner's decision of 2026-12-09: the holding-time
classification has only two groups, held for more than one year and held for less than one year.

## Clarifications

### Session 2026-12-09

- Q: What is counted, wallets or coins? → A: The coins held by each group (in BTC or ETH), not the number of wallets.
- Q: Which holding-amount groups? → A: Five groups by wallet balance in coins: BTC < 1, 1-10, 10-100, 100-1 000,
  ≥ 1 000; ETH < 10, 10-100, 100-1 000, 1 000-10 000, ≥ 10 000.
- Q (after research: no keyless source has ETH by balance): What about ETH's holding-amount form? → A: Offer the
  holding-amount form for BTC only; on ETH charts it is disabled with a note.
- Q (after research: the free source gives ETH a week late): Is that acceptable? → A: Yes; the legend names the latest
  published day.
- (Earlier the same day) Q: Which holding-time groups? → A: Two: held more than one year, held less than one year.

## Background

On-chain traders watch how much of a coin its holders keep and how they behave. Two classifications are common: by
holding time (long-term holders, who have not moved their coins for over a year, against short-term holders, who
moved them within the year) and by holding amount (small holders against large holders, the "whales"). A rising number
of long-term holders is read as conviction, a rising number of large holders as accumulation. Today the user has to
look these numbers up elsewhere and match the days to the candles by eye. The chart should show them in a sub-pane
under the candles, day by day, like the MVRV Z-Score sub-pane (012).

The values belong to the coin, not to a market: the BTC values appear under every BTC chart (BTCUSDT on Binance,
BTC-USD on Coinbase, BTC perpetuals), the ETH values under every ETH chart.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See holders by holding time under a BTC or ETH chart (Priority: P1)

A user opens a BTC or ETH chart, turns on the wallet sub-pane and sees, for every UTC day in view, the amount of coins
held by each of the two holding-time groups (owner's answer: coins held, not the number of wallets): coins that have
not moved for more than one year and coins that moved within the last year, as two lines in their own colours, with a
legend giving both amounts of the day in coins (BTC or ETH, in the short form used for volumes, for example `14.2M`).

**Why this priority**: the holding-time split is the classification the owner made concrete; it alone already answers
"are long-term holders growing?".

**Independent Test**: open a daily BTC chart covering a known week and turn the sub-pane on; each day shows the values
the data source published for that day.

**Acceptance Scenarios**:

1. **Given** a daily BTC or ETH chart with the sub-pane on, **When** it shows days that have published values,
   **Then** each candle has its day's values of both groups in the sub-pane, aligned under the candle.
2. **Given** the sub-pane on, **When** the user pans, zooms or a live update arrives, **Then** the lines move with the
   candles; the scale fits the values in view.
3. **Given** the crosshair on a candle, **Then** the legend names that candle's day and both values; without the
   crosshair it names the latest published day and its values.
4. **Given** a weekly chart, **Then** each candle shows the values of the last published day of its week (holdings are
   levels, not flows, so they are not summed).
5. **Given** a chart of 15m, 1h or 4h candles, **Then** each candle shows the values of the UTC day it falls in, and the
   legend says the values are daily.
6. **Given** the sub-pane off (the default), **Then** the chart looks exactly as today.

---

### User Story 2 - See holders by holding amount (Priority: P2)

The user switches the sub-pane from holding time to holding amount and sees the coins held by wallets of each balance
group (owner's answer: five groups by balance in coins): BTC under 1, 1-10, 10-100, 100-1 000, 1 000 and more; ETH under
10, 10-100, 100-1 000, 1 000-10 000, 10 000 and more. Each group is its own line and colour, and the legend gives every
group's amount of the day. No keyless source publishes ETH by balance, so this form is offered for BTC only for now
(owner's answer); the ETH bands above are kept for when a source exists.

**Why this priority**: the second classification of the request; it reuses the sub-pane, the alignment and the
loading of User Story 1.

**Independent Test**: switch the form on a daily chart; each day shows the published values of every amount group.

**Acceptance Scenarios**:

1. **Given** the sub-pane on, **When** the user switches between holding time and holding amount in the indicator
   sheet, **Then** the sub-pane redraws at once in the chosen form, and the choice is kept with the symbol's settings.
2. **Given** the amount form, **Then** every group has its own colour, the same in the lines and the legend, and the
   alignment rules of User Story 1 (days, weeks, intraday) apply.
3. **Given** an ETH chart, **Then** the holding-amount choice is disabled with a note that it is available for BTC only;
   the holding-time form works.

---

### User Story 3 - Turn the sub-pane on and off and place it (Priority: P2)

The sub-pane is switched on and off per symbol in the indicator sheet and takes its place in the pane order, like the
other sub-panes; it can be resized like them (028).

**Acceptance Scenarios**:

1. **Given** a BTC or ETH chart, **When** the user turns the wallet switch on, **Then** the sub-pane appears in its place
   in the pane order and the choice is kept for that symbol across restarts; "Reset this chart" and "Make default"
   treat it like the other indicators.
2. **Given** a chart of any other coin, **Then** the switch is shown disabled with a note that only BTC and ETH are
   supported, as the MVRV Z switch does for unsupported coins.
3. **Given** the pane order editor, **Then** the wallet sub-pane can be moved like the others.

---

### User Story 4 - Loading, failures and the source (Priority: P3)

The values come from a public on-chain data service. While they load, the candles are already shown and the sub-pane
says it is loading; a failure leaves the candles untouched and offers a retry in the sub-pane's legend; the legend
credits the data source.

**Acceptance Scenarios**:

1. **Given** the sub-pane on, **When** the values are not loaded yet, **Then** the chart shows the candles at once and
   the sub-pane shows a loading note.
2. **Given** the service fails, **Then** the sub-pane says the values are unavailable and offers a retry; a retry that
   succeeds shows the values.
3. **Given** two BTC charts opened one after the other, **Then** the values are requested at most once per run (not
   at all when the stored days are current), never once per chart.
4. **Given** the sub-pane shown, **Then** its legend names the data source.

---

### Edge Cases

- A day the source has not published yet (usually the newest one or two days): the candle has no value; the legend
  without the crosshair names the latest published day.
- Candles before the source's history begins: no values, no line drawn there.
- A gap in the source's days: the lines are broken over the gap, not joined across it.
- A symbol whose base coin is BTC or ETH on any market (Binance, Bybit, Hyperliquid, Coinbase, spot or perpetual) uses
  the coin's values; wrapped or staked variants (WBTC, stETH) are not BTC or ETH.
- The service limits requests: the app stores the loaded days on the device and asks no more often than the service
  allows (FR-009, research D5).
- The values of one classification are available and the other's are not (one source per classification): the
  available form works; the other shows "unavailable" with a retry.
- Groups holding very different amounts (for example the coins in wallets under 1 BTC against those in wallets of
  1 000 BTC and more, or long-term against short-term holders): every line stays readable on one shared linear axis fitted to the visible values (research D6: the
  recorded values are of the same order).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Charts of BTC and ETH (any market, any interval) MUST offer a wallet sub-pane, off by default, switched per
  symbol in the indicator sheet.
- **FR-002**: The sub-pane MUST show, per UTC day, the values of the two holding-time groups: held more than one year and
  held less than one year (owner's decision).
- **FR-003**: The sub-pane MUST offer a second form showing the values split by holding amount groups (User Story 2);
  the form is chosen per symbol and kept. It is available for BTC only; on ETH charts it is disabled with a note
  (owner's answer).
- **FR-004**: Values MUST be aligned with the candles: the candle's UTC day up to daily candles, the last published day of
  the week for weekly candles; days without a published value show none.
- **FR-005**: The legend MUST give the values of the crosshair's day, or of the latest published day without the
  crosshair, name the day, say "daily" on intraday charts, and credit the data source.
- **FR-006**: The sub-pane MUST take part in the pane order, "Reset this chart", "Make default" and the pane heights
  (028) like the other sub-panes.
- **FR-007**: For symbols of other coins the switch MUST be disabled with a note naming the supported coins.
- **FR-008**: Loading MUST never delay the candles; a failure MUST show "unavailable" with a retry and leave the rest of
  the chart unchanged.
- **FR-009**: The values MUST come from a public service that needs no key or account, and the app MUST stay within its
  published request limits: values already kept on the device are used first; a coin and classification is
  requested again only when its newest day is older than the source publishes, at most once an hour (also across
  restarts), and within an app-wide request budget below the source's limits.
- **FR-010**: All new texts MUST be available in Traditional Chinese and English.
- **FR-011**: Painting the sub-pane MUST stay smooth (see SC-003).

### Key Entities

- **Holder day**: one coin, one UTC day, the value of each group of one classification.
- **Holding-time groups**: held more than one year, held less than one year.
- **Holding-amount groups**: the bands of User Story 2.
- **Wallet settings** (per symbol): on / off and the form (holding time or holding amount), part of the symbol's
  indicator setup.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On a daily chart, every candle with a published day shows exactly that day's values as published by the
  source (checked against recorded answers of the source).
- **SC-002**: A user turns the sub-pane on in two taps from an open BTC or ETH chart.
- **SC-003**: The sub-pane adds at most 1 ms per paint on 1 000 daily or weekly candles, as the other on-chain sub-panes
  do.
- **SC-004**: With the sub-pane off, every chart is painted exactly as before this feature.
- **SC-005**: Opening several BTC and ETH charts in one run loads each coin and classification at most once (one
  request per source series of that load, plus retries); a restart makes no request while the stored days are current, and none within an hour of the last try
  of that series otherwise (the time of the last try is stored too).

## Assumptions

- "BTC" and "ETH" mean the base coin of the listing (as MVRV Z uses it, 012); other coins are out of scope for now.
- Holding time is the time since the coins (or the wallet's coins) last moved, as on-chain services define long-term
  and short-term holders; the split is at one year (owner's decision), not at the 155 days or 6 months some services
  use.
- Values are daily and published by the source about a day late, as with MVRV Z.
- A keyless source exists for each classification and coin; if research finds none for one of them (for example ETH by
  holding time), the plan names the gap and the owner decides before implementation.
- Unlike MVRV Z and the stablecoin flows, the values are stored on the device, because the source's request limits
  would be exhausted by a few app starts (research D5).
- Out of scope: other coins, other groupings, alerts on these values, a separate page for holder statistics.
