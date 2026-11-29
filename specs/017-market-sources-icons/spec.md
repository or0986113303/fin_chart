# Feature Specification: Icons for Coins and Market Sources (first part of more market sources)

**Feature Branch**: `017-market-sources-icons`

**Created**: 2026-11-28

**Status**: Ready for implementation

**Input**: User description: "other data source like hyperliquid, bybit, kaspa, and add icon for every coin and data
source. for example : bitcoin like attachfile" (the attached file shows the Bitcoin logo: a white "B" on an orange
circle). Later the same day: "add Coinbase as a data source, and the chart page must show which data source it is".

**Scope of this feature**: the icons and the source display (US1–US3 below), with Binance as the only source. The new
market sources (Bybit, Hyperliquid, Coinbase) follow in a separate feature (`018`); their requirements, as clarified
so far, are kept in "Deferred to the next feature" so that this feature's design leaves room for them.

## Clarifications

### Session 2026-11-28

- Q: "kaspa" is a coin (KAS), not an exchange; what is wanted? → A: follow KAS like any coin through the new sources
  (for example Bybit spot KASUSDT); no Kaspa source.
- Q: Which markets per new source? → A: spot and perpetual futures on both Bybit and Hyperliquid.
- Q: Where do coin icons come from? → A: all downloaded on demand from a public icon service and kept on the device;
  none bundled; fallback badge otherwise.
- Owner request (same day): add Coinbase as a source, and the chart page must show which source (and market) its data
  comes from.
- Owner request (same day): source names (Binance, Bybit, Hyperliquid, Coinbase) are not translated; the market kind
  (spot or perpetual futures) is translated in both languages.
- Q: What does the chart do with an interval a source does not publish (Coinbase: no 4-hour, no weekly candles)? → A:
  the interval button stays visible but disabled, with a message that this source does not offer it.
- Q: One feature or two, and in which order? → A: two; this feature (017) does the coin icons, the source icons and the
  chart page's source display; the new market sources follow in 018.
- Q: Where does the source icon go in lists and search results? → A: overlaid on the bottom-right corner of the coin
  icon, about 40 % of its size, with a ring in the background colour.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Recognise coins by their icon (Priority: P1)

Every watchlist row, search result and chart page shows the icon of the symbol's base coin (for example Bitcoin's
orange circle with the white "B" for BTCUSDT), so coins are recognised at a glance.

**Why this priority**: the most visible part of the request; it helps every user today.

**Independent Test**: open the watchlist with BTCUSDT, ETHUSDT and a rarely traded coin: BTC and ETH show their icons;
the rare coin shows a readable fallback badge; no row is empty or broken; restart without network: the icons seen
before still show.

**Acceptance Scenarios**:

1. **Given** BTCUSDT in the watchlist, **When** the list shows, **Then** its row shows the Bitcoin icon left of the
   symbol; the symbol search results and the chart page show it too.
2. **Given** a coin whose icon the icon service does not have, **When** it shows, **Then** a fallback badge (its first
   letters on a colour derived from the coin name, always the same colour for the same coin) shows in the same place
   and size.
3. **Given** icons shown once, **When** the app starts again without network, **Then** those icons still show; coins
   never shown before show the fallback badge; prices and charts are not delayed.
4. **Given** an icon that is still downloading, **When** the row shows, **Then** the fallback badge shows until the
   icon arrives, without moving the row's text.

---

### User Story 2 - See the source and market on the chart page (Priority: P1)

The chart page shows where its data comes from: the source's icon, the source's name as is, and the market kind in the
interface language, next to the symbol (for example "Binance · Spot" in English, Binance with the Traditional Chinese
word for spot in Traditional Chinese).

**Why this priority**: asked for explicitly; it also prepares the page for the sources of 018.

**Independent Test**: open the BTCUSDT chart in both languages: the Binance icon and name and the translated market
kind show next to the symbol; switching the language changes only the market kind.

**Acceptance Scenarios**:

1. **Given** the BTCUSDT chart in Traditional Chinese, **When** it opens, **Then** it shows the Binance icon, "Binance"
   and the Traditional Chinese word for spot.
2. **Given** the same chart, **When** the language is English, **Then** it shows the Binance icon, "Binance" and
   "Spot".
3. **Given** a screen reader, **When** it reads the chart page title, **Then** it reads the symbol, the source name and
   the market kind.

---

### User Story 3 - See the source with every symbol (Priority: P2)

A small source icon appears with every symbol in the watchlist and the symbol search, so that once more sources exist
(018) pairs with the same name are told apart at a glance.

**Why this priority**: with one source it adds little today, but the rows' layout is decided once, here.

**Independent Test**: the watchlist and the search show the Binance icon with each symbol, smaller than the coin
icon; the source name is read by a screen reader.

**Acceptance Scenarios**:

1. **Given** the watchlist, **When** it shows, **Then** each row shows the coin icon with the source icon overlaid on
   its bottom-right corner (about 40 % of its size, ringed in the background colour), the row's text starts where it
   does with the coin icon alone, and a screen reader reads the source name.
2. **Given** the symbol search, **When** results show, **Then** each result shows the coin icon and the source icon
   the same way.

---

### Edge Cases

- A symbol whose base coin cannot be determined (no known quote suffix, e.g. a code typed by hand): the fallback badge
  shows the symbol's first letters.
- Icon images that fail to download, are not images or are corrupt: the fallback badge shows; nothing crashes; the
  coin is not asked for again more than once per day.
- The icon service is unreachable or slow: rows, prices and charts show at once with fallback badges; icons appear when
  they arrive.
- Very many symbols (200): every row shows an icon or a badge; scrolling and live price updates are no slower than
  without icons; each coin is downloaded at most once, however many rows show it.
- Icons on a dark background: icons are shown as they are; the fallback badge colours are readable on the dark theme.
- The stored icons grow: only coins that were shown are kept; removing a symbol does not have to remove its icon.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every symbol MUST show the icon of its base coin in the watchlist row, the symbol search results and the
  chart page.
- **FR-002**: Coin icons MUST be downloaded on demand from a public icon service the first time a coin shows and kept
  on the device, so they show without network afterwards; none are bundled (clarification Q3).
- **FR-003**: A coin without an icon (unknown to the service, failed or still downloading, or no base coin found) MUST
  show a fallback badge of the same size: the first letters of the coin (or symbol) on a colour derived from its name,
  the same coin always the same colour.
- **FR-004**: A coin whose download failed or that the service does not know MUST NOT be asked for again more than
  once per day.
- **FR-005**: Icons MUST NOT delay prices, lists or charts; with no network the app MUST work as before, showing stored
  icons and fallback badges.
- **FR-006**: Every market source MUST have an icon shipped with the app (Binance now; the sources of 018 later),
  shown with each symbol in the watchlist and the symbol search overlaid on the bottom-right corner of the coin icon
  (about 40 % of its size, ringed in the background colour), so it takes no width of its own; the fallback badge
  carries the same overlay.
- **FR-007**: The chart page MUST show which source and market its data comes from: the source's icon, the source's
  name as is and the market kind (spot or perpetual futures) in the interface language.
- **FR-008**: Source names and symbols MUST be shown as is in both languages; the market kinds MUST exist in
  Traditional Chinese and English; screen readers MUST read the source name and the market kind.
- **FR-009**: Every requirement MUST be covered by automated tests: icon lookup, storage, retry limit and fallback
  badge with a fake icon service in unit and widget tests; the real icon service in the integration tests on the
  emulator and in the browser.

### Key Entities

- **Market source**: a provider of symbols, prices and candles (Binance now); has an id, a display name and an icon.
- **Market kind**: spot or perpetual futures; Binance symbols are spot.
- **Coin icon**: the picture of a base coin, downloaded once and kept on the device, or its fallback badge; a coin
  without an icon has a "not before" moment for its next try.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Every row of a 200-symbol watchlist shows an icon or a fallback badge; scrolling and live price updates
  are no slower than without icons.
- **SC-002**: With no network, the watchlist and charts show as fast as without icons, with every icon seen before.
- **SC-003**: Each coin is requested from the icon service at most once per successful download, and at most once per
  day after a failure.
- **SC-004**: In both languages, the chart page shows the source and the market kind for every symbol.
- **SC-005**: Every requirement is verified by automated tests; the real icon service is exercised by the integration
  tests on the emulator and in the browser.

## Assumptions

- The icon service is public and needs no key; it is chosen in the plan among services whose terms allow showing the
  icons in an app; icons are not modified.
- The base coin of a Binance symbol is found as today for MVRV Z (`baseAssetOf()`: known quote suffix removed).
- Source icons are few and needed from the first start, so they ship with the app (only coin icons are downloaded).
- The source's own icon is used only to show where the data comes from.
- The watchlist and the search mark perpetual futures only (in 018); spot entries carry no market mark in lists. The
  chart page always shows the market kind.

## Deferred to the next feature (018: more market sources)

Clarified on 2026-11-28 and kept for 018; not built in 017, but 017's design must not block them:

- Sources: Bybit spot and perpetual futures, Hyperliquid spot and perpetual futures, Coinbase spot; Binance stays spot.
  KAS and other coins Binance does not list are followed through them (for example Bybit spot KASUSDT).
- A watchlist entry is identified by source, market and symbol; the same pair on two sources or markets is two
  independent entries (price, chart, indicator setup, remembered views, drawings, alerts, groups). Stored data from
  before loads as Binance spot.
- The search lets the user choose source and market; source names untranslated, market kinds translated.
- Prices, change since 00:00 UTC, candles, live updates with reconnect and catch-up, and alerts (also while hidden)
  for every source; one source failing never affects the others.
- An interval a source does not publish (Coinbase: 4 h, 1 w) is shown disabled with the reason; a requested missing
  interval opens the daily chart.
- Sources without taker buy volume show "—" for Delta and CVD; MVRV Z follows the base coin.
- Public market data only, no keys; funding rates, mark and index prices, open interest, Binance and Coinbase
  derivatives, trading and stock markets are out of scope.
