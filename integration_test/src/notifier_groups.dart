// Groups `notifier-device` and `notifier-web` (014 research.md D4-D6): the
// app's notification wrapper against the real platform. A shown notification
// is read back from the system's list of active notifications; negative
// controls prove the checks can fail (SC-003).
import 'package:fin_chart/data/alert_notifier.dart';
import 'package:fin_chart/data/alert_notifier_plugin.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'integration_case.dart';

/// A title no other run or test uses.
String _uniqueTitle(String what) =>
    'fin_chart itest $what ${DateTime.now().microsecondsSinceEpoch}';

/// The active notification titled [title], waiting up to [within] for the
/// system to list it; null when it never appears.
Future<ActiveNotification?> _active(
  FlutterLocalNotificationsPlugin plugin,
  String title, {
  Duration within = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(within);
  while (true) {
    final active = await plugin.getActiveNotifications();
    for (final n in active) {
      if (n.title == title) {
        return n;
      }
    }
    if (DateTime.now().isAfter(end)) {
      return null;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

/// The browser variant: permission from the localhost notification policy
/// (research.md D6), notifications read back from the plugin's service worker.
void notifierWebGroups() {
  group('notifier-web', () {
    final plugin = FlutterLocalNotificationsPlugin();
    final notifier = PluginAlertNotifier(plugin: plugin);

    integrationTest('the permission comes from the policy', () async {
      expect(await notifier.permission(), NotificationPermission.granted,
          reason:
              'Chrome policy NotificationsAllowedForUrls http://localhost:*');
    }, timeout: const Timeout(Duration(minutes: 1)));

    integrationTest('a shown notification is listed by the service worker',
        () async {
      final title = _uniqueTitle('shown');
      await notifier.show(title, 'body', 'Price alerts');
      expect(await _active(plugin, title), isNotNull);
    }, timeout: const Timeout(Duration(minutes: 1)));

    integrationTest('negative control: a title never shown is not listed',
        () async {
      expect(
        await _active(plugin, _uniqueTitle('never shown'),
            within: const Duration(seconds: 2)),
        isNull,
      );
    }, timeout: const Timeout(Duration(minutes: 1)));
  });
}

void notifierDeviceGroups() {
  group('notifier-device', () {
    final plugin = FlutterLocalNotificationsPlugin();
    final notifier = PluginAlertNotifier(plugin: plugin);

    setUpAll(() async {
      // Initialises the plugin; leftovers of a failed run never count.
      await notifier.permission();
      await plugin.cancelAll();
    });
    tearDownAll(() => plugin.cancelAll());

    integrationTest(
        'the permission granted by the run is read and a request needs no dialog',
        () async {
      final end = DateTime.now().add(const Duration(seconds: 30));
      var state = await notifier.permission();
      while (state != NotificationPermission.granted &&
          DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        state = await notifier.permission();
      }
      expect(state, NotificationPermission.granted,
          reason: 'scripts/integration_test.sh grants POST_NOTIFICATIONS');
      expect(
          await notifier.requestPermission(), NotificationPermission.granted);
    }, timeout: const Timeout(Duration(minutes: 1)));

    integrationTest('a shown notification is listed on the alerts channel',
        () async {
      final title = _uniqueTitle('shown');
      await notifier.show(title, 'body', 'Price alerts');
      final shown = await _active(plugin, title);
      expect(shown, isNotNull, reason: 'listed by the system');
      expect(shown!.channelId, PluginAlertNotifier.defaultChannelId);
    }, timeout: const Timeout(Duration(minutes: 1)));

    integrationTest('negative control: a title never shown is not listed',
        () async {
      expect(
        await _active(plugin, _uniqueTitle('never shown'),
            within: const Duration(seconds: 2)),
        isNull,
      );
    }, timeout: const Timeout(Duration(minutes: 1)));

    integrationTest(
        'negative control: another channel is reported as that channel',
        () async {
      final other =
          PluginAlertNotifier(plugin: plugin, channelId: 'itest_other');
      final title = _uniqueTitle('other channel');
      await other.show(title, 'body', 'Integration test');
      final shown = await _active(plugin, title);
      expect(shown, isNotNull);
      expect(shown!.channelId, 'itest_other');
      expect(shown.channelId, isNot(PluginAlertNotifier.defaultChannelId));
    }, timeout: const Timeout(Duration(minutes: 1)));
  });
}
