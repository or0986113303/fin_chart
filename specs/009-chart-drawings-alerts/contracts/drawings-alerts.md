# Contract: Chart Drawings and Price Alerts

Feature: [../spec.md](../spec.md) · Data model: [../data-model.md](../data-model.md) · Decisions: [../research.md](../research.md)

The interfaces between the parts this feature adds or changes. Tests are written against them.

## Pure functions

| Function | File | Contract |
| --- | --- | --- |
| `alertLevel(Drawing d, DateTime at)` → `double?` | `lib/models/alert.dart` | data-model "Alert" |
| `evaluateAlert(Alert a, double level, double price, DateTime now)` → `({bool fired, Alert next})` | `lib/models/alert.dart` | D6; `Alert.quietPeriod` = 60 s (in `lib/models/alert.dart`, so the model never depends on `lib/state/`) |
| `nextDrawingId(Iterable<Drawing>)` → `String` | `lib/models/drawing.dart` | `d<max+1>`, `d1` for none |
| `hitDrawing(List<Drawing>, Offset p, ChartFrame f, {double tolerance = 12})` → `({String id, int? end})?` | `lib/widgets/chart_frame.dart` | the last drawn within tolerance; `end` 0 / 1 for a trend line end, `null` for the line body |
| `snapPrice(double)` → `double` | `lib/util/format.dart` | D11 |

## CandleChart (`lib/widgets/candle_chart.dart`)

New optional parameters (all default to "no drawings", so existing callers are unchanged):

```dart
final List<Drawing> drawings;               // default const []
final DrawingTool? tool;                    // null: gestures as today
final String? selectedDrawingId;
final Duration interval;                    // for times past the newest candle; default 1 day
final void Function(Drawing placed)? onPlace;      // id is '' (AppState.addDrawing assigns a d<n> id)
final void Function(String? id)? onSelect;
final void Function(Drawing moved)? onMove;        // at the end of a drag
```

`CandleChartPainter` gains the matching optional parameters (defaults: no drawings), so it can be tested on its own
(T022a):

```dart
final List<Drawing> drawings;               // default const []
final String? selectedDrawingId;
final Drawing? preview;                     // the unfinished trend line while placing
final Duration interval;                    // default 1 day
```

- Placing: `hline` places on one tap; `trend` on the second tap (preview after the first); taps outside the price pane
  do nothing.
- Painting: drawings in the price pane, clipped; the selected one with handles; a line with an alert (`state` waiting)
  dashed with a bell mark on the price axis label; triggered / off alerts are drawn like plain lines with a hollow
  mark. Drawings never change the price range.

## ChartScreen (`lib/screens/chart_screen.dart`)

- Row under the interval chips: `Key('tool-hline')`, `Key('tool-trend')` (toggle); with a selection also
  `Key('drawing-alert')` and `Key('drawing-delete')`.
- Alert sheet (`Key('drawing-alert')`): `Key('alert-off')`, `Key('alert-once')`, `Key('alert-every')`, the current one
  checked; choosing once / every time asks for notification permission the first time (`AlertMonitor`).
- App bar: `Key('alerts-button')` opens `/alerts`.
- An interval switch or leaving the page clears the tool, an unfinished trend line and the selection.

## AlertsScreen (`lib/screens/alerts_screen.dart`, route `/alerts`)

- `AppRoute.parse('/alerts')` → `AlertsRoute`; `FinChartApp._buildRoute` builds it; initial stack `/` then `/alerts`.
- One row per drawing with an alert: `Key('alert-row-<SYMBOL>-<id>')`, a `Switch` `Key('alert-switch-<SYMBOL>-<id>')`,
  a menu `Key('alert-menu-<SYMBOL>-<id>')` with `Key('alert-menu-once')`, `Key('alert-menu-every')`,
  `Key('alert-menu-chart')`, `Key('alert-menu-delete')`.
- Empty: `AppStrings.noAlertsHint`. Notifications not allowed: banner `Key('notifications-off')` with
  `Key('notifications-allow')` where `requestPermission()` can ask.

## AlertMonitor (`lib/state/alert_monitor.dart`)

```dart
AlertMonitor({required AppState state, required MarketRepository repository,
    required AlertNotifier notifier, DateTime Function()? now});
// The 60 s quiet period of "every time" alerts is Alert.quietPeriod (models), applied by evaluateAlert().
Set<String> get symbols;                 // symbols with a waiting alert
NotificationPermission get notificationPermission;
Stream<AlertFiring> get firings;         // in-app delivery (FinChartApp shows a SnackBar)
void setInFront(bool inFront);           // from FinChartApp's AppLifecycleListener
Future<NotificationPermission> ensurePermission();  // called when an alert is turned on
void dispose();
```

- `AlertFiring { symbol, drawingId, kind (hline / trend), level, price, time }`.
- In front: each firing goes to `firings`. Hidden: `notifier.show(title, body)` when permission is granted; otherwise
  the firing is kept and emitted on `firings` when `setInFront(true)` is called. Each firing is delivered exactly once.
- Texts of notifications from `AppStrings.forLanguage(state.language)`: `alertTitle(symbol)`,
  `alertBody(level, price)` with values already formatted by `formatPrice()`, channel name `alertChannelName`.
- Never paused by visibility; cancels its subscription when `symbols` becomes empty and on `dispose()`.

## AlertNotifier (`lib/data/alert_notifier.dart`)

```dart
enum NotificationPermission { granted, denied, notAsked, unsupported }
abstract interface class AlertNotifier {
  Future<NotificationPermission> permission();
  Future<NotificationPermission> requestPermission();
  Future<void> show(String title, String body, String channelName);
}
class UnsupportedAlertNotifier implements AlertNotifier { ... }   // permission() = unsupported, show() does nothing
AlertNotifier platformAlertNotifier();   // conditional import: web / io selector
```

Revised in T002 (owner, 2026-11-25): `flutter_local_notifications` 23 supports the web, so both platforms use the plugin
and there is no own browser code.

`lib/data/alert_notifier_plugin.dart` (`PluginAlertNotifier`): `flutter_local_notifications` initialised once (lazily,
on the first call), `show()` with a new notification id per firing; tapping opens / focuses the app.
- Web (selected by `lib/data/alert_notifier_web.dart`): permission from the plugin's web implementation
  (`permissionStatus`: granted, denied, default → `notAsked`), `requestPermission()` through
  `requestNotificationsPermission()` (only from a user action: turning an alert on, or the banner button); the plugin
  shows the notification through its own service worker.
- Android (selected by `lib/data/alert_notifier_io.dart` when `Platform.isAndroid`; other io platforms, including
  `flutter test`, get `UnsupportedAlertNotifier`): channel id `price_alerts` named by the `channelName` argument
  (`AppStrings.alertChannelName`), `permission()` from `areNotificationsEnabled()` (`notAsked` until a request in this
  process returned false, then `denied`), `requestPermission()` through `requestNotificationsPermission()` on Android 13+.
  Manifest: `android.permission.POST_NOTIFICATIONS`; Gradle: `compileSdk = 37`, core library desugaring
  (`desugar_jdk_libs` 2.1.4), `multiDexEnabled`.

## FinChartApp (`lib/app.dart`)

`FinChartApp({required AppState state, required MarketRepository repository, AlertNotifier? notifier})` becomes a
`StatefulWidget`; it owns the `AlertMonitor` (with `notifier ?? platformAlertNotifier()`; under `flutter test`, which
is neither web nor Android, the platform notifier is `unsupported` and does nothing, so existing tests need no
notifier), a `scaffoldMessengerKey`, and an
`AppLifecycleListener` forwarding to `setInFront`. A firing shows a `SnackBar` `Key('alert-snackbar')` with
`AppStrings.alertFired(symbol, level, price)` and an action `Key('alert-snackbar-open')` (`AppStrings.openChart`,
added in T032) that opens the symbol's chart through the app's `navigatorKey`.

## AppStrings (`lib/l10n/app_strings.dart`; zh-Hant and en, FR-015)

| Member | Use |
| --- | --- |
| `toolHorizontalLine`, `toolTrendLine`, `deleteDrawing` | tool buttons and delete tooltip |
| `alert`, `alertOff`, `alertOnce`, `alertEveryTime` | alert sheet and menu |
| `alerts`, `noAlertsHint` | alert list title, empty list |
| `alertStateWaiting`, `alertStateTriggered`, `alertStateOff` | state labels |
| `horizontalLine`, `trendLine` | line type in the list |
| `openChart`, `deleteAlert` | list menu |
| `notificationsOff`, `allowNotifications` | banner |
| `alertChannelName` | Android notification channel name |
| `alertTitle(String symbol)`, `alertBody(String level, String price)`, `alertFired(String symbol, String level, String price)` | notification and SnackBar |

## SettingsStore (`lib/data/settings_store.dart`)

`Future<Map<String, List<Drawing>>> loadDrawings()` (every `drawings.*` key; unreadable skipped) and
`Future<void> saveDrawings(String symbol, List<Drawing> drawings)` (removes the key when the list is empty).
