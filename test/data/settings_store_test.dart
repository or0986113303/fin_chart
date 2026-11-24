import 'dart:convert';

import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/indicator_setup.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('indicator setups', () {
    final custom = IndicatorSetup.defaults.copyWith(
      rsi: const RsiConfig(enabled: true, period: 7),
      macd: const MacdConfig(enabled: true),
    );
    final customJson = jsonEncode(custom.toJson());

    test('an absent default setup is reported as absent', () async {
      final stored = await SettingsStore().loadDefaultSetup();
      expect((stored.present, stored.setup), (false, null));
    });

    test('an unreadable default setup is present without a setup', () async {
      for (final Object value in ['{', '{"v":2}', 42]) {
        SharedPreferences.setMockInitialValues({'defaultSetup': value});
        final stored = await SettingsStore().loadDefaultSetup();
        expect((stored.present, stored.setup), (true, null), reason: '$value');
      }
    });

    test('a saved default setup is read back', () async {
      await SettingsStore().saveDefaultSetup(custom);
      final stored = await SettingsStore().loadDefaultSetup();
      expect((stored.present, stored.setup), (true, custom));
    });

    test('the legacy keys give the setup of earlier versions', () async {
      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":7}',
        'macd': 'not json',
        'paneOrder': ['macd', 'price', 'volume', 'delta', 'rsi'],
      });
      expect(
        await SettingsStore().loadLegacySetup(),
        IndicatorSetup.defaults.copyWith(
          rsi: const RsiConfig(enabled: true, period: 7),
          paneOrder: const [
            ChartPane.macd,
            ChartPane.price,
            ChartPane.volume,
            ChartPane.delta,
            ChartPane.rsi,
          ],
        ),
      );
    });

    test('an empty store gives the built-in defaults as legacy setup',
        () async {
      expect(await SettingsStore().loadLegacySetup(), IndicatorSetup.defaults);
    });

    test('symbol setups are saved and loaded, skipping unreadable ones',
        () async {
      SharedPreferences.setMockInitialValues({
        'setup.ETHUSDT': '{',
        'setup.SOLUSDT': 7,
        'setup.': customJson,
        'defaultSetup': customJson,
      });
      await SettingsStore().saveSetup('BTCUSDT', custom);
      expect(await SettingsStore().loadSetups(), {'BTCUSDT': custom});
    });
  });

  group('remembered views', () {
    final time = DateTime.utc(2024, 3, 1);

    test('saved views are loaded per symbol and interval', () async {
      final store = SettingsStore();
      final views = {
        const ChartKey('BTCUSDT', '4h'): const RememberedView(visible: 40),
        const ChartKey('BTCUSDT', '1d'):
            RememberedView(visible: 60, lastTime: time),
        const ChartKey('ETHUSDT', '4h'):
            const RememberedView(visible: 30, rightGap: 5),
        const ChartKey('ETHUSDT', '1d'): const RememberedView(visible: 120),
      };
      for (final MapEntry(:key, :value) in views.entries) {
        await store.saveView(key, value);
      }
      expect(await SettingsStore().loadViews(), views);
      final prefs = await SharedPreferences.getInstance();
      expect(
          prefs.getKeys(), containsAll(['view.BTCUSDT.4h', 'view.ETHUSDT.1d']));
    });

    test('an unreadable view skips only its own key', () async {
      SharedPreferences.setMockInitialValues({
        'view.BTCUSDT.4h': '{"v":1,"visible":40,"rightGap":0}',
        'view.BTCUSDT.1d': 'not json',
        'view.ETHUSDT.4h': '{"v":2,"visible":40}',
        'view.ETHUSDT.1d': 42,
        'view.': '{"v":1,"visible":40,"rightGap":0}',
        'view.SOLUSDT': '{"v":1,"visible":40,"rightGap":0}',
        'watchlist': <String>['BTCUSDT'],
      });
      expect(await SettingsStore().loadViews(), {
        const ChartKey('BTCUSDT', '4h'): const RememberedView(visible: 40),
      });
    });

    test('nothing saved gives no views', () async {
      expect(await SettingsStore().loadViews(), isEmpty);
    });

    test('removeViews removes every interval of one symbol only', () async {
      SharedPreferences.setMockInitialValues({
        'view.BTCUSDT.4h': '{"v":1,"visible":40,"rightGap":0}',
        'view.BTCUSDT.1d': '{"v":1,"visible":50,"rightGap":0}',
        'view.BTCUSDT2.1d': '{"v":1,"visible":50,"rightGap":0}',
        'view.ETHUSDT.4h': '{"v":1,"visible":60,"rightGap":0}',
        'watchlist': <String>['BTCUSDT'],
      });
      await SettingsStore().removeViews('BTCUSDT');
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys(),
        {'view.BTCUSDT2.1d', 'view.ETHUSDT.4h', 'watchlist'},
      );
    });
  });
}
