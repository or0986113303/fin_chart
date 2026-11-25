# Feature Specification: Chart Drawings and Price Alerts

**Feature Branch**: `009-chart-drawings-alerts`

**Created**: 2026-11-24

**Status**: Draft

**Input**: User description: "009" — roadmap item 2 (renumbered after 008): "Drawing tools (trend lines, horizontal
lines), price alerts". The owner chose to build drawing tools and price alerts together as one feature (2026-11-24).

## Clarifications

### Session 2026-11-24

- Q: Is the owner told about an alert only while the app is open, or also in the background / when closed? → A: in
  the app while it is open (any page), and with a system notification while the app runs in the background. Nothing
  is delivered while the app is closed; at the next start, alerts whose condition is met by the current price trigger
  then.
- Q: How are alerts related to drawings? → A: an alert belongs to a drawing: any horizontal line or trend line can
  carry an alert. A trend line's alert level moves with the line over time.
- Q: Does an alert trigger once or every time? → A: the owner chooses per alert: "once" (then it stops and can be
  turned on again) or "every time" the price crosses the line.
- Q (design confirmation): own Android notification code or a plugin? → A: the `flutter_local_notifications` plugin on
  Android; the web keeps its own browser notification code (the plugin has no web support).
- Q (implementation, T002, 2026-11-25): the resolved plugin version 23.0.4 does support the web (through
  `flutter_local_notifications_web` and its own service worker); use it on the web too, or keep own code? → A: the
  plugin on the web too; no own browser notification code, `web` stays a transitive dependency. The plugin needs
  `compileSdk` 37 → A: set `compileSdk = 37` (Gradle installs the platform).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Mark a price level on the chart (Priority: P1)

The owner looks at a chart and wants to mark a support or resistance level. They choose the horizontal line tool and
tap the chart at the price they want; a horizontal line across the whole price pane appears at that price, with the
price shown on the price axis. They can drag the line to another price, and delete it. The line belongs to the
symbol: it shows on every interval of that symbol, stays where it was after zooming, scrolling or a restart, and is
not shown on other symbols.

**Why this priority**: a horizontal level is the most used drawing, the simplest to place, and the natural anchor for a
price alert (US3).

**Independent Test**: on BTCUSDT 1h, add a horizontal line at about 51 000, switch to 4h, restart: the line is at the
same price on both intervals; open ETHUSDT: no line.

**Acceptance Scenarios**:

1. **Given** a chart without drawings, **When** the owner chooses the horizontal line tool and taps the price pane at
   51 000, **Then** a horizontal line appears at 51 000 (snapped to the price precision shown on the axis) and its
   price is labelled on the price axis.
2. **Given** a horizontal line, **When** the owner drags it to 52 000, **Then** it follows the finger and stays at
   52 000 after release.
3. **Given** a horizontal line, **When** the owner selects it and deletes it, **Then** it disappears and does not come
   back after a restart.
4. **Given** a horizontal line on BTCUSDT 1h, **When** the owner switches to 1d or restarts the app, **Then** the line
   is at the same price; ETHUSDT shows no line.
5. **Given** a horizontal line outside the visible price range, **When** the owner zooms or scrolls, **Then** the
   visible range is not changed to include it (the line shows only when its price is in range).
6. **Given** no drawing tool is chosen, **When** the owner drags, pinches or long-presses the chart, **Then** the
   chart pans, zooms and shows the crosshair exactly as today.

---

### User Story 2 - Draw a trend line (Priority: P2)

The owner wants to draw a trend line through two swing points. They choose the trend line tool and set two points on
the price pane (tap the first point, then the second); a straight line joins them. Each point is tied to a moment in
time and a price, so the line stays on the same candles when the owner zooms, scrolls or switches the interval. They
can move either end or the whole line, and delete it. Like horizontal lines, trend lines belong to the symbol and
are kept after a restart.

**Why this priority**: trend lines are the second basic drawing; they need two points and time anchoring, so they come
after the horizontal line.

**Independent Test**: on BTCUSDT 1h draw a trend line between two candle lows, zoom out and switch to 4h: the line
still passes through the same moments and prices; restart: unchanged.

**Acceptance Scenarios**:

1. **Given** the trend line tool, **When** the owner taps a first point and then a second point on the price pane,
   **Then** a line joins the two points; while placing the second point a preview line follows the finger.
2. **Given** a trend line, **When** the owner drags one end, **Then** only that end moves; **When** they drag the middle
   of the line, **Then** the whole line moves, keeping its slope in time and price.
3. **Given** a trend line drawn on 1h, **When** the owner switches to 4h or 1d, **Then** each end is at the same moment
   and price (on a coarser interval it may fall inside a candle rather than on its start).
4. **Given** a trend line with one end in the empty area right of the newest candle, **When** new candles arrive,
   **Then** the end stays at its moment and price.
5. **Given** a trend line, **When** the owner selects it and deletes it, **Then** it disappears permanently.
6. **Given** the owner starts a trend line and then cancels (chooses no tool, or leaves the chart) before setting the
   second point, **Then** no line is created.

---

### User Story 3 - Be told when the price reaches a line (Priority: P3)

The owner wants to know when a market reaches a level without watching the chart. On any horizontal line or trend
line they turn on an alert and choose how often it fires: "once" or "every time". When the live price reaches the
line, they are told which symbol, which line and the current price: inside the app while it is open (on any page),
and with a system notification while the app runs in the background. A trend line's alert follows the line, so the
level changes over time. All alerts of all symbols are listed with their state and can be turned off, switched
between "once" and "every time", or deleted (deleting the line deletes its alert). Alerts are kept after a restart;
while the app is closed nothing is delivered, and at the next start an alert whose condition the current price
meets triggers then.

**Why this priority**: alerts build on live prices (005) and on the drawings of US1 and US2; they are the most
complex part (delivery, notification permission, state), so they come last.

**Independent Test**: on BTCUSDT draw a horizontal line 1 000 above the current price and turn on a "once" alert;
push a live price above it: the owner is told once with the symbol and price and the alert shows as triggered;
restart: the alert and its state are kept. Put the app in the background and repeat with a second line: a system
notification appears.

**Acceptance Scenarios**:

1. **Given** BTCUSDT at 50 000 and a horizontal line at 51 000 with a "once" alert, **When** a live price of 51 000 or
   more arrives, **Then** the owner is told "BTCUSDT reached 51 000" with the current price, the alert is marked
   triggered and does not fire again until the owner turns it on again.
2. **Given** BTCUSDT at 50 000 and a horizontal line at 49 000 with an alert, **When** a live price of 49 000 or less
   arrives, **Then** the alert fires (the side to watch is decided by the first live price off the line after the
   alert is turned on: 50 000 is above the line, so a fall to the line fires it).
3. **Given** a line with an "every time" alert, **When** the price crosses the line upwards, later back downwards and
   later upwards again, **Then** the owner is told at each crossing, but at most once per minute for that alert.
4. **Given** a trend line rising from 50 000 to 52 000 over a day with an alert, **When** the live price reaches the
   line's level at that moment (for example 51 000 at midday), **Then** the alert fires; beyond the line's later end
   the level continues along the same slope.
5. **Given** the app runs in the background (another app or another browser tab in front) and notifications are
   allowed, **When** an alert fires, **Then** a system notification shows the symbol, the line's price and the current
   price; opening it shows the app. **Given** notifications are not allowed, **Then** the alert is shown in the app
   the next time it is in front, and the alert list says that notifications are off.
6. **Given** alerts on several symbols, **When** the owner opens the alert list, **Then** they see for each: symbol,
   line type, level, "once" / "every time", state (waiting / triggered / off), and can turn it on or off, change how
   often it fires, open the chart of that symbol, or delete the alert.
7. **Given** an alert on a symbol that is not in the watchlist and whose chart is not open, **When** its line is
   crossed, **Then** it still fires (alerts do not depend on the watchlist or the open chart).
8. **Given** a line with an alert, **When** the owner opens that symbol's chart, **Then** the line is drawn in the alert
   style with an alert mark, distinguishable from a line without an alert.
9. **Given** waiting alerts and the app was closed, **When** the app starts and the current price is on the alert's
   side of its line, **Then** the alert fires once at start.

---

### Edge Cases

- A drawing tool is chosen and the owner switches the interval or leaves the chart: the tool is put away; an
  unfinished trend line is discarded.
- Two drawings overlap at the tapped point: the one drawn last is selected.
- Many drawings on one symbol (for example 50): the chart stays smooth while panning and zooming.
- The price precision of a symbol (for example 0.000123): a horizontal line snaps to the price precision shown on the
  axis, never to a coarser step.
- The live connection drops while alerts are waiting: a crossing that happened while disconnected is detected from the
  first price after reconnecting (a price on the other side of the level triggers the alert).
- An alert turned on while the price is exactly on its line: it waits until the price is clearly on one side (the
  first price off the line decides the side to watch).
- A line with an alert is moved: the side to watch is decided again from the current price; a triggered "once" alert
  stays triggered until it is turned on again.
- The line of an alert is deleted: its alert is deleted with it.
- Notifications are not allowed (Android permission refused, browser permission blocked or not asked yet): alerts
  still fire in the app; the alert list shows that notifications are off and how to allow them.
- On the web the background tab may be throttled: a notification can be late; it is never shown twice.
- A stored drawing or alert that cannot be read: it is skipped; other drawings, alerts and settings are kept.
- "Reset this chart" (007) leaves drawings and alerts untouched; drawings are removed only by deleting them.
- Removing a symbol from the watchlist keeps its drawings and alerts.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Users MUST be able to choose a drawing tool (horizontal line, trend line) on the chart page and put it
  away again; while no tool is chosen, chart gestures behave exactly as before (pan, zoom, crosshair, empty area).
- **FR-002**: Users MUST be able to place a horizontal line at a price with one tap on the price pane; the price snaps
  to the precision shown on the price axis and is labelled on the axis.
- **FR-003**: Users MUST be able to place a trend line by setting two points; each point is a moment in time and a
  price, independent of the interval.
- **FR-004**: Users MUST be able to select a drawing, move it (a horizontal line vertically; a trend line by either end
  or as a whole) and delete it.
- **FR-005**: Drawings MUST belong to one symbol, show on every interval of that symbol, stay at their moments and
  prices when zooming, scrolling, switching the interval or receiving new candles, and MUST NOT change the visible
  price range.
- **FR-006**: Drawings MUST be kept across restarts and web reloads; an unreadable stored drawing is skipped without
  losing the others or any other setting.
- **FR-007**: Users MUST be able to turn on an alert on any horizontal line or trend line, choosing "once" or "every
  time", and turn it off again; a line has at most one alert; deleting the line deletes its alert.
- **FR-008**: The level of an alert MUST be the line's price at the moment of each live price: constant for a
  horizontal line; along the line for a trend line, continuing with the same slope after its later end and not
  defined before its earlier end (no alert there).
- **FR-009**: An alert MUST watch one side, decided from the first live price off the line after it is turned on,
  moved or turned on again: it fires when a live price reaches or passes the level from that side (price ≥ level when
  the price was below; price ≤ level when it was above). A "once" alert then becomes triggered and stops; an "every
  time" alert then watches the other side and fires again at the next crossing, at most once per minute.
- **FR-010**: When an alert fires, the owner MUST be told the symbol, the line (type and level) and the current price:
  in the app while it is in front, on any page; with a system notification while it runs in the background and
  notifications are allowed. Each firing is reported once.
- **FR-011**: Alerts MUST work for any symbol, whether or not it is in the watchlist or its chart is open, as long as
  the app runs; while the app is closed nothing is delivered, and at the next start each waiting alert whose side is
  already passed by the current price fires once.
- **FR-012**: Users MUST be able to see all alerts of all symbols (symbol, line type, level, "once" / "every time",
  state waiting / triggered / off), turn each on or off, change how often it fires, open its chart and delete it; the
  list MUST say when notifications are not allowed.
- **FR-013**: A line with an alert MUST be drawn so that it is distinguishable from a line without one.
- **FR-014**: Drawings with their alerts and states MUST be kept across restarts and web reloads.
- **FR-015**: All new texts MUST be available in Traditional Chinese and English.
- **FR-016**: Existing behaviour MUST stay as it is: indicators, remembered views and "Reset this chart" (007), the
  watchlist (008) and live updates (005).

### Key Entities

- **Drawing**: something the owner drew on one symbol's chart: a horizontal line (one price) or a trend line (two
  points, each a moment in time and a price); has an identity so it can be selected, moved and deleted.
- **Alert**: belongs to one drawing; how often it fires ("once" or "every time"), its state (waiting, triggered, off),
  the side it watches and when it last fired.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The owner can place a horizontal line in at most 2 taps and a trend line in at most 3 taps from the
  chart; turning on an alert on a selected line takes at most 2 more taps.
- **SC-002**: With 50 drawings on a symbol, panning and zooming the chart stays as smooth as without drawings (no
  visible stutter; drawing the chart with 50 drawings takes at most 2 ms longer than without them).
- **SC-003**: A drawing is shown at the same price (within the axis precision) and the same moment after an interval
  switch, a zoom, a scroll and a restart, in 100 % of the checked cases.
- **SC-004**: While the app is in front, an alert is shown within 2 seconds of the first live price that reaches its
  level; in the background a notification follows within 2 seconds unless the system or browser delays the app; no
  firing is reported twice, and an "every time" alert fires at most once per minute.
- **SC-005**: After a restart, 100 % of drawings and alerts are present with their state; one unreadable stored item
  never removes any other.

## Assumptions

- Drawings and alerts are stored on the device, like the other settings; there is no account, sync or server, so
  nothing can be delivered while the app is closed.
- The two drawing types of the roadmap are in scope (horizontal line, trend line); other tools (rays, channels,
  Fibonacci, text) and drawing styles (colour, width) are out of scope; drawings use one fixed style, and a different
  one for lines with an alert.
- Alerts compare against the live last price of the symbol (the same price the watchlist shows); there are no
  conditions on indicators or percentages.
- A trend line is drawn as a segment between its two points; only its alert level continues after the later end.
- Drawing tools are offered on the price pane only, not on sub-panes (volume, RSI, ...).
- The time of a point is stored as a moment, so it is independent of the interval; on a coarser interval it is drawn
  inside the candle that contains it.
- The owner is asked for notification permission the first time an alert is turned on, not at app start; the
  "in the background" case means the app is still running (Android: not swiped away; web: the tab is open).
- Watching alerts needs live prices of the symbols that have alerts, also when they are not in the watchlist and no
  chart is open.
