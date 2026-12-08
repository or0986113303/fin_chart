# Feature Specification: Daily Stablecoin Issuance and Redemption

**Feature Branch**: `024-stablecoin-supply-flows`

**Created**: 2026-12-07

**Status**: Implemented

**Input**: User description: "Daily USDT / USDC issuance and redemption" (in Traditional Chinese in the request). The
last of four requests given together on 2026-12-07, there worded as "the daily USDT and USDC issued and redeemed
amounts (sub-pane)"; the others shipped as 022 (vertical movement of the price pane) and 023 (moon phase marks), and
vertical date lines remain open.

## Background

New USDT and USDC are issued when money enters the crypto market through their issuers and are redeemed (destroyed)
when money leaves it. Traders read the daily amounts as a sign of buying power arriving or leaving: large issuance is
often taken as fresh money waiting to buy, large redemption as money withdrawn. Today the user has to look these
amounts up elsewhere and match the days to the candles by eye. The chart should show them in a sub-pane under the
candles, day by day, like the other sub-pane indicators.

The amounts concern the whole crypto market, not the symbol on screen: the same values appear under every chart.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See daily issuance and redemption under the chart (Priority: P1)

A user opens a chart, turns on the stablecoin sub-pane, and sees for every UTC day in view how much USDT and USDC was
issued and redeemed that day: by default issuance as bars upward and redemption as bars downward from a zero line;
the user can switch the sub-pane to the net change instead (issued minus redeemed, one bar per coin and day, upward
when positive). USDT and USDC are shown separately, each in its own colour, in the same sub-pane, and the legend gives
the amounts of both. Amounts are in US dollars (one coin counts as one dollar), shown in the short form used for
volumes (for example `1.2B`, `350M`).

**Why this priority**: it is the request itself; the rest refines it.

**Independent Test**: open a daily chart covering a known week and turn the sub-pane on; each day shows the amounts
published by the data source for that day, within its rounding, and a day without issuance or redemption shows none.

**Acceptance Scenarios**:

1. **Given** a daily chart with the sub-pane on, **When** it shows days that have published amounts, **Then** each
   candle has its day's amounts in the sub-pane, aligned under the candle.
2. **Given** the sub-pane on, **When** the user pans, zooms or a live update arrives, **Then** the amounts move with
   the candles; the sub-pane's scale fits the amounts in view, as the volume sub-pane does today.
3. **Given** the crosshair on a candle, **Then** the sub-pane's legend names that candle's day and its amounts; without
   the crosshair it names the latest day published for both coins and its amounts.
4. **Given** a weekly chart, **Then** each candle shows the sum of the amounts of its seven days.
5. **Given** a chart of 15m, 1h or 4h candles, **Then** each candle shows the amounts of the UTC day it falls in, and the
   legend says the values are daily.
6. **Given** the sub-pane off (the default), **Then** the chart looks exactly as today.
7. **Given** the sub-pane on, **When** the user switches it from issuance and redemption to net change (or back) in the
   indicator sheet, **Then** the sub-pane redraws at once in the chosen form, and the choice is kept with the
   sub-pane's other settings.
8. **Given** either form, **Then** USDT and USDC have their own colours, the same in the bars and the legend.

---

### User Story 2 - Turn the sub-pane on and off and place it (Priority: P1)

The user turns the stablecoin sub-pane on or off in the indicator sheet, where the other sub-panes are switched, and
can move it in the pane order like the other sub-panes. The choice is kept per symbol, as for the other indicators,
and goes with "Reset this chart" and "Make default".

**Why this priority**: a sub-pane that cannot be turned off would take space on every chart; both stories together are
the minimum.

**Independent Test**: turn the sub-pane on in the BTCUSDT chart and move it above RSI; restart the app: it is still on
and in place for BTCUSDT and off for ETHUSDT; "Make default" then turns it on for a symbol opened for the first time.

**Acceptance Scenarios**:

1. **Given** the indicator sheet, **When** the user turns the stablecoin switch on, **Then** the sub-pane appears at once
   in the chart behind the sheet.
2. **Given** the sub-pane on, **When** the user changes the interval, **Then** it stays on.
3. **Given** the pane order, **Then** the stablecoin sub-pane can be moved like every other sub-pane, and earlier stored
   orders get it at the end.
4. **Given** both languages, **Then** the switch, the legend and the messages are shown in the chosen language.

---

### User Story 3 - Loading, delays and failures (Priority: P2)

The amounts come from a public data service over the network. The chart never waits for them: the candles show at once
and the sub-pane says it is loading. When the service fails, the sub-pane says the data is unavailable and offers a
retry; the rest of the chart works as before. The newest day is published with a delay, so the newest candles may have
no amount yet; the legend then names the latest day published for both coins.

**Why this priority**: the data source is outside the app; without these states a slow or failing service would leave
an empty pane without explanation.

**Independent Test**: with the service unreachable, open a chart with the sub-pane on: the candles show, the sub-pane
says unavailable with a retry; restore the service and tap retry: the amounts show.

**Acceptance Scenarios**:

1. **Given** the sub-pane on and the amounts not loaded yet, **Then** the candles show at once and the sub-pane shows a
   loading state.
2. **Given** a failed load, **Then** the sub-pane shows unavailable with a retry; tapping it loads again.
3. **Given** amounts loaded once in a run, **When** another chart opens, **Then** they show without another wait, and
   they are refreshed at most once an hour while the newest published day is older than yesterday (UTC).
4. **Given** candles newer than the latest published day, **Then** those candles show no amount (not zero), and the
   legend names the latest day published for both coins.

### Edge Cases

- A day on which nothing was issued or redeemed shows zero for it, distinct from a day without published data, which
  shows nothing.
- Candles older than the first published day show nothing.
- Very large days (tens of billions) and very small ones (under a million) on the same scale: the scale fits the
  amounts in view, so small days may be close to the axis; the legend still gives the exact rounded amounts.
- The empty area right of the newest candle shows nothing in the sub-pane.
- The amounts are the same for every symbol and market; a chart of any market (Binance, Bybit, Hyperliquid, Coinbase)
  can show the sub-pane.
- Coins issued on several blockchains count once per issuance, on every blockchain the data source covers. Moving coins
  between blockchains through the issuer (destroyed on one, created on the other) appears as both a redemption and an
  issuance, since the data source does not tell such moves apart; the net change is unaffected.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The chart MUST offer a stablecoin sub-pane showing, for each UTC day, the USDT and USDC amounts issued and
  redeemed that day, in US dollars, with USDT and USDC in separate colours.
- **FR-001a**: The sub-pane MUST offer two forms, switched in the indicator sheet and kept with its other settings:
  issuance and redemption (the default; issuance upward, redemption downward from zero) and net change (issued minus
  redeemed, upward when positive).
- **FR-002**: The sub-pane MUST be switched on and off in the indicator sheet, off by default, kept per symbol with the
  other indicator settings, included in "Reset this chart" and "Make default", and placed in the pane order like the
  other sub-panes.
- **FR-003**: On daily candles each candle MUST show its own day; on weekly candles the sum of its seven days; on
  shorter candles the amounts of the UTC day it falls in.
- **FR-004**: The legend MUST name the day and its amounts of the candle under the crosshair, and otherwise the latest
  day published for both coins and its amounts (so both amounts belong to one day).
- **FR-005**: The chart MUST NOT wait for the amounts; the sub-pane MUST show loading, unavailable with a retry, or the
  amounts.
- **FR-006**: The amounts MUST be loaded at most once per run for all charts together, and refreshed at most once an
  hour while yesterday (UTC) is not yet published.
- **FR-007**: A candle without a published day MUST show nothing, distinct from a published zero: a zero day draws no
  bar either, but the legend names that day with zero amounts, while a candle without a published day falls back to
  the latest day.
- **FR-008**: The data MUST come from a public service that needs no account or key; the app MUST name the data source
  in the sub-pane or its legend when its terms require attribution.
- **FR-008a**: The MVRV Z-Score sub-pane (012), fed by the same data source, MUST credit it the same way in its legend
  (owner's request of 2026-12-07).
- **FR-009**: All texts MUST be available in Traditional Chinese and English; the amounts use the short volume form.
- **FR-010**: Turning the sub-pane on MUST NOT slow down panning or zooming noticeably (see SC-003).

### Key Entities

- **Stablecoin day**: one UTC day with, per coin (USDT, USDC), the amount issued and the amount redeemed in US
  dollars; the net change is derived from them (data-model.md: `StablecoinSupplyRow` as published, `StablecoinFlow`
  per coin and day, `StablecoinSeries` for all days).
- **Stablecoin sub-pane setting**: on or off, the form (issuance and redemption, or net change), and its position in the
  pane order, part of a symbol's indicator setup (data-model.md: `StablecoinConfig`, `StablecoinForm { issuedRedeemed,
  net }`, `ChartPane.stablecoins`).

## Clarifications

### Session 2026-12-07

- Q: Show issuance and redemption separately, or only the net change? → A: Both, switchable; separate issuance and
  redemption by default, net change as the other form.
- Q: USDT and USDC separately or combined? → A: Separately, in two colours.
- Q: May the plan probe candidate data services? → A: List the services and addresses first; the owner approves before
  any request. (The list was approved; 9 requests were made, research D1.)
- Q: The MVRV Z legend does not credit Coin Metrics either; change it? → A: Yes, credit it there too, in this feature
  (FR-008a).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every day of a recorded sample of at least 30 days, the amounts shown equal those published by the data
  source for that day, after rounding to the short form.
- **SC-002**: A user turns the sub-pane on from an open chart in two taps (open the indicator sheet, turn the switch on).
- **SC-003**: With the sub-pane on, a chart of 1 000 candles takes at most 1 ms more per frame to draw than with it off.
- **SC-004**: The candles of a chart show as fast with the sub-pane on as with it off, whether the data service answers
  slowly, fails or is unreachable.

## Assumptions

- Only USDT and USDC, the two largest US dollar stablecoins; others (for example DAI, FDUSD) are out of scope.
- Days are UTC days, as for the change since 00:00 UTC and the MVRV Z-Score.
- The history goes as far back as the data source offers; amounts are not stored on the device beyond the run unless
  the plan finds a reason to.
- One coin counts as one US dollar; small deviations from the peg are ignored.
- The sub-pane follows the MVRV Z-Score sub-pane (012) for loading, retry and daily alignment, except that weekly candles
  sum their days instead of taking the latest day, because these are flows, not levels.
- The data source is chosen in the plan; it must be public, need no key, and be reachable from the web build (cross-
  origin requests allowed). Finding it needs a few requests to candidate services, which the owner approves before the
  plan starts.
- Issuance and redemption are the coins created and destroyed on chain, over every blockchain the data source covers
  (research D1). Tether creates USDT in its treasury before selling it, so a USDT issuance day is the day of that mint,
  not necessarily the day the money arrived; these mint and burn events are what traders follow.
- If no such source gives the issued and redeemed amounts separately (only the daily supply, from which only the net
  change follows), the plan returns to the owner before dropping the issuance and redemption form.
