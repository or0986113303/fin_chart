// Group `app` (014 research.md D8): the whole app against the real market and
// on-chain services, with the test preference prefix (D12; the owner's data is
// guarded by scripts/integration_test.sh), and the platform notifier
// selectors (data-model.md "Wrapper").
import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/alert_notifier.dart';
import 'package:fin_chart/data/alert_notifier_plugin.dart';
import 'package:fin_chart/data/binance_repository.dart';
import 'package:fin_chart/data/coin_metrics_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'integration_case.dart';
import 'test_preferences.dart';

/// Pumps frames until [done] holds or [within] passes (never pumpAndSettle:
/// live streams keep frames coming); fails with [what] on time out.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() done,
  String what, {
  Duration within = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(within);
  while (!done()) {
    if (DateTime.now().isAfter(end)) {
      // Not "network:": the app may also fail to show data it received.
      fail('timeout: $what did not appear within ${within.inSeconds} s');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// A price as the watchlist shows it (digits with a decimal part).
final RegExp _price = RegExp(r'^\d[\d,]*\.\d+$');

void appGroups() {
  group('app', () {
    integrationTest('the platform notifier is the plugin wrapper', () {
      expect(platformAlertNotifier(), isA<PluginAlertNotifier>());
    });

    testWidgets(
        'the app shows a live BTCUSDT price, its chart and the MVRV pane '
        'from the real services', (tester) async {
      final prefs = await useTestPreferences();
      // The test's own keys do not stay in the owner's preferences file.
      addTearDown(prefs.clear);
      final state = AppState(SettingsStore());
      await state.load();
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await tester.pumpWidget(
        FinChartApp(
          state: state,
          repository: BinanceRepository(),
          onChain: CoinMetricsRepository(),
          notifier: PluginAlertNotifier(),
        ),
      );

      final row = find.byKey(const ValueKey('row-BTCUSDT'));
      final price = find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (w) => w is Text && _price.hasMatch(w.data ?? ''),
        ),
      );
      await _pumpUntil(tester, () => price.evaluate().isNotEmpty,
          'a BTCUSDT price in the watchlist');

      await tester
          .tap(find.descendant(of: row, matching: find.text('BTCUSDT')));
      final chart = find.byType(CandleChart);
      await _pumpUntil(
        tester,
        () =>
            chart.evaluate().isNotEmpty &&
            tester.widget<CandleChart>(chart).candles.isNotEmpty,
        'candles of BTCUSDT',
      );
      await _pumpUntil(
        tester,
        () => tester
            .widget<CandleChart>(chart)
            .subPanes
            .whereType<MvrvPane>()
            .any((p) => p.status == MvrvPaneStatus.ready),
        'the MVRV Z-Score of BTC',
        within: const Duration(seconds: 90),
      );

      // Closes the live streams before the next test.
      await tester.pumpWidget(const SizedBox());
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
