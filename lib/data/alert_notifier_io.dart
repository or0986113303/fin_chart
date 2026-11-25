import 'dart:io';

import 'alert_notifier.dart';
import 'alert_notifier_plugin.dart';

/// The plugin on Android; no notifications on other native platforms,
/// including `flutter test`.
AlertNotifier createPlatformAlertNotifier() => Platform.isAndroid
    ? PluginAlertNotifier()
    : const UnsupportedAlertNotifier();
