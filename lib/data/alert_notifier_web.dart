import 'alert_notifier.dart';
import 'alert_notifier_plugin.dart';

/// The plugin on the web (browser notifications through its service worker).
AlertNotifier createPlatformAlertNotifier() => PluginAlertNotifier();
