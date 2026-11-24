# Feature Specification: Indicator Settings and Visible Range Remembered per Symbol and Interval

**Feature Branch**: `007-per-symbol-settings`

**Created**: 2026-11-23

**Status**: Draft

**Input**: User description: "007" — roadmap item 2, chosen by the owner on 2026-11-23: "Indicator settings and
visible range remembered per symbol / interval."

## Clarifications

### Session 2026-11-23

- Q: Is an indicator setup remembered per symbol or per symbol and interval? → A: per symbol; every interval of a
  symbol shares it. The view (US1) stays per symbol and interval.
- Q: What does a symbol without its own setup start with? → A: a copy of a shared default setup, created on update
  from the existing single setup; the owner can make any symbol's setup the default.
- Q: Does resetting a symbol forget the views of all its intervals or only the one on screen? → A: all its intervals
  (owner's confirmation of the design, 2026-11-23).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The chart comes back the way I left it (Priority: P1)

The owner zooms into the last few weeks of BTCUSDT on the 4h interval and scrolls back to look at an earlier move.
They leave the chart (back to the watchlist, another symbol, another interval, or closing the app) and later open
BTCUSDT 4h again: the chart shows the same zoom level and the same stretch of time as when they left. If they had
been looking at the newest candles, the chart opens at the newest candles again, including candles that arrived
while they were away.

**Why this priority**: today every chart opens at the default zoom aligned with the newest candle, so the owner
redoes the same zoom and scroll every time they come back to a market they follow. It is the smallest slice that
changes daily use, and it does not depend on how indicator settings are shared.

**Independent Test**: open a symbol and interval, change zoom and scroll, leave and reopen (also after restarting
the app or reloading the web page): the same zoom and time range are shown; a symbol and interval never opened
before shows the default view.

**Acceptance Scenarios**:

1. **Given** BTCUSDT 4h zoomed to about 40 candles and scrolled 100 candles back, **When** the owner opens ETHUSDT
   and then BTCUSDT 4h again, **Then** the chart shows about 40 candles ending at the same candle as before.
2. **Given** BTCUSDT 4h zoomed to about 40 candles at the newest candle, **When** the owner reopens it after new
   candles have formed, **Then** the chart shows about 40 candles ending at the newest candle.
3. **Given** BTCUSDT 4h with a remembered view, **When** the owner switches to BTCUSDT 1d, **Then** the 1d chart
   shows its own remembered view (or the default view if 1d was never opened), and switching back to 4h restores
   the 4h view.
4. **Given** a remembered view, **When** the app is restarted or the web page reloaded, **Then** the view is the same
   as before the restart.
5. **Given** a remembered view whose earliest candles are no longer available, **When** the chart opens, **Then** it
   shows the remembered zoom at the nearest stretch that still exists, never an empty or broken chart.

---

### User Story 2 - Each market keeps its own indicators (Priority: P2)

The owner follows several markets with different indicator setups: for example moving averages 20 / 60 with
Bollinger Bands on one symbol, and RSI with MACD on another. When they change indicators on one chart, the other
charts keep their own setups. A setup belongs to a symbol: every interval of that symbol shows the same indicators (the view of US1 stays per
symbol and interval). A symbol opened for the first time starts with a copy of the default setup.

**Why this priority**: it is the larger half of the roadmap item and changes how indicator settings behave
everywhere; it builds on the same "remember per chart" idea as US1 but can ship after it.

**Independent Test**: set different indicators on two symbols, switch between them and restart the app: each shows
its own indicators; a symbol never opened before shows the default setup.

**Acceptance Scenarios**:

1. **Given** BTCUSDT with moving averages 20 and 60 and ETHUSDT with RSI only, **When** the owner switches between
   them, **Then** each chart shows only its own indicators and parameters.
2. **Given** the owner removes a moving average on BTCUSDT, **When** they open ETHUSDT, **Then** ETHUSDT's
   indicators are unchanged.
3. **Given** a symbol never opened before, **When** the owner opens it, **Then** it shows a copy of the default
   setup, and later changes on it do not change the default setup.
4. **Given** setups saved before this feature (one setup for all charts), **When** the owner opens the updated app,
   **Then** no chart loses its indicators: the existing setup becomes the default setup, so every symbol starts
   with it.
5. **Given** per-chart setups, **When** the app is restarted or the web page reloaded, **Then** every chart keeps
   its own setup.
6. **Given** BTCUSDT with moving averages 20 and 60, **When** the owner switches BTCUSDT from 4h to 1d, **Then** the
   1d chart shows the same indicators.

---

### User Story 3 - Start over, and choose the default (Priority: P3)

From the indicator settings, the owner can return one symbol to the default setup, and its charts (every interval)
to the default view, in one action without changing any other symbol. They can also make the current symbol's setup the default
setup, so symbols opened for the first time from then on start with it.

**Why this priority**: once every chart remembers its own state, a quick way back is needed, but the owner can
also undo changes by hand, so it comes last.

**Independent Test**: change indicators and view on one chart, reset it: it shows the default setup and default
view; another symbol is unchanged. Make a setup the default, open a new symbol: it shows that setup.

**Acceptance Scenarios**:

1. **Given** BTCUSDT with custom indicators and a scrolled view, **When** the owner resets the chart and confirms,
   **Then** BTCUSDT shows the default setup and the default view, its other intervals also open in the default view, and
   ETHUSDT is unchanged.
2. **Given** the reset confirmation, **When** the owner cancels, **Then** nothing changes.
3. **Given** BTCUSDT with RSI and MACD, **When** the owner makes it the default setup and confirms, **Then** a symbol
   opened for the first time afterwards shows RSI and MACD, and symbols that already have their own setup are
   unchanged.

---

### Edge Cases

- A symbol is removed from the watchlist: its remembered setup and views are kept, so adding it back restores them.
- A symbol no longer exists at the data source: nothing remembered for it is shown or used until it is opened again.
- The remembered view was scrolled into the empty area right of the newest candle: it is restored within the
  current limits of that area.
- The candle data fails to load: the remembered view is kept unchanged for the next successful load.
- The device is rotated or the window resized: the remembered zoom (number of candles shown) is kept, not the
  pixel width of a candle.
- Many markets are opened over time: remembered state for hundreds of symbol and interval combinations does not
  slow down opening a chart or starting the app.
- Stored data that cannot be read (corrupt or from a future version): the affected symbol falls back to the default
  setup and the chart to the default view; other symbols are unaffected. An unreadable default setup falls back to
  the built-in defaults.
- The interface language changes: remembered setups and views are unaffected.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The app MUST remember, for each combination of symbol and interval the owner has opened, the zoom level
  (number of candles shown) and the scroll position (which candle the view ends at, or "at the newest candle").
- **FR-002**: Opening a chart MUST restore its remembered view; a chart without one MUST open in the default view
  (current behavior).
- **FR-003**: A view that was at the newest candle MUST open at the newest candle, including candles formed since;
  a view scrolled back MUST open ending at the same candle (by time), or at the nearest available one when that
  candle no longer exists.
- **FR-004**: Live updates and loading MUST keep working as today: a remembered view is applied once per load, and
  later live candles follow the existing behavior (a view at the newest candle follows new candles, a scrolled-back
  view stays put).
- **FR-005**: The app MUST remember one indicator setup per symbol, shared by all intervals of that symbol: the moving
  averages, Bollinger Bands, volume, Delta, CVD, RSI and MACD settings and the vertical order of the panes.
- **FR-006**: Changing the indicator setup of one symbol MUST NOT change any other symbol's setup or the default setup.
- **FR-007**: A symbol without its own setup MUST start with a copy of the default setup, taken when it is first
  opened; later changes to the default setup MUST NOT change symbols that already have their own.
- **FR-008**: The single setup saved by earlier versions MUST become the default setup without loss on the first start
  of the updated app; a first install starts with the app's built-in defaults (today's).
- **FR-009**: Remembered views and setups MUST survive an app restart and a web page reload.
- **FR-010**: The owner MUST be able to reset one symbol to the default setup and the views of all its intervals to the
  default view, after confirming; no other symbol changes.
- **FR-011**: The watchlist and the interface language MUST stay shared by the whole app.
- **FR-012**: Stored data that cannot be read MUST fall back to the default setup and default view for the affected
  symbol or chart only, without an error shown to the owner.
- **FR-013**: All new user-visible text (for example the "reset" and "make default" actions and their confirmations) MUST be available in
  Traditional Chinese and English.
- **FR-014**: The owner MUST be able to make the current symbol's setup the default setup, after confirming; symbols
  that already have their own setup MUST NOT change.

### Key Entities

- **Chart key**: a symbol and an interval, e.g. BTCUSDT and 4h; identifies a remembered view.
- **Remembered view**: number of candles shown and the position: "at the newest candle", or the time of the last
  candle in view.
- **Indicator setup**: moving averages, Bollinger Bands, volume, Delta, CVD, RSI and MACD settings and the pane
  order; today one for the whole app, after this feature one per symbol.
- **Default setup**: the setup a symbol without its own starts with; created from the existing single setup on
  update, changed only by "make default" (US3).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After leaving and reopening a chart, or restarting the app, the owner sees the same zoom (within one
  candle) and the same last candle in view, in 100% of the acceptance scenarios of US1.
- **SC-002**: Changing indicators on one chart changes no other chart, verified across at least three symbols and
  two intervals.
- **SC-003**: With remembered state for 200 symbol and interval combinations, reading it all at start takes under
  100 ms on a development machine, and opening a chart shows no extra wait the owner can perceive.
- **SC-004**: After updating, 100% of the indicators the owner had set before are still shown on the charts they
  open.
- **SC-005**: Resetting a chart, or making a setup the default, takes one action and one confirmation.

## Assumptions

- "Remembered" means stored on the device or in the browser, like the existing settings; there is no account or
  sync between devices.
- The default view is today's: the default number of candles, aligned with the newest candle.
- The pane order belongs to the indicator setup, because it orders the indicator panes.
- The interval selected when opening a symbol from the watchlist stays as today; remembering the last interval per
  symbol is out of scope.
- Drawing tools and price alerts (roadmap item 4) are out of scope; they may later reuse the chart key.
- Remembered state is never removed automatically; the amount stays small for one person's use.
