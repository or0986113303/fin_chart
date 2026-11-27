import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'alert_notifier.dart';

/// System notifications through `flutter_local_notifications`, on the web
/// and on Android (009 research.md D8, revised in T002). Not reachable by
/// `flutter test`; covered by the integration groups `notifier-device` and
/// `notifier-web` (014).
class PluginAlertNotifier implements AlertNotifier {
  PluginAlertNotifier({
    FlutterLocalNotificationsPlugin? plugin,
    this.channelId = defaultChannelId,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// The Android channel of alerts.
  static const String defaultChannelId = 'price_alerts';

  /// The Android channel this notifier shows on; another one only in the
  /// integration test that proves the channel check can fail (014 D5).
  final String channelId;

  final FlutterLocalNotificationsPlugin _plugin;
  Future<bool>? _initialized;

  /// Whether a request in this process was refused (Android cannot tell a
  /// refusal from "not asked" otherwise).
  bool _refused = false;

  /// A new notification id per firing.
  int _nextId = 1;

  /// Initialises the plugin once; tapping a notification opens the app.
  Future<bool> _ready() => _initialized ??= () async {
        final ok = await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            web: WebInitializationSettings(),
          ),
        );
        return ok ?? false;
      }();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  WebFlutterLocalNotificationsPlugin? get _web =>
      _plugin.resolvePlatformSpecificImplementation<
          WebFlutterLocalNotificationsPlugin>();

  @override
  Future<NotificationPermission> permission() async {
    if (!await _ready()) {
      return NotificationPermission.unsupported;
    }
    if (kIsWeb) {
      return switch (_web?.permissionStatus) {
        WebNotificationPermission.granted => NotificationPermission.granted,
        WebNotificationPermission.denied => NotificationPermission.denied,
        WebNotificationPermission.defaultPermissions =>
          NotificationPermission.notAsked,
        null => NotificationPermission.unsupported,
      };
    }
    final enabled = await _android?.areNotificationsEnabled();
    if (enabled == null) {
      return NotificationPermission.unsupported;
    }
    if (enabled) {
      return NotificationPermission.granted;
    }
    return _refused
        ? NotificationPermission.denied
        : NotificationPermission.notAsked;
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    if (!await _ready()) {
      return NotificationPermission.unsupported;
    }
    final bool? granted = kIsWeb
        ? await _web?.requestNotificationsPermission()
        : await _android?.requestNotificationsPermission();
    if (granted == true) {
      return NotificationPermission.granted;
    }
    _refused = true;
    return permission();
  }

  @override
  Future<void> show(String title, String body, String channelName) async {
    if (!await _ready()) {
      return;
    }
    await _plugin.show(
      id: _nextId++,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
