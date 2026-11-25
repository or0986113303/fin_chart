import 'alert_notifier_io.dart'
    if (dart.library.js_interop) 'alert_notifier_web.dart';

/// Whether the app may show system notifications.
enum NotificationPermission {
  granted,
  denied,

  /// Not asked yet; [AlertNotifier.requestPermission] can ask.
  notAsked,

  /// The platform has no notifications for the app (tests, desktop).
  unsupported,
}

/// System notifications of fired alerts (contracts "AlertNotifier").
abstract interface class AlertNotifier {
  Future<NotificationPermission> permission();

  /// Asks the user where the platform allows it; call it only from a user
  /// action (browsers refuse other requests).
  Future<NotificationPermission> requestPermission();

  /// Shows one notification; [channelName] names the Android channel in the
  /// app language.
  Future<void> show(String title, String body, String channelName);
}

/// A platform without notifications: nothing is asked or shown.
class UnsupportedAlertNotifier implements AlertNotifier {
  const UnsupportedAlertNotifier();

  @override
  Future<NotificationPermission> permission() async =>
      NotificationPermission.unsupported;

  @override
  Future<NotificationPermission> requestPermission() async =>
      NotificationPermission.unsupported;

  @override
  Future<void> show(String title, String body, String channelName) async {}
}

/// The notifier of the platform the app runs on: the plugin on the web and
/// on Android, [UnsupportedAlertNotifier] elsewhere (including `flutter
/// test`).
AlertNotifier platformAlertNotifier() => createPlatformAlertNotifier();
