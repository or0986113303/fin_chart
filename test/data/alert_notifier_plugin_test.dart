// The channel id of PluginAlertNotifier (014 data-model.md
// "PluginAlertNotifier"); its platform behaviour is covered by the integration
// groups notifier-device and notifier-web.
import 'package:fin_chart/data/alert_notifier_plugin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PluginAlertNotifier channel', () {
    test('the alerts channel by default', () {
      expect(PluginAlertNotifier.defaultChannelId, 'price_alerts');
      expect(PluginAlertNotifier().channelId, 'price_alerts');
    });

    test('another channel when given', () {
      expect(PluginAlertNotifier(channelId: 'other').channelId, 'other');
    });
  });
}
