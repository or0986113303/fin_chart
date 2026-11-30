# Feature Specification: More Market Sources (Bybit, Hyperliquid, Coinbase)

**Feature Branch**: `018-more-market-sources`

**Created**: 2026-11-29

**Status**: Draft

**Input**: User description: "018", the planned follow-up of `017-market-sources-icons`, whose requirements were
clarified on 2026-11-28 and kept in `specs/017-market-sources-icons/spec.md` "Deferred to the next feature": "other data
source like hyperliquid, bybit, kaspa" and "add Coinbase as a data source".

**Scope of this feature**: new market sources next to Binance: Bybit spot and perpetual futures, Hyperliquid spot and
perpetual futures, Coinbase spot. Every part of the app that works for Binance today (watchlist, groups, sorting, search,
chart, indicators, drawings, alerts) works for them. The coin icons, source icons and the chart page's source line of 017
are reused as they are.

## Clarifications

Recorded on 2026-11-28 during 017 (see `specs/017-market-sources-icons/spec.md` "Clarifications"), restated here because
they decide this feature:

- "kaspa" is a coin (KAS), not a source: KAS and other coins Binance does not list are followed through the new sources
  (for example Bybit spot KASUSDT).
- Bybit and Hyperliquid offer spot and perpetual futures; Coinbase offers spot; Binance stays spot.
- Source names (Binance, Bybit, Hyperliquid, Coinbase) are never translated; market kinds (spot, perpetual futures) are
  translated in both languages.
- The source icon is overlaid on the coin icon in lists and search (017, done); lists mark perpetual futures, spot entries
  carry no market mark; the chart page always shows the market kind.

### Session 2026-11-29

- Q: The 2026-11-28 answer assumed Coinbase publishes no 4-hour and no weekly candles, so those buttons would be shown
  disabled. Research found that Coinbase's current public market data offers 4-hour candles (documented) and weekly
  candles (working, not documented). What should Coinbase offer? → A: all five intervals (15 minutes, 1 hour, 4 hours,
  1 day, 1 week). No source lacks an interval, so the disabled-interval story of the first draft is dropped; a later
  source that lacks one brings that behaviour back with its own spec.
- Q (2026-11-29, found by the integration run): the Advanced Trade REST API answers browsers of a few origins only, so
  the web app cannot load Coinbase from it; the Exchange API allows every origin but has no 4-hour or weekly candles.
  How should Coinbase work? → A: the Exchange API on both platforms; 4-hour candles are built from hours and weekly
  candles from days, so all five intervals stay (research D5 revision).

### Session 2026-11-30

- Q (after implementation): the watchlist's price error banner shows only the first failing market's error, without
  its source. How should it name the source? → A: one banner per failing market, naming its source and market kind
  with that market's own error; its retry reloads only that market, like the search's failure notice.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Follow a coin from another source (Priority: P1)

The user searches for a coin Binance does not list, for example KAS, picks it from Bybit spot, and follows it like any
Binance symbol: a watchlist row with its live price and change since 00:00 UTC, and a chart with candles that update
live.

**Why this priority**: the reason for the feature; without it no other source is reachable.

**Independent Test**: search "KAS", choose the Bybit spot result, add it: the row shows the KAS coin icon with the Bybit
mark, a price and a change; open it: the chart shows Bybit's candles and the title line says Bybit and spot; the newest
candle and the row price follow live prices.

**Acceptance Scenarios**:

1. **Given** the symbol search, **When** the user types "KAS", **Then** results from every source that lists it appear,
   each with its coin icon, source mark and, for perpetual futures, a perpetual mark; the user can narrow the results to
   one source and one market kind.
2. **Given** Bybit spot KASUSDT chosen in the search, **When** it is added, **Then** the watchlist shows it with a live
   price and the change since 00:00 UTC, like a Binance row.
3. **Given** that row, **When** the user opens it, **Then** the chart shows Bybit spot candles for the chosen interval,
   the newest candle updates live, and the title line shows the Bybit icon, "Bybit" and the market kind in the interface
   language.
4. **Given** a Hyperliquid perpetual, a Bybit perpetual and a Coinbase spot entry, **When** each is added and opened,
   **Then** each works the same way on every interval (15 minutes, 1 hour, 4 hours, 1 day, 1 week), the perpetual ones
   marked as perpetual futures in the list, search and chart page.
5. **Given** the connection to a source drops, **When** it returns, **Then** its rows and charts catch up as Binance ones
   do today (the not-live indication while it is down, missed candles filled in after it returns).

---

### User Story 2 - The same pair on two sources is two entries (Priority: P1)

BTCUSDT on Binance spot, on Bybit spot and on Bybit perpetual futures are three different entries. Each has its own
price, chart, indicator setup, remembered views, drawings, alerts and group memberships. Everything saved before this
feature belongs to Binance spot.

**Why this priority**: without it, entries of different sources would overwrite each other's settings, drawings and
alerts; it decides how every stored item is named.

**Independent Test**: with BTCUSDT from Binance in the watchlist and a drawing and an alert on it, add BTCUSDT from Bybit
spot and from Bybit perpetual: three rows with different prices; a drawing on one chart does not show on the others;
removing one leaves the others and their data untouched; after updating the app, the old entry, drawing and alert are
still there as Binance spot.

**Acceptance Scenarios**:

1. **Given** Binance spot BTCUSDT in the watchlist, **When** Bybit spot BTCUSDT and Bybit perpetual BTCUSDT are added,
   **Then** the list shows three rows, told apart by their source mark and perpetual mark, each with its own price.
2. **Given** these three entries, **When** the indicator setup, a drawing, an alert or the remembered view of one is
   changed, **Then** the other two stay as they were.
3. **Given** the watchlist, groups, indicator setups, views, drawings and alerts saved by an earlier version, **When**
   the app starts after the update, **Then** all of them show unchanged and belong to Binance spot; nothing is lost.
4. **Given** a chart page link or a reloaded page from an earlier version (symbol only), **When** it opens, **Then** it
   shows the Binance spot chart of that symbol.
5. **Given** an entry already in a list, **When** the user adds the same source, market and symbol again, **Then** it is
   not added twice; the same symbol from another source or market is added as a new entry.
6. **Given** alerts on the same symbol from two sources, **When** one fires, **Then** the message names the source (and
   the market kind for perpetual futures) so the user knows which one fired.

---

### User Story 3 - Indicators, drawings and alerts on every source (Priority: P2)

Moving averages, Bollinger Bands, volume, RSI, MACD, MVRV Z, every drawing tool and price alerts (also while the app is
hidden) work on entries of every source. Indicators that need data a source does not provide say so instead of showing
wrong values.

**Why this priority**: the chart is only useful with its tools; most work unchanged, a few need a rule per source.

**Independent Test**: on a Hyperliquid perpetual chart, turn on RSI, MACD, Delta and MVRV Z, draw a horizontal line with
an alert, hide the app and let the price cross: RSI and MACD show values, Delta and CVD show "—", MVRV Z shows the base
coin's values, and the alert notification arrives.

**Acceptance Scenarios**:

1. **Given** an entry of any source, **When** price-based indicators are on, **Then** they are computed from that
   source's candles as for Binance.
2. **Given** a source whose candles do not say how much of the volume was bought by takers, **When** Delta or CVD is on,
   **Then** the pane shows "—" instead of values.
3. **Given** an entry whose base coin has MVRV values (for example BTC on Bybit perpetual), **When** MVRV Z is on,
   **Then** it shows the same values as for the same coin on Binance; for a coin without values it shows that the coin
   is not supported, as today.
4. **Given** a line with a waiting alert on an entry of any source, **When** that source's live price crosses it, also
   while the app is hidden, **Then** the alert fires as for Binance, judged on that source's price only.
5. **Given** the alert list, **When** it shows alerts of several sources, **Then** each alert names its source (and the
   market kind for perpetual futures) next to the symbol.

---

### User Story 4 - One source failing never affects the others (Priority: P3)

When one source is unreachable, slow or rejects requests, entries of the other sources keep their prices, charts, live
updates and alerts; only the failing source's entries show that they are not live or could not load.

**Why this priority**: with four sources, one of them being down is common; the app must stay usable.

**Independent Test**: with entries of all four sources, make one source unreachable: its rows show the not-live
indication and its chart shows the load error with retry; the other sources' rows and charts keep updating; the search
still lists the other sources' symbols and says which source could not be searched.

**Acceptance Scenarios**:

1. **Given** a watchlist with entries of every source, **When** one source cannot be reached, **Then** only its rows
   lack a price or show the not-live indication; the others update as before.
2. **Given** the symbol search, **When** one source's symbol list cannot be loaded, **Then** results of the other
   sources show and a short notice names the source that could not be searched, with a way to try again.
3. **Given** a source that rejects one symbol (for example one it no longer lists), **When** the watchlist loads,
   **Then** only that row shows no price; the rest of that source's rows show theirs.

---

### Edge Cases

- A symbol a source stops listing: its row shows no price and its chart shows the load error; its stored data (setup,
  drawings, alerts) stays until the user removes the entry; its alerts never fire.
- The same coin under different names on different sources (for example a wrapped or renamed token): each entry is
  shown as its source names it; the coin icon and MVRV Z follow the base coin of that source's pair, and a coin without
  an icon shows the fallback badge as in 017.
- A source whose own pair identifier is an internal code rather than a readable name: the entry is shown with the coin
  and quote names the source gives for that pair.
- Perpetual futures whose price differs slightly from spot: each entry uses its own source and market's price; alerts on
  a perpetual are judged on the perpetual's price.
- Change since 00:00 UTC when a source has no daily opening price for an entry yet (newly listed today): the change
  shows as unknown ("—"), as for Binance today.
- A source with fewer candles in its history than the chart usually loads: the chart shows what exists.
- Live updates of many entries spread over four sources: each source keeps its own connections, and a reconnect of one
  never interrupts the others.
- Sorting by price or change across sources in one list works on the shown values; entries without a value sort last as
  today.
- The symbol search across every source and market lists several thousand symbols; it still shows at most 100 results
  and stays responsive while typing.
- An existing group containing Binance entries gets entries from other sources; the group shows them in its manual order
  like any entry.
- A symbol typed by hand in the search and confirmed without choosing a result is added as Binance spot, as today.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST offer these sources and markets: Binance spot (as today), Bybit spot, Bybit perpetual futures,
  Hyperliquid spot, Hyperliquid perpetual futures and Coinbase spot; using public market data only, without accounts or
  keys.
- **FR-002**: A watchlist entry MUST be identified by its source, market kind and symbol; entries that differ in any of
  the three MUST be independent in price, chart, indicator setup, remembered views, drawings, alerts and group
  memberships.
- **FR-003**: Everything stored by earlier versions (watchlist, groups, sorts, indicator setups, remembered views,
  drawings, alerts) MUST load unchanged as Binance spot; chart links and reloads from earlier versions MUST open the
  Binance spot chart of their symbol.
- **FR-004**: The symbol search MUST list the symbols of every source and market and let the user narrow the results to
  one source and one market kind; each result shows its coin icon, source mark and, for perpetual futures, a perpetual
  mark; source names stay untranslated, market kinds are translated.
- **FR-005**: The watchlist MUST show, for entries of every source, the live price and the change since 00:00 UTC, with
  the source mark on every row and a perpetual mark on perpetual futures; adding an entry that is already in the list
  MUST NOT add it twice.
- **FR-006**: The chart page MUST show candles of the entry's own source and market for every interval (15 minutes,
  1 hour, 4 hours, 1 day, 1 week), update the newest candle live, reconnect and catch up as for Binance, and name the
  source and market kind in its title line (017).
- **FR-007**: All indicators MUST work from the entry's own candles; Delta and CVD MUST show "—" for a source whose
  candles lack taker buy volume; MVRV Z MUST follow the entry's base coin, whatever the source.
- **FR-008**: All drawing tools and price alerts MUST work for entries of every source; an alert MUST be judged on its
  own entry's live price, also while the app is hidden; alert messages and the alert list MUST name the source, and the
  market kind for perpetual futures.
- **FR-009**: A failure of one source (unreachable, slow, rejected, unreadable data) MUST affect only that source's
  entries, search results and alerts; the search MUST name a source it could not search and offer to try again; the
  watchlist MUST name each source whose prices could not be loaded, with its own error and a retry of that source only
  (2026-11-30).
- **FR-010**: Every source MUST work on Android and on the web.
- **FR-011**: Every requirement MUST be covered by automated tests: each source's data reading and every flow with fake
  sources in unit and widget tests; each real source (symbol lists and prices, candles of every interval, day opens,
  live prices and candles) in the integration tests on the emulator and in the browser, each with a negative control.

### Key Entities

- **Market source**: a provider of symbols, prices and candles: Binance, Bybit, Hyperliquid, Coinbase; has an id, a
  display name shown as is and an icon (017).
- **Market kind**: spot or perpetual futures; which kinds a source offers is fixed per source.
- **Market**: one market kind of one source (for example Bybit perpetual futures); the unit that is reached, fails and
  reconnects on its own.
- **Listing**: one tradable pair on one market: its market, the symbol as the source names it, and its base coin; it is
  what a watchlist entry, a chart, an indicator setup, a remembered view, a drawing and an alert belong to. A listing
  stored before this feature is a Binance spot listing.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A coin listed on any of the new sources (for example KAS on Bybit spot) can be found and added from the
  search in under 30 seconds, and its row shows a price within 5 seconds of being added on a normal connection.
- **SC-002**: After updating, 100 % of the watchlist entries, groups, indicator setups, views, drawings and alerts saved
  by the previous version are present and unchanged as Binance spot.
- **SC-003**: With entries of all four sources and one source unreachable, the entries of the other three keep updating
  with no added delay, and their alerts still fire.
- **SC-004**: A 200-entry watchlist mixed over all sources shows its rows and live prices as smoothly as a 200-entry
  Binance-only watchlist does today.
- **SC-005**: In both languages, every entry shows its source and, for perpetual futures, its market kind in the list,
  the search, the alert list and the chart page.
- **SC-006**: Every requirement is verified by automated tests; every real source is exercised by the integration tests
  on the emulator and in the browser.

## Assumptions

- Perpetual futures are the linear (stablecoin-settled) perpetual contracts each source lists in its main market: Bybit's
  USDT and USDC perpetuals, Hyperliquid's main perpetual list; inverse contracts, dated futures, options and
  user-deployed markets are out of scope.
- Funding rates, mark and index prices, open interest, order books, trades, Binance and Coinbase derivatives, trading
  and stock markets are out of scope.
- Symbols are shown as each source names them (for example KASUSDT on Bybit, BTC-USD on Coinbase, BTC on Hyperliquid
  perpetual futures); a pair the source names by an internal code is shown as its coin and quote names (for example
  HYPE/USDC). The base coin used for coin icons and MVRV Z follows each source's naming rule, verified against the
  source's own pair list.
- Prices are the last traded price where the source publishes it for all its pairs at once (Binance, Bybit, Coinbase);
  Hyperliquid publishes only the mid price for all its pairs at once, so its lists and alerts use the mid price, while
  its candles are traded prices.
- The change since 00:00 UTC uses the opening price of the source's own daily candle; all four sources start their day
  at 00:00 UTC.
- The chart loads as much recent history as Binance's 1 000 candles where the source allows it, and shows what exists
  for shorter histories.
- Every source's public market data can be reached from Android and from the browser (verified on 2026-11-29: each
  answers cross-origin requests), without accounts or keys.
- The integration tests contact each new source's public service, as they do Binance, Coin Metrics and the icon service
  today (accepted by the owner on 2026-11-29).
- Coin icons and source icons come from 017 unchanged; the Bybit, Hyperliquid and Coinbase source icons are bundled the
  same way as Binance's (web3icons, MIT).
