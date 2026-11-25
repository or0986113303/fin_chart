import 'package:fin_chart/data/alert_notifier.dart';

/// A notifier for tests: a settable permission; records requests and
/// notifications.
class FakeAlertNotifier implements AlertNotifier {
  FakeAlertNotifier({this.current = NotificationPermission.notAsked});

  /// What [permission] answers.
  NotificationPermission current;

  /// What a request turns a [NotificationPermission.notAsked] permission
  /// into.
  NotificationPermission answer = NotificationPermission.granted;

  /// Number of [requestPermission] calls.
  int requests = 0;

  /// Every shown notification: (title, body, channel name).
  final shown = <(String, String, String)>[];

  @override
  Future<NotificationPermission> permission() async => current;

  @override
  Future<NotificationPermission> requestPermission() async {
    requests++;
    if (current == NotificationPermission.notAsked) {
      current = answer;
    }
    return current;
  }

  @override
  Future<void> show(String title, String body, String channelName) async {
    shown.add((title, body, channelName));
  }
}
