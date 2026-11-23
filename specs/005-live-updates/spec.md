# Feature Specification: Live Updates

**Feature Branch**: `005-live-updates`

**Created**: 2026-11-21

**Status**: Draft

**Input**: User description: "Live updates over WebSocket: update the last candle on the chart and the watchlist prices in real time (roadmap item 1)." Added by the owner on 2026-11-21: "Add US4: the chart can be moved to the right; where there is no data nothing is drawn, only the grid lines are kept." Added by the owner on 2026-11-23: "Add a script under scripts/ that starts an Android emulator, telling Windows and Linux apart automatically" (US5; under WSL the Windows emulator is started; start only, no adb link; on Linux missing parts are reported, not installed). Revised by the owner on 2026-11-23 after F5 in VS Code launched the web app instead of debugging on the emulator: under WSL the Linux emulator of the WSL SDK is used (shown through WSLg), and F5 starts it and waits for it (option B). Extended by the owner on 2026-11-23: F5 step debugging must work both on a physical device and on the emulator, as separate launch configurations if one cannot serve both.

## User Scenarios & Testing *(mandatory)*

Today the chart and the watchlist show a snapshot: candles and prices are loaded once when a page opens
and change only when the user pulls to refresh, taps the refresh button or switches the interval. With
this feature both pages follow the market by themselves while they are open, the way a trading app is
expected to behave. In addition, the chart can be dragged past the newest candle to leave empty room on
its right (story 4). The user is anyone watching a symbol in the app, on Android or in a web browser.

### User Story 1 - The chart follows the market (Priority: P1)

The user opens the chart of a symbol and leaves it open. The newest candle keeps moving with the
market: its close, high, low and volume change as trades happen, and when the interval ends a new
candle starts on the right. The indicators that depend on the newest candle (moving averages,
Bollinger Bands, volume, Delta/CVD, RSI, MACD) and the values in the legends move with it. The user can
keep scrolling, zooming and using the crosshair while this happens; live updates never throw away what
the user is looking at.

**Why this priority**: the chart is the main page of the app, and a chart that only changes on manual
refresh is the largest gap to the reference app. It is a complete improvement on its own.

**Independent Test**: With a data source that sends a sequence of changes for the newest candle and
then the first change of the next candle, open the chart and confirm that the newest candle, the price
axis label and the indicator legends show each change, that a new candle is appended at the interval
boundary, and that a scrolled-back view and an open crosshair stay where they were.

**Acceptance Scenarios**:

1. **Given** the chart of a symbol is open and aligned with the newest candle, **When** a trade changes the current candle, **Then** the newest candle's close, high, low and volume show the new values within 3 seconds of the change, and the indicators and legends are recomputed from them.
2. **Given** the chart is open, **When** the current interval ends and trading continues, **Then** the finished candle keeps its final values and a new candle appears on the right; the view stays aligned with the newest candle.
3. **Given** the user has scrolled back so the newest candle is out of view, **When** updates arrive (including a new candle), **Then** the candles in view do not move and the zoom level is kept.
4. **Given** the user holds the crosshair on a candle, **When** updates arrive, **Then** the crosshair stays on the same candle and its values refresh if that candle is the one that changed.
5. **Given** the user switches the interval or leaves the chart page, **When** updates for the previous interval or symbol still arrive, **Then** they are not shown anywhere, and the newly selected interval receives its own updates.

---

### User Story 2 - Watchlist prices follow the market (Priority: P2)

On the home page every symbol in the watchlist shows its latest price, and the price changes by itself
as the market moves. Adding a symbol makes its price follow the market as well; removing one stops it.
Pull to refresh still works.

**Why this priority**: useful on its own, but the watchlist is a quick overview; the chart is where
users watch a single market closely.

**Independent Test**: With a data source that sends price changes for some watchlist symbols, open the
home page and confirm each row shows the new price, that a newly added symbol starts updating, and that
a removed symbol's updates no longer matter.

**Acceptance Scenarios**:

1. **Given** the watchlist is shown, **When** the price of a listed symbol changes, **Then** its row shows the new price within 2 seconds, formatted as prices are formatted today.
2. **Given** the watchlist is shown, **When** the user adds a symbol, **Then** its price follows the market from then on without a manual refresh.
3. **Given** a symbol is removed from the watchlist, **When** its price changes, **Then** nothing on the page changes.
4. **Given** the watchlist is shown with live prices, **When** the user pulls to refresh, **Then** the prices are reloaded as today and live updates continue afterwards.

---

### User Story 3 - Losing and regaining the connection (Priority: P3)

The connection to the market data source drops: the phone changes network, the browser tab sleeps, or
the source closes the connection. The user can tell that the page is not live at the moment, and once
the connection is back the page catches up by itself, without gaps in the chart and without the user
having to refresh.

**Why this priority**: live updates without recovery would silently freeze after the first drop, so it
is required before the feature is complete, but it builds on stories 1 and 2.

**Independent Test**: With a data source whose live connection can be cut and restored on demand, cut
it while the chart is open, confirm the not-live indication appears, let candles pass while
disconnected, restore it, and confirm the indication disappears and the missed candles are filled in.

**Acceptance Scenarios**:

1. **Given** the chart or the watchlist is open with live updates, **When** the connection is closed or fails, **Then** within 10 seconds the page shows a small, non-blocking indication that it is not live, and the last known data stays visible (a connection that stays open but silent is handled as in Edge Cases).
2. **Given** the connection was lost, **When** it can be established again, **Then** the app reconnects by itself, retrying with growing waits capped at 30 seconds, and the indication disappears once updates flow again.
3. **Given** candles finished while the chart was disconnected, **When** the connection is back, **Then** the chart shows those candles with their correct values, with no gap and no duplicate.
4. **Given** the app is sent to the background or the browser tab is hidden, **When** it comes back to the foreground, **Then** the open page catches up and resumes live updates as in scenario 3.

---

### User Story 4 - Empty space to the right of the newest candle (Priority: P4)

Today the newest candle can be dragged no further left than the right edge of the chart. The user wants
to drag the chart further, so the newest candle moves to the left and an empty area opens on its right,
where the coming candles will appear. Nothing is drawn in the empty area (no candles, no indicator
lines, no bars) except the grid lines, which continue across it in the price pane and every sub-pane.
This gives room to see the newest candle away from the price axis and to watch new candles arrive.

**Why this priority**: an interaction improvement independent of live data; it is most useful together
with stories 1–3 (new candles fill the empty area), so it comes after them.

**Independent Test**: Open a chart, drag it to the right past the newest candle, and confirm that an
empty area appears to the right of the newest candle in every pane, with only grid lines in it, that
dragging stops at the limit, and that dragging back aligns the newest candle with the right edge again.

**Acceptance Scenarios**:

1. **Given** a chart aligned with the newest candle, **When** the user drags it to the right (moving the candles towards the left), **Then** the newest candle moves left and the area on its right stays empty except for the grid lines, in the price pane and every sub-pane.
2. **Given** the user keeps dragging, **When** the empty area reaches half of the chart width, **Then** the chart does not move further.
3. **Given** a chart with an empty area, **When** the user zooms with a pinch or the mouse wheel, **Then** the zoom works as today and the empty area never exceeds half of the chart width.
4. **Given** a chart with an empty area, **When** the user moves the crosshair into the empty area, **Then** no candle is selected there and the legends show the newest candle's values as when no crosshair is held.
5. **Given** a chart with an empty area and live updates (story 1), **When** a new candle starts, **Then** it appears in the empty area and the chart keeps the same empty area to the right of the newest candle (the view keeps following the newest candle).
6. **Given** a chart with an empty area, **When** the user switches the interval or refreshes, **Then** the view is reset as today: aligned with the newest candle, with no empty area.

---

### User Story 5 - Starting an Android emulator from the project (Priority: P5)

The developer wants to try the app on Android without a device. From the project's shell (WSL or a
Linux desktop) one script starts an emulator that the project's Flutter can debug on: the Linux emulator
of the Linux / WSL Android SDK (under WSL shown through WSLg). Pressing F5 in VS Code with the Android
configuration starts it when needed, waits until it has booted and debugs the app on it. Under WSL the
Windows emulator can still be opened for viewing. When something is missing on Linux (emulator package, an emulator
device, access to hardware acceleration), the script says what and how to fix it instead of installing.

**Why this priority**: a development tool that supports the Android validation of stories 1–4
(quickstart section 3); it does not change the app.

**Independent Test**: With fake emulator programs in a temporary SDK, run the script for each platform
and confirm which program it starts with which device, and what it reports when parts are missing.

**Acceptance Scenarios**:

1. **Given** a WSL shell with the Linux emulator, a device and KVM access, **When** the developer runs `scripts/emulator.sh`, **Then** the Linux emulator starts the first device (or the one named) in the background, shown through WSLg, and the script returns; with `--windows` the Windows SDK's emulator starts instead, for viewing only.
2. **Given** a device name that does not exist, **When** the script runs, **Then** it lists the available devices and exits with an error without starting anything.
3. **Given** a Linux desktop with the emulator package, a device and access to hardware acceleration, **When** the script runs, **Then** the Linux emulator starts the device in the background.
4. **Given** a Linux desktop where the emulator package, a device or hardware acceleration access is missing, **When** the script runs, **Then** it names every missing part with the command that fixes it, installs nothing and exits with an error.
5. **Given** any supported platform, **When** the developer runs `scripts/emulator.sh --list`, **Then** the available devices are listed.
6. **Given** VS Code with the Android emulator launch configuration, **When** the developer presses F5, **Then** the emulator is started unless one is running, the launch waits until it has booted, and the app is debugged on it, never on the web server.
7. **Given** a phone connected to WSL's adb (wireless debugging, or USB attached through usbipd) and selected in the VS Code status bar, **When** the developer presses F5 with the Android device launch configuration, **Then** the app is debugged on the phone.
8. **Given** the Android device launch configuration while the status bar selects the web server, the emulator or nothing, or no phone is connected, **When** the developer presses F5, **Then** the launch stops before starting and says how to connect or select the phone.

---

### Edge Cases

- An update arrives for a candle older than the newest one shown: it is ignored and never reorders or duplicates candles.
- An update arrives before the first load of candles has finished, or while the user is switching intervals: it is not mixed into the wrong data; the page shows a consistent state once the load completes.
- The first load fails (error page with retry as today): no live updates are shown until a load succeeds.
- A watchlist symbol has no live price yet (for example just added): it shows the last loaded price or "—" as today.
- Several updates arrive faster than the screen can usefully show: the page may show only the latest state, but the final values are always correct.
- The data source does not provide taker buy volume in its updates: Delta/CVD show "—" for the affected candle, as they do for loaded candles without it.
- Long sessions: the data source may end a live connection after many hours; this is handled like any other drop (story 3).
- A connection that stays open but delivers nothing for a long time (for example after a mobile network change, or a very quiet symbol): after 60 seconds of silence it is replaced quietly; the not-live indication appears only if the replacement fails, so a quiet market does not make it flicker.
- The user has the chart page and the watchlist in the navigation stack at the same time: only what is visible needs to be live; the page underneath catches up when it is shown again.
- A data source that offers no live updates at all: pages behave exactly as today (snapshot plus manual refresh), with no not-live indication.
- The price scale with an empty area: the price and sub-pane scales are computed from the candles in view only; the empty area does not widen them.
- A chart with fewer candles than the minimum visible count: the empty area is still limited to half of the chart width, and the candles keep their usual width.
- Time axis labels are shown for candles only; the empty area has no time labels.
- The emulator script on a platform other than WSL or Linux (macOS, Git Bash): it says the platform is not supported and exits.
- The emulator script under WSL with `--windows`: `flutter devices` in WSL does not list the Windows emulator; the script says so (connecting adb is out of scope), and `--wait` cannot be combined with it.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: While the chart page is visible, the app MUST receive changes of the newest candle for the shown symbol and interval and show them without user action.
- **FR-002**: When an interval ends, the app MUST keep the finished candle with its final values and append the next candle when its first update arrives.
- **FR-003**: Every live change MUST be reflected in all enabled indicators, their legends and the price axis, as if the candles had been loaded at that moment.
- **FR-004**: Live updates MUST NOT reset the user's zoom, scroll position or crosshair. A view aligned with the newest candle MUST stay aligned with it; a scrolled-back view MUST keep the same candles in view.
- **FR-005**: Switching the interval, opening another symbol or leaving the chart page MUST stop the previous updates; updates for a symbol or interval that is no longer shown MUST never be displayed.
- **FR-006**: While the watchlist is visible, the app MUST show live price changes for every symbol in it, including symbols added while it is visible, and MUST stop following removed symbols.
- **FR-007**: Pull to refresh on the watchlist and the refresh button on the chart MUST keep working and MUST NOT stop live updates.
- **FR-008**: When the live connection is closed or fails, the page MUST keep the last known data, show a non-blocking not-live indication in the current language within 10 seconds, and try to reconnect automatically with growing waits of at most 30 seconds between attempts. A connection that stays open but delivers nothing is replaced after 60 seconds of silence and shows the indication only if the replacement fails (Edge Cases).
- **FR-009**: After every reconnection (including the quiet replacement of a silent connection), or after returning from the background, the chart MUST fill in the candles that finished in the meantime and correct the newest one, with no gaps and no duplicates; the watchlist MUST show current prices.
- **FR-010**: Updates older than the newest shown candle MUST be ignored; they never reorder or duplicate candles (updates for another symbol or interval: FR-005).
- **FR-011**: Live updates MUST work on both target platforms, Android and Web.
- **FR-012**: Live data MUST come through the same market data source abstraction as loaded data, so another market can offer (or not offer) live updates without changing the pages; a source without live updates MUST leave the pages working as today.
- **FR-013**: The behavior MUST be testable without the network: tests drive live updates, connection loss and recovery through a fake data source.
- **FR-014**: No new setting is added; live updates are always on while a page is visible.
- **FR-015**: The user MUST be able to drag the chart so that the newest candle moves left of the right edge, opening an empty area of at most half of the chart width; drag and zoom MUST stop at that limit.
- **FR-016**: The empty area MUST contain no candles, indicator lines, bands or bars in any pane; the horizontal grid lines and pane separators MUST continue across it.
- **FR-017**: The crosshair MUST select no candle inside the empty area; the legends then show the newest candle's values.
- **FR-018**: A view with an empty area counts as following the newest candle: live updates (FR-004) MUST keep the same empty area to the right of the newest candle when a new candle is appended.
- **FR-020**: `scripts/emulator.sh` MUST detect WSL, Linux and other platforms by itself and start an emulator the project's Flutter can reach: the Linux SDK's emulator on Linux and under WSL (WSLg); under WSL `--windows` starts the Windows SDK's emulator for viewing; other platforms are reported as unsupported.
- **FR-021**: The script MUST start the first listed emulator device, or the one named on the command line, detached so it returns at once; `--list` MUST list the devices.
- **FR-022**: Before starting, the script MUST check the SDK, the emulator program, the device and (Linux) hardware acceleration access, and report every missing part with the command that fixes it; it MUST NOT install anything.
- **FR-023**: The script MUST NOT change the adb or network setup (no connection of WSL's adb to the Windows emulator, no WSL networking change).
- **FR-026**: `scripts/android_device.sh` MUST list the physical devices WSL's / Linux's adb sees, pair and connect a phone for wireless debugging (remembering the address), attach a USB device to WSL through usbipd when it is installed, and report states that block debugging (`unauthorized`, `no permissions`, `offline`) with their fixes; it MUST NOT install anything.
- **FR-027**: A separate VS Code launch configuration MUST debug on the physical device selected in the status bar, with a pre-launch check that stops the launch when the selection is not a ready physical device.
- **FR-025**: `scripts/emulator.sh --wait` MUST make an emulator ready for debugging (start it unless one is running, wait until adb reports it booted, time out with an error), and the VS Code Android launch configuration MUST use it as its pre-launch task and target only emulator devices.
- **FR-024**: The script's behavior MUST be testable without an emulator: platform and paths can be overridden, and a dry run prints the start command.
- **FR-019**: Loads (opening the chart, switching the interval, manual refresh) MUST reset the view to aligned with the newest candle with no empty area, as today. Catching up after reconnecting or returning from the background is not a load in this sense and MUST keep the view (FR-004).

### Key Entities

- **Candle update**: a change of one candle of a symbol and interval: start time, open, high, low, close, volume, taker buy volume when available, and whether the candle is finished. Applied to the shown candles by start time: same start time as the newest → replace it; later → append; earlier → ignore.
- **Price update**: the latest price of one symbol at a point in time.
- **Chart view**: what part of the candles is shown: the number of visible candles and the position of the newest candle, which may now leave an empty area of up to half of the chart width to its right. Kept only while the page is open; not stored.
- **Live connection state**: whether a page is currently receiving updates (live, connecting / reconnecting, not available). Shown to the user only as the not-live indication; not stored.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With the chart open and a stable connection, a change in the market appears on the newest candle within 3 seconds in at least 95% of updates during a 10-minute observation (the source pushes candle changes every 2 seconds).
- **SC-002**: Over a 1-hour session with the chart open on a short interval, the shown candles match a freshly loaded chart of the same symbol and interval exactly (no gap, no duplicate, same values for finished candles).
- **SC-003**: After a connection drop of up to 5 minutes, the page is live again within 30 seconds of the network returning and shows no missing candles, without any user action.
- **SC-004**: During continuous updates the user can scroll, zoom and hold the crosshair with no visible jump of the candles in view.
- **SC-005**: Watchlist rows show price changes within 2 seconds, for watchlists of up to 50 symbols.
- **SC-006**: Existing behavior is preserved: every existing automated test still passes, and the new behavior (stories 1–4 and the edge cases above) is covered by automated tests that run without the network.
- **SC-008**: Under WSL on the owner's machine, after the one-time setup the script prints (emulator package, system image, AVD, kvm group), F5 with the Android configuration debugs the app on the Linux emulator without other commands; every platform branch and missing-part report is covered by `scripts/test_emulator.sh`, run by `scripts/check.sh`.
- **SC-007**: The user can open an empty area of up to half of the chart width in one continuous drag and close it again in one drag back, on both Android and Web, with nothing but grid lines drawn in it.

## Assumptions

- The data source remains Binance public market data without an API key; it offers a public live stream of candle and price changes (the project notes already name the stream address). Its candle updates include taker buy volume.
- Only pages in view need to be live; the watchlist underneath an open chart, or a page in the background, catches up when it becomes visible again (FR-009) instead of staying connected.
- Candle times stay in UTC as today; the interval boundaries are those of the data source.
- No visual effect for price changes (such as flashing a row green or red) and no change percentage are part of this feature; the change percentage is roadmap item 4.
- The not-live indication is a small element in the page, not a dialog or a blocking banner; its exact look is decided in the plan.
- Indicator settings, pane order and the language setting are unchanged; nothing new is stored.
- Mobile data usage of live updates is acceptable for the target users; therefore no setting to turn them off (FR-014).
- The chart's existing rule that new candle data resets the view applies to loads (opening the page, switching interval, manual refresh); live updates are exempt from it (FR-004).
- The empty area limit of half of the chart width is a default chosen for this spec (the owner did not name one); the empty area is not remembered between visits (remembering the visible range is roadmap item 3).
- "Grid lines" are the ones the chart draws today: the horizontal price grid lines, the sub-pane level and zero lines, and the pane separators. No vertical grid lines are added.
