# Research: Chart Drawings and Price Alerts

Feature: [spec.md](spec.md) · Plan: [plan.md](plan.md)

Each decision records what was chosen, why, and what else was considered. "Dn" is referenced from the plan, the data
model and the contract.

## Decision 1: What a drawing is

- **Decision**: a `Drawing` is either a `HorizontalLine(price)` or a `TrendLine(a, b)` where each point is a
  `ChartPoint(time, price)`; `time` is a UTC moment (milliseconds), not a candle index. Each drawing has an id `d<n>`
  unique within its symbol (generated, never reused while the drawing exists) and an optional `Alert`.
- **Rationale**: a moment is independent of the interval (FR-003, FR-005), unchanged by new candles and by a different
  candle count after a reload; the same idea as the 007 `RememberedView.lastTime`.
- **Alternatives considered**: candle index (shifts with new candles and differs per interval); one drawing list per
  chart (symbol + interval) (the spec wants drawings on every interval).

## Decision 2: Storage

- **Decision**: one key per symbol, `drawings.<SYMBOL>`: `{"v":1,"drawings":[{"id":"d1","type":"hline","price":51000,
  "alert":{...}}, {"id":"d2","type":"trend","a":{"t":..., "p":...},"b":{...}}]}`. The alert and its state are stored
  inside its drawing. `AppState.load()` reads every `drawings.*` key (the alert monitor needs the alerts of all
  symbols at start). An unreadable key gives no drawings for that symbol; an unreadable entry inside it is skipped.
- **Rationale**: same per-symbol pattern as `setup.<SYMBOL>` (007), so one symbol's write never touches others; an alert
  cannot outlive its drawing (FR-007, deleting the line deletes the alert).
- **Alternatives considered**: one global `drawings` key (every move rewrites all symbols); a separate `alerts` key
  (two keys to keep consistent).

## Decision 3: Chart geometry shared by painting and gestures

- **Decision**: a pure `ChartFrame` in `lib/widgets/chart_frame.dart` computed from candles, overlays, bands, the
  viewport and the size: price range (`lo`, `hi`, the same 6 % padding as today), `yOf(price)` / `priceAt(y)`,
  `xOfIndex(i)` and the fractional index ↔ moment mapping `xOfTime(t)` / `timeAt(x)`. Between candle starts the time
  is interpolated; before the first and after the newest candle it is extrapolated with the interval length (so the
  empty area of 005 has times). `CandleChartPainter` uses it instead of its local `yOf` / `xOf`; `_CandleChartState`
  uses the same frame for hit tests and placing. Drawings are not part of the price range (FR-005).
- **Rationale**: one mapping means a line is hit exactly where it is drawn; the frame is testable without a canvas
  (Constitution II).
- **Alternatives considered**: duplicating the range computation in the gesture code (drifts); the painter reporting
  its range back through a callback (state changes during paint).

## Decision 4: Gestures with drawings

- **Decision**: `CandleChart` gains `drawings`, `tool` (`DrawingTool?`: `hline`, `trend`), `selectedDrawingId` and
  callbacks `onPlace`, `onSelect`, `onMove`. With a tool: a tap on the price pane places a horizontal line, or the
  first / second point of a trend line (a preview follows the pointer between them); the tool is put away after the
  drawing is placed. Without a tool: a tap selects the drawing under the pointer (within 12 logical pixels, the one
  drawn last wins) or clears the selection; a drag that starts on the selected drawing moves it (on an end of a trend
  line: that end only), otherwise it pans as today; pinch, wheel and long-press crosshair are unchanged. A horizontal
  line's price snaps to the axis precision (`snapPrice`, D11).
- **Rationale**: FR-001 (gestures unchanged without a tool), FR-004; selecting first avoids moving a line by accident
  while panning.
- **Alternatives considered**: long press to start drawing (conflicts with the crosshair); drag to draw a trend line in
  one gesture (conflicts with panning on touch).

## Decision 5: Chart page controls

- **Decision**: a row under the interval chips: tool buttons `Key('tool-hline')`, `Key('tool-trend')` (toggle, the
  chosen one highlighted); while a drawing is selected also `Key('drawing-alert')` (opens a small sheet: off / once /
  every time) and `Key('drawing-delete')`. Switching the interval or leaving the page puts the tool away and drops an
  unfinished trend line; the selection is cleared on an interval switch.
- **Rationale**: SC-001 (2 taps for a horizontal line, 3 for a trend line, 2 more for an alert); every action reachable
  without precise gestures, testable by key.

## Decision 6: Alert evaluation (pure)

- **Decision**: `lib/models/alert.dart`: `Alert { repeat: AlertRepeat (once / everyTime), state: AlertState (waiting /
  triggered / off), watching: AlertSide? (rising = the price was below and is watched to reach the level from below;
  falling = the reverse; null = not decided yet), lastFired: DateTime? }`. Pure functions:
  - `alertLevel(Drawing, DateTime at)` → `double?`: the price for a horizontal line; along the trend line (linear in
    time), continuing after the later point, `null` before the earlier point;
  - `evaluateAlert(Alert, double level, double price, DateTime now)` → `(bool fired, Alert next)`: off / triggered never
    fire; with `watching == null` the first price off the level decides the side; rising fires at `price >= level`,
    falling at `price <= level`; once → triggered; every time → the other side, and prices within 60 s after
    `lastFired` are ignored (the side is kept) so a firing is at most once per minute.
- **Rationale**: every rule of FR-008 / FR-009 is a unit test; the monitor only applies the result.
- **Alternatives considered**: deciding the side from the price when the alert is created (needs a price at that moment,
  which the chart may not have live; the first live price is always available to the monitor).

## Decision 7: Watching alerts app-wide

- **Decision**: a new `AlertMonitor` (`lib/state/alert_monitor.dart`, `ChangeNotifier`) owned by `FinChartApp` (which
  becomes a `StatefulWidget` with an optional `AlertNotifier`, so existing tests that build `FinChartApp(state:,
  repository:)` are unchanged). It listens to `AppState`; for the set of symbols with an active alert (waiting) it
  keeps one `repository.watchPrices(symbols)` subscription, resubscribing when the set changes. It is never paused when
  the app is hidden (unlike the watchlist and chart feeds), because background delivery is the point (Q1 = B). For each
  price it evaluates the alerts of that symbol, writes the new alert through `AppState.updateAlert()` (persisted) and
  delivers each firing: while the app is in front (`AppLifecycleListener`: resumed / shown) as a `SnackBar` through the
  app's `scaffoldMessengerKey`, on any page; while hidden through `AlertNotifier.show()` when notifications are
  allowed, otherwise queued and shown in the app when it is in front again.
- **Rationale**: FR-010, FR-011 (alerts work without the watchlist or the chart); one connection for all alerts; the
  watchlist and chart feeds keep their 005 pausing.
- **Alternatives considered**: evaluating inside `PriceFeed` (paused when hidden, only watchlist symbols); inside
  `CandleFeed` (only the open chart).

## Decision 8: System notifications (`flutter_local_notifications` on the web and on Android)

- **Revised during implementation** (owner, T002, 2026-11-25): the version resolved then, 23.0.4, supports the web
  through `flutter_local_notifications_web` 2.0.0 (the browser Notification API shown through the plugin's own service
  worker, registered at run time; no HTML change). The owner chose the plugin on the web as well, so there is no own
  browser notification code and `web` stays a transitive dependency (the original plan made it direct). The plugin
  needs `compileSdk` 37 and core library desugaring on Android. The original decision is kept below; its web part is
  superseded.
- **Decision** (owner, at design confirmation on 2026-11-24): an `AlertNotifier` interface (`permission()`,
  `requestPermission()`, `show(title, body, channelName)`) with `lib/data/alert_notifier.dart` choosing by conditional
  import:
  - web (superseded, see above): the browser Notification API through `package:web` (a Dart team package, already in
    `pubspec.lock` 1.1.2 as a dependency of `web_socket`; it becomes a direct dependency); `flutter_local_notifications`
    has no web support;
  - Android: the `flutter_local_notifications` plugin (one channel "Price alerts", id `price_alerts`; permission
    requested at run time on Android 13+ through the plugin's Android implementation; tapping the notification opens
    the app); the `POST_NOTIFICATIONS` permission and any Android build settings the plugin's setup guide requires
    (for example core library desugaring) are added as part of the setup task, checked against the plugin's
    documentation of the version resolved then;
  - other platforms (including `flutter test`): no notifications (`permission()` = unsupported), so nothing calls the
    plugin outside Android.
  Permission is asked the first time an alert is turned on (spec Assumptions). Tests use a `FakeAlertNotifier`.
- **Rationale**: the owner preferred a widely used plugin for Android over own Kotlin code, for its handling of
  Android versions and device differences (Constitution IV: a stated reason for a third-party package). The web part
  stays own code because the plugin does not cover it. No Kotlin is written for this feature.
- **Alternatives considered**: an own `MethodChannel` in `MainActivity.kt` with the platform `NotificationManager`
  (about 60 lines of Kotlin, no new package; proposed first, not chosen by the owner); no system notifications
  (rejected by Q1 = B).
- **Limits**: Android may stop a background app's network or the process (no foreground service, out of scope); a
  hidden browser tab may be throttled. Delivery in the background is therefore best effort (SC-004 says so).

## Decision 9: Start and reconnect

- **Decision**: no extra price fetch. The persisted `watching` side makes the first live price after a start or a
  reconnect fire an alert whose level was passed meanwhile (FR-011 "fires once at start").
- **Rationale**: the miniTicker stream delivers a price about every second; the side is the memory of "which side the
  price was on".

## Decision 10: The alert list

- **Decision**: a new page `AlertsScreen` on a named route `/alerts` (`AlertsRoute`, survives a web reload), opened from
  a bell button `Key('alerts-button')` in the watchlist and chart app bars. One row per drawing with an alert, all
  symbols, sorted by symbol: symbol, line type, level now, once / every time, state; a switch (on / off), a menu (once
  / every time, open chart, delete alert). A banner when notifications are not allowed (with a button that asks again
  where the platform allows it).
- **Rationale**: FR-012; a named route because it is a page of its own, per CLAUDE.md "Navigation".

## Decision 11: Price snapping

- **Decision**: `snapPrice(double)` in `lib/util/format.dart` rounds to the decimals `formatPrice()` shows for that
  price (2 at ≥ 100, 4 at ≥ 1, else 6).
- **Rationale**: the edge case "never to a coarser step"; the axis label and the stored price agree.

## Decision 12: Verification

- **Decision**: unit tests for `ChartFrame`, `alertLevel`, `evaluateAlert`, `snapPrice`, the drawing JSON and hit tests;
  store and `AppState` tests with mock preferences; `AlertMonitor` tests with `FakeRepository.enableLive()`, a fake
  notifier and a simulated lifecycle; widget flows for placing, moving, deleting, alerts in front and the alert list.
  The plugin on Android and on the web is verified by hand (quickstart).
