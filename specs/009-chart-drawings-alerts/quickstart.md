# Quickstart: Chart Drawings and Price Alerts

Feature: [spec.md](spec.md) · Contract: [contracts/drawings-alerts.md](contracts/drawings-alerts.md)

## Prerequisites

- `scripts/check.sh` passes on the branch.
- Web: `flutter run -d web-server --web-port 8080`, open http://localhost:8080 in a Windows browser.
- Android (steps 9–10): the Linux emulator (`scripts/emulator.sh --wait`) or a phone (`scripts/android_device.sh`),
  VS Code configuration "Android emulator (debug)" or "Android device (debug)"; Android 13 or later for the
  permission prompt.

## Automated checks

`scripts/check.sh` runs, among the others:
- `test/models/drawing_test.dart`, `test/models/alert_test.dart` (levels, evaluation, JSON);
- `test/widget/chart_frame_test.dart` (price / time mapping, hit tests);
- `test/widget/candle_chart_paint_test.dart` (SC-002: at most 2 ms more per `paint` with 50 drawings);
- `test/data/settings_store_test.dart` (`drawings.*`), `test/state/app_state_test.dart` (drawing mutators);
- `test/state/alert_monitor_test.dart` (subscription set, firing once, in front / hidden, permission, queue);
- `test/widget/app_flow_test.dart` groups `drawings`, `trend lines` and `alerts`.

## Manual validation

Supplement only (Constitution II): every step is covered by automated tests. Drawing, gesture, alert and alert-list
behaviour: `test/models/`, `test/state/` (drawings, alerts, `AlertMonitor`) and `test/widget/app_flow_test.dart`. What
`flutter test` cannot reach runs in `scripts/integration_test.sh` (014): the notification wrapper in the groups
`notifier-device` (Android channel `price_alerts`, steps 5 and 9) and `notifier-web` (browser notifications, step 8),
the platform selectors in `app`, the live Binance prices in `market`.

1. **Horizontal line** (US1): BTCUSDT 1h → `tool-hline` → tap the price pane: a line with its price on the axis;
   drag it; switch to 4h and 1d: same price; ETHUSDT: no line; reload the page: still there.
2. **Gestures unchanged** (FR-001): without a tool, pan, pinch / wheel zoom, long-press crosshair and the empty area
   behave as before; tapping a line selects it (handles), tapping elsewhere clears the selection.
3. **Trend line** (US2): `tool-trend` → tap two candle lows: a line joins them; drag one end, then the middle; zoom
   out, switch to 4h: the line still passes through the same moments and prices; reload: unchanged.
4. **Delete** : select a line → `drawing-delete`: gone after a reload.
5. **Alert once** (US3 scenario 1): a horizontal line just above the live BTCUSDT price → `drawing-alert` →
   `alert-once` (allow notifications when the browser asks): the line becomes dashed with a bell; when the price
   reaches it, a SnackBar appears (on any page, try the watchlist) and the alert list shows "triggered".
6. **Alert every time** (scenario 3): a line inside the current range of a fast symbol, `alert-every`: a SnackBar at
   each crossing, not more often than once a minute.
7. **Trend line alert** (scenario 4): a rising trend line ending just below the price, `alert-once`: fires when the
   extended line meets the price.
8. **Background on the web** (scenario 5): switch to another tab with a waiting alert near the price: a browser
   notification appears; with notifications blocked, the SnackBar appears when you come back and the alert list shows
   the `notifications-off` banner.
9. **Background on Android**: turn on an alert (the permission prompt appears once), press Home: a system
   notification appears when the alert fires; tapping it opens the app.
10. **Alert list** (scenario 6, FR-012): bell button → every alert of every symbol; switch one off and on, change once /
    every time, open its chart, delete the alert (the line stays).
11. **Start after closing** (scenario 9): set a "once" alert just above the price, close the app, wait until the price
    is above, open the app: the alert fires once at start.
12. **Update from an earlier version**: start with settings of 008: no drawings, no alerts, everything else unchanged.
