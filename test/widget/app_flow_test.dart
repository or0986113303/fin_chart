import 'dart:async';

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/alert_notifier.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/screens/alerts_screen.dart';

import '../support/fake_alert_notifier.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/indicators/mvrv.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/models/pane_order.dart';
import '../support/fake_onchain_repository.dart';
import 'package:fin_chart/models/watch_group.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:fin_chart/util/format.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tool/language_scan.dart' show isCjk;
import '../support/fake_coin_icon_repository.dart';
import '../support/fake_repository.dart';

void main() {
  // Expected Traditional Chinese texts come from the strings class, so this
  // file contains no CJK text.
  const zh = AppStringsZhHant();
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
  });

  /// Taps the app bar back button. `tester.pageBack()` looks for the English
  /// tooltip only, so find the tooltip of the current Material locale.
  Future<void> tapBack(WidgetTester tester) async {
    final page = tester.element(find.byType(BackButton));
    final tooltip = MaterialLocalizations.of(page).backButtonTooltip;
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      FinChartApp(state: state, repository: FakeRepository()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('home shows the default watchlist and prices', (tester) async {
    await pumpApp(tester);
    expect(find.text('BTCUSDT'), findsOneWidget);
    expect(find.text('ETHUSDT'), findsOneWidget);
    expect(find.text('50000.00'), findsOneWidget);
  });

  testWidgets('the app runs in Traditional Chinese with Material texts',
      (tester) async {
    await pumpApp(tester);
    final home = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(home), appLocale(AppLanguage.zhHant));
    expect(AppStrings.of(home), isA<AppStringsZhHant>());
    expect(find.text(zh.watchlistTitle), findsOneWidget);

    await tester.tap(find.text('BTCUSDT'));
    await tester.pumpAndSettle();
    final chart = tester.element(find.byType(ChartScreen));
    final material = MaterialLocalizations.of(chart);
    expect(material, isA<MaterialLocalizationZhHant>());
    expect(find.byTooltip(material.backButtonTooltip), findsOneWidget);
  });

  testWidgets('an English device locale does not change the app language',
      (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await pumpApp(tester);

    final home = tester.element(find.byType(Scaffold).first);
    expect(Localizations.localeOf(home), appLocale(AppLanguage.zhHant));
    expect(find.text(zh.watchlistTitle), findsOneWidget);
  });

  testWidgets('symbols can be searched, added and removed', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-symbol')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('symbol-search-field')), 'sol');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'SOLUSDT'));
    await tester.pumpAndSettle();

    expect(state.watchlist, contains('SOLUSDT'));
    expect(find.text('SOLUSDT'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('remove-SOLUSDT')));
    await tester.pumpAndSettle();
    expect(state.watchlist, isNot(contains('SOLUSDT')));
    expect(find.text('SOLUSDT'), findsNothing);
  });

  testWidgets(
      'chart shows MA100 and MA200, and a custom moving average can be added',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('BTCUSDT'));
    await tester.pumpAndSettle();
    expect(find.textContaining('MA100'), findsOneWidget);
    expect(find.textContaining('MA200'), findsOneWidget);

    await tester.tap(find.byKey(const Key('indicators-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('period-field')), '50');
    await tester.ensureVisible(find.byKey(const Key('add-indicator')));
    await tester.tap(find.byKey(const Key('add-indicator')));
    await tester.pumpAndSettle();

    expect(state.setupFor('BTCUSDT').indicators.map((i) => i.label),
        contains('MA50'));
  });

  testWidgets('MACD sub-chart can be toggled and reconfigured', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('BTCUSDT'));
    await tester.pumpAndSettle();

    // Hidden by default.
    expect(find.byKey(const Key('macd-legend-histogram')), findsNothing);

    await tester.tap(find.byKey(const Key('indicators-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('macd-switch')));
    await tester.tap(find.byKey(const Key('macd-switch')));
    await tester.pumpAndSettle();

    expect(state.setupFor('BTCUSDT').macd.enabled, isTrue);
    expect(find.text('MACD(12, 26, 9)'), findsOneWidget);
    expect(find.byKey(const Key('macd-legend-histogram')), findsOneWidget);

    // Invalid: fast must be shorter than slow.
    await tester.enterText(find.byKey(const Key('macd-fast')), '30');
    await tester.ensureVisible(find.byKey(const Key('macd-apply')));
    await tester.tap(find.byKey(const Key('macd-apply')));
    await tester.pumpAndSettle();
    final macdError = zh.macdError(MacdConfig.minPeriod, MacdConfig.maxPeriod);
    expect(find.textContaining(macdError), findsOneWidget);
    expect(state.setupFor('BTCUSDT').macd.fast, 12);

    await tester.enterText(find.byKey(const Key('macd-fast')), '8');
    await tester.tap(find.byKey(const Key('macd-apply')));
    await tester.pumpAndSettle();
    expect(find.textContaining(macdError), findsNothing);
    expect(find.text('MACD(8, 26, 9)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('macd-switch')));
    await tester.tap(find.byKey(const Key('macd-switch')));
    await tester.pumpAndSettle();
    expect(state.setupFor('BTCUSDT').macd.enabled, isFalse);
    expect(find.byKey(const Key('macd-legend-histogram')), findsNothing);
  });

  Future<void> openChartAndSheet(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('BTCUSDT'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('indicators-button')));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('Volume sub-chart can be toggled and its MA reconfigured',
      (tester) async {
    await openChartAndSheet(tester);
    expect(find.byKey(const Key('volume-legend-value')), findsNothing);

    await tapVisible(tester, const Key('volume-switch'));
    expect(state.setupFor('BTCUSDT').volume.enabled, isTrue);
    expect(find.byKey(const Key('volume-legend-value')), findsOneWidget);
    // FakeRepository candles all have volume 1.
    expect(find.text('Vol 1'), findsOneWidget);
    expect(find.textContaining('MA20 1'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('volume-ma-field')), '1');
    await tapVisible(tester, const Key('volume-apply'));
    expect(find.text(zh.periodRangeError(2, 999)), findsOneWidget);
    expect(state.setupFor('BTCUSDT').volume.maPeriod, 20);

    await tester.enterText(find.byKey(const Key('volume-ma-field')), '50');
    await tapVisible(tester, const Key('volume-apply'));
    expect(find.text(zh.periodRangeError(2, 999)), findsNothing);
    expect(state.setupFor('BTCUSDT').volume.maPeriod, 50);
    expect(find.textContaining('MA50'), findsOneWidget);

    await tapVisible(tester, const Key('volume-switch'));
    expect(state.setupFor('BTCUSDT').volume.enabled, isFalse);
    expect(find.byKey(const Key('volume-legend-value')), findsNothing);
  });

  testWidgets('RSI sub-chart can be toggled and its period reconfigured',
      (tester) async {
    await openChartAndSheet(tester);
    expect(find.byKey(const Key('rsi-legend-value')), findsNothing);

    await tapVisible(tester, const Key('rsi-switch'));
    expect(state.setupFor('BTCUSDT').rsi.enabled, isTrue);
    expect(find.text('RSI(14)'), findsOneWidget);
    final value = tester.widget<Text>(
      find.byKey(const Key('rsi-legend-value')),
    );
    final rsiValue = double.parse(value.data!);
    expect(rsiValue, inInclusiveRange(0, 100));

    await tester.enterText(find.byKey(const Key('rsi-period-field')), '0');
    await tapVisible(tester, const Key('rsi-apply'));
    expect(find.text(zh.periodRangeError(2, 999)), findsOneWidget);
    expect(state.setupFor('BTCUSDT').rsi.period, 14);

    await tester.enterText(find.byKey(const Key('rsi-period-field')), '7');
    await tapVisible(tester, const Key('rsi-apply'));
    expect(state.setupFor('BTCUSDT').rsi.period, 7);
    expect(find.text('RSI(7)'), findsOneWidget);

    await tapVisible(tester, const Key('rsi-switch'));
    expect(find.byKey(const Key('rsi-legend-value')), findsNothing);
  });

  testWidgets('Volume, RSI and MACD sub-charts can be shown together',
      (tester) async {
    await openChartAndSheet(tester);
    await tapVisible(tester, const Key('volume-switch'));
    await tapVisible(tester, const Key('rsi-switch'));
    await tapVisible(tester, const Key('macd-switch'));

    expect(find.byKey(const Key('volume-legend-value')), findsOneWidget);
    expect(find.byKey(const Key('rsi-legend-value')), findsOneWidget);
    expect(find.byKey(const Key('macd-legend-histogram')), findsOneWidget);

    // Legends are stacked top to bottom: volume, RSI, MACD.
    final volumeY =
        tester.getTopLeft(find.byKey(const Key('volume-legend-value'))).dy;
    final rsiY =
        tester.getTopLeft(find.byKey(const Key('rsi-legend-value'))).dy;
    final macdY =
        tester.getTopLeft(find.byKey(const Key('macd-legend-histogram'))).dy;
    expect(volumeY, lessThan(rsiY));
    expect(rsiY, lessThan(macdY));
  });

  testWidgets('Delta and CVD sub-charts can be toggled and CVD reset changed',
      (tester) async {
    await openChartAndSheet(tester);
    expect(find.byKey(const Key('delta-legend-value')), findsNothing);
    expect(find.byKey(const Key('cvd-legend-value')), findsNothing);

    String legend(String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    // The latest of 300 fake candles is odd-indexed: delta -0.5.
    await tapVisible(tester, const Key('delta-switch'));
    expect(state.setupFor('BTCUSDT').delta.enabled, isTrue);
    expect(legend('delta-legend-value'), '-0.5');

    // Without reset the alternating deltas sum to zero.
    await tapVisible(tester, const Key('cvd-switch'));
    expect(state.setupFor('BTCUSDT').cvd.enabled, isTrue);
    expect(find.text('CVD'), findsOneWidget);
    expect(legend('cvd-legend-value'), '0');

    // Daily candles with a daily reset: CVD equals that candle's delta.
    await tapVisible(tester, const Key('cvd-reset-daily'));
    expect(state.setupFor('BTCUSDT').cvd.reset, CvdReset.daily);
    expect(find.text(zh.cvdLabelDaily), findsOneWidget);
    expect(legend('cvd-legend-value'), '-0.5');

    // Delta and CVD share one pane, right below volume and above RSI.
    await tapVisible(tester, const Key('volume-switch'));
    await tapVisible(tester, const Key('rsi-switch'));
    double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
    expect(top('delta-legend-value'), top('cvd-legend-value'));
    expect(top('volume-legend-value'), lessThan(top('delta-legend-value')));
    expect(top('cvd-legend-value'), lessThan(top('rsi-legend-value')));
    final chart = tester.widget<CandleChart>(find.byType(CandleChart));
    expect(chart.subPanes, hasLength(3));

    // Either series can be hidden; the pane stays while one is shown.
    await tapVisible(tester, const Key('delta-switch'));
    expect(find.byKey(const Key('delta-legend-value')), findsNothing);
    expect(find.byKey(const Key('cvd-legend-value')), findsOneWidget);

    await tapVisible(tester, const Key('cvd-switch'));
    expect(find.byKey(const Key('cvd-legend-value')), findsNothing);
    expect(
      tester.widget<CandleChart>(find.byType(CandleChart)).subPanes,
      hasLength(2),
    );
  });

  testWidgets('Chart panes can be reordered, including the price chart',
      (tester) async {
    await openChartAndSheet(tester);
    await tapVisible(tester, const Key('volume-switch'));
    await tapVisible(tester, const Key('rsi-switch'));

    double top(Key key) => tester.getTopLeft(find.byKey(key)).dy;
    double priceTop() => top(const Key('price-legend'));
    const volume = Key('volume-legend-value');
    const rsi = Key('rsi-legend-value');
    expect(priceTop(), lessThan(top(volume)));
    expect(top(volume), lessThan(top(rsi)));

    // Disabled panes are listed but marked as such.
    expect(find.text(zh.paneOff(zh.paneMacd)), findsOneWidget);
    final topUp = tester.widget<IconButton>(
      find.byKey(const ValueKey('pane-up-price')),
    );
    expect(topUp.onPressed, isNull);

    // Move RSI above volume, then the price chart below both.
    await tapVisible(tester, const ValueKey('pane-up-rsi'));
    await tapVisible(tester, const ValueKey('pane-up-rsi'));
    await tapVisible(tester, const ValueKey('pane-down-price'));
    await tapVisible(tester, const ValueKey('pane-down-price'));
    expect(state.setupFor('BTCUSDT').paneOrder, [
      ChartPane.rsi,
      ChartPane.volume,
      ChartPane.price,
      ChartPane.delta,
      ChartPane.macd,
      ChartPane.mvrv,
      ChartPane.stablecoins,
      ChartPane.holders,
    ]);
    expect(top(rsi), lessThan(top(volume)));
    expect(top(volume), lessThan(priceTop()));
    expect(
      tester.widget<CandleChart>(find.byType(CandleChart)).pricePaneIndex,
      2,
    );
  });

  testWidgets(
      'a chart start URL opens that symbol and interval; back returns to the '
      'watchlist', (tester) async {
    // A browser reload restarts the app with the URL as the initial route.
    tester.binding.platformDispatcher.defaultRouteNameTestValue =
        '/chart/ETHUSDT?interval=4h';
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await pumpApp(tester);

    expect(find.byType(ChartScreen), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'ETHUSDT'), findsOneWidget);
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '4h'),
    );
    expect(chip.selected, isTrue);

    await tapBack(tester);
    expect(find.byType(ChartScreen), findsNothing);
    expect(find.text(zh.watchlistTitle), findsOneWidget);
  });

  testWidgets('an invalid start URL shows the watchlist', (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue =
        '/chart/BTC-USDT';
    addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
    await pumpApp(tester);

    expect(find.byType(ChartScreen), findsNothing);
    expect(find.text(zh.watchlistTitle), findsOneWidget);
  });

  testWidgets('opening a chart and switching the interval update the URL',
      (tester) async {
    final updates = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.method == 'routeInformationUpdated') {
          updates.add(call.arguments as Map<Object?, Object?>);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.navigation, null),
    );
    await pumpApp(tester);

    await tester.tap(find.text('BTCUSDT'));
    await tester.pumpAndSettle();
    final route = ModalRoute.of(tester.element(find.byType(ChartScreen)))!;
    expect(route.settings.name, '/chart/BTCUSDT?interval=1d');
    expect(updates.last['uri'], '/chart/BTCUSDT?interval=1d');

    await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
    await tester.pumpAndSettle();
    expect(updates.last['uri'], '/chart/BTCUSDT?interval=4h');
    expect(updates.last['replace'], isTrue);
  });

  testWidgets('Bollinger Bands can be toggled and reconfigured',
      (tester) async {
    await openChartAndSheet(tester);
    const legend = ValueKey('band-legend-BB(20, 2)');
    expect(find.byKey(legend), findsNothing);

    await tapVisible(tester, const Key('bollinger-switch'));
    expect(state.setupFor('BTCUSDT').bollinger.enabled, isTrue);
    expect(find.byKey(legend), findsOneWidget);
    final text = tester.widget<Text>(find.byKey(legend)).data!;
    // The legend wording around the three values: label + upper, middle, lower.
    final parts = zh
        .bandLegend('BB(20, 2)', '\u0000', '\u0000', '\u0000')
        .split('\u0000');
    expect(text, startsWith(parts[0]));
    expect(text, contains(parts[1]));
    expect(text, contains(parts[2]));

    // Out of range multiplier is rejected and the settings stay unchanged.
    await tester.enterText(
      find.byKey(const Key('bollinger-multiplier-field')),
      '11',
    );
    await tapVisible(tester, const Key('bollinger-apply'));
    final bollingerError = zh.bollingerError(2, 999, '0.1', '10');
    expect(find.textContaining(bollingerError), findsOneWidget);
    expect(state.setupFor('BTCUSDT').bollinger.multiplier, 2);

    await tester.enterText(
      find.byKey(const Key('bollinger-period-field')),
      '10',
    );
    await tester.enterText(
      find.byKey(const Key('bollinger-multiplier-field')),
      '2.5',
    );
    await tapVisible(tester, const Key('bollinger-apply'));
    expect(find.textContaining(bollingerError), findsNothing);
    expect(state.setupFor('BTCUSDT').bollinger.period, 10);
    expect(state.setupFor('BTCUSDT').bollinger.multiplier, 2.5);
    expect(
      find.byKey(const ValueKey('band-legend-BB(10, 2.5)')),
      findsOneWidget,
    );

    await tapVisible(tester, const Key('bollinger-switch'));
    expect(state.setupFor('BTCUSDT').bollinger.enabled, isFalse);
    expect(
      find.byKey(const ValueKey('band-legend-BB(10, 2.5)')),
      findsNothing,
    );
  });

  group('Language', () {
    Future<void> openLanguageDialog(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('app-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-language')));
      await tester.pumpAndSettle();
    }

    Future<void> chooseLanguage(WidgetTester tester, AppLanguage lang) async {
      await openLanguageDialog(tester);
      await tester.tap(find.byKey(Key('language-${lang.tag}')));
      await tester.pumpAndSettle();
    }

    /// Fails when a visible text or tooltip contains a CJK character.
    void expectNoCjk(WidgetTester tester) {
      bool hasCjk(String text) => text.runes.any(isCjk);
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final value = text.data ?? text.textSpan?.toPlainText() ?? '';
        expect(hasCjk(value), isFalse, reason: 'text "$value"');
      }
      for (final element in find.byType(Tooltip).evaluate()) {
        final message = (element.widget as Tooltip).message ?? '';
        expect(hasCjk(message), isFalse, reason: 'tooltip "$message"');
      }
    }

    Future<AppState> reloadedState() async {
      final reloaded = AppState(SettingsStore());
      await reloaded.load();
      return reloaded;
    }

    testWidgets('the dialog names each language in its own language',
        (tester) async {
      await pumpApp(tester);
      await openLanguageDialog(tester);

      final dialog = find.byKey(const Key('language-dialog'));
      expect(dialog, findsOneWidget);
      for (final lang in AppLanguage.values) {
        final option = find.byKey(Key('language-${lang.tag}'));
        expect(
          find.descendant(
            of: option,
            matching: find.text(AppStrings.forLanguage(lang).languageName),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: option, matching: find.byIcon(Icons.check)),
          lang == AppLanguage.zhHant ? findsOneWidget : findsNothing,
        );
      }
    });

    testWidgets('choosing English switches every page without a restart',
        (tester) async {
      await pumpApp(tester);
      await chooseLanguage(tester, AppLanguage.en);

      expect(state.language, AppLanguage.en);
      expect(find.byKey(const Key('language-dialog')), findsNothing);
      expect(find.text('Watchlist'), findsOneWidget);
      expectNoCjk(tester);

      await tester.tap(find.byKey(const Key('add-symbol')));
      await tester.pumpAndSettle();
      expect(find.text('Enter a symbol, e.g. BTCUSDT'), findsOneWidget);
      expectNoCjk(tester);
      await tapBack(tester);

      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Indicators'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expectNoCjk(tester);

      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      expect(find.text('Moving averages'), findsOneWidget);
      expect(find.text('Chart order'), findsOneWidget);
      expectNoCjk(tester);
    });

    testWidgets('choosing Traditional Chinese restores the original wording',
        (tester) async {
      await state.setLanguage(AppLanguage.en);
      await pumpApp(tester);
      expect(find.text('Watchlist'), findsOneWidget);

      await chooseLanguage(tester, AppLanguage.zhHant);
      expect(state.language, AppLanguage.zhHant);
      expect(find.text(zh.watchlistTitle), findsOneWidget);
      expect(find.text('Watchlist'), findsNothing);
    });

    testWidgets('the chosen language survives a restart', (tester) async {
      await pumpApp(tester);
      await chooseLanguage(tester, AppLanguage.en);

      await tester.pumpWidget(
        FinChartApp(state: await reloadedState(), repository: FakeRepository()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Watchlist'), findsOneWidget);
    });

    testWidgets('a reload on a chart page keeps English', (tester) async {
      await state.setLanguage(AppLanguage.en);
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/chart/ETHUSDT?interval=4h';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await tester.pumpWidget(
        FinChartApp(state: await reloadedState(), repository: FakeRepository()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ChartScreen), findsOneWidget);
      expect(find.byTooltip('Indicators'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
      expectNoCjk(tester);
    });

    testWidgets('switching keeps the watchlist and translates a shown error',
        (tester) async {
      final repository = FakeRepository()
        ..pricesError = const MarketDataException.network('offline');
      await state.addSymbol('SOLUSDT');
      await tester.pumpWidget(
        FinChartApp(state: state, repository: repository),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(zh.pricesError(
          zh.marketName(Market.binanceSpot),
          zh.networkError('offline'),
        )),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('prices-error-binance-spot')),
          findsOneWidget);

      await chooseLanguage(tester, AppLanguage.en);
      expect(
        find.text(
          'Could not load Binance · Spot prices: '
          'Cannot reach the market data server: offline',
        ),
        findsOneWidget,
      );
      expect(find.text('SOLUSDT'), findsOneWidget);
      expect(state.watchlist, contains('SOLUSDT'));
      // Still the single watchlist page: the stack was not rebuilt.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);
      expect(find.byType(ChartScreen), findsNothing);
    });

    testWidgets('English pages fit a 360 px wide phone', (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(360 * 3, 760 * 3);
      addTearDown(tester.view.reset);
      await state.setLanguage(AppLanguage.en);
      const symbol = 'BTCUSDT';
      final setup = state.setupFor(symbol);
      await state.setBollinger(
        symbol,
        setup.bollinger.copyWith(enabled: true),
      );
      await state.setVolume(symbol, setup.volume.copyWith(enabled: true));
      await state.setDelta(symbol, setup.delta.copyWith(enabled: true));
      await state.setCvd(
        symbol,
        setup.cvd.copyWith(enabled: true, reset: CvdReset.weekly),
      );
      await state.setRsi(symbol, setup.rsi.copyWith(enabled: true));
      await state.setMacd(symbol, setup.macd.copyWith(enabled: true));
      await pumpApp(tester);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      expect(find.text('CVD (weekly)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Long press shows the crosshair legend of one candle.
      await tester.longPress(find.byType(CandleChart));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      for (final key in [
        const Key('cvd-reset'),
        const Key('macd-apply'),
        const ValueKey('pane-row-macd'),
      ]) {
        await tester.ensureVisible(find.byKey(key));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Validation errors are the longest English texts of the sheet.
      await tester.enterText(find.byKey(const Key('macd-fast')), '30');
      await tapVisible(tester, const Key('macd-apply'));
      await tester.enterText(
        find.byKey(const Key('bollinger-multiplier-field')),
        '11',
      );
      await tapVisible(tester, const Key('bollinger-apply'));
      expect(find.text('Periods must be 1–999 and fast below slow'),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('live watchlist', () {
    late FakeRepository repo;

    Future<void> openLiveWatchlist(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
    }

    testWidgets('a live price shows in its row', (tester) async {
      await openLiveWatchlist(tester);
      expect(repo.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT'});

      repo.pushPrice('BTCUSDT', 51234.5);
      await tester.pumpAndSettle();
      expect(find.text('51234.50'), findsOneWidget);
      expect(find.text('50000.00'), findsNothing);
    });

    testWidgets('adding and removing symbols changes the subscription',
        (tester) async {
      await openLiveWatchlist(tester);
      await tester.tap(find.byKey(const Key('add-symbol')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('symbol-search-field')),
        'sol',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'SOLUSDT'));
      await tester.pumpAndSettle();
      expect(repo.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT', 'SOLUSDT'});

      repo.pushPrice('SOLUSDT', 155.5);
      await tester.pumpAndSettle();
      expect(find.text('155.50'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('remove-SOLUSDT')));
      await tester.pumpAndSettle();
      expect(repo.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT'});
      expect(repo.priceCancelled.sublist(0, repo.priceCancelled.length - 1),
          everyElement(isTrue));
    });

    testWidgets('pull to refresh fetches and keeps the subscription',
        (tester) async {
      await openLiveWatchlist(tester);
      final fetches = repo.priceFetches;
      final streams = repo.priceStreams.length;
      await tester.fling(
        find.byType(RefreshIndicator),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(repo.priceFetches, greaterThan(fetches));
      expect(repo.priceStreams, hasLength(streams));
      expect(repo.priceCancelled.last, isFalse);

      repo.pushPrice('ETHUSDT', 2600.25);
      await tester.pumpAndSettle();
      expect(find.text('2600.25'), findsOneWidget);
    });
  });

  group('connection', () {
    late FakeRepository repo;

    Future<void> pumpLiveApp(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
    }

    Future<void> openChart(WidgetTester tester) async {
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    final offline = find.byKey(const Key('live-offline'));

    testWidgets('the chart shows the not-live indication while reconnecting',
        (tester) async {
      await pumpLiveApp(tester);
      await openChart(tester);
      expect(offline, findsNothing);

      repo.pushCandleStatus(LiveStatus.live);
      await tester.pumpAndSettle();
      expect(offline, findsNothing);

      repo.pushCandleStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(offline, findsOneWidget);
      expect(find.byTooltip(zh.liveReconnecting), findsOneWidget);

      final fetches = repo.candleFetches;
      repo
        ..pushCandleStatus(LiveStatus.live)
        ..pushCandleResumed();
      await tester.pumpAndSettle();
      expect(offline, findsNothing);
      expect(repo.candleFetches, fetches + 1, reason: 'caught up');
    });

    testWidgets('the watchlist shows the not-live indication too',
        (tester) async {
      await pumpLiveApp(tester);
      repo.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(offline, findsOneWidget);

      final fetches = repo.priceFetches;
      repo
        ..pushPriceStatus(LiveStatus.live)
        ..pushPriceResumed();
      await tester.pumpAndSettle();
      expect(offline, findsNothing);
      expect(repo.priceFetches, fetches + 1);
    });

    testWidgets('the watchlist pauses under a chart and resumes after it',
        (tester) async {
      await pumpLiveApp(tester);
      expect(repo.priceCancelled.single, isFalse);
      await openChart(tester);
      expect(repo.priceCancelled.single, isTrue);

      final fetches = repo.priceFetches;
      await tapBack(tester);
      expect(repo.priceStreams, hasLength(2));
      expect(repo.priceCancelled.last, isFalse);
      expect(repo.priceFetches, fetches + 1, reason: 'caught up');
    });

    testWidgets('the tooltip is English in English', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await pumpLiveApp(tester);
      repo.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Not live, reconnecting'), findsOneWidget);
    });

    testWidgets('a source without live data never shows the indication',
        (tester) async {
      await pumpApp(tester);
      expect(offline, findsNothing);
      await openChart(tester);
      expect(offline, findsNothing);
    });
  });

  group('empty area', () {
    late FakeRepository repo;

    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    /// The price legend while a long press is held at [fraction] of the
    /// chart area width.
    Future<String> legendAt(WidgetTester tester, double fraction) async {
      final chart = tester.getRect(find.byType(CandleChart));
      final width = chart.width - CandleChartPainter.priceAxisWidth;
      final gesture = await tester.startGesture(
        Offset(chart.left + width * fraction, chart.center.dy),
      );
      await tester.pump(const Duration(seconds: 1));
      final legend = priceLegend(tester);
      await gesture.up();
      await tester.pumpAndSettle();
      return legend;
    }

    Future<String> openChart(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      return priceLegend(tester);
    }

    testWidgets('dragging past the newest candle stops at half the width',
        (tester) async {
      final newest = await openChart(tester);
      expect(await legendAt(tester, 0.75), isNot(newest));

      await tester.drag(find.byType(CandleChart), const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), newest, reason: 'legend on the newest');
      expect(
        await legendAt(tester, 0.75),
        newest,
        reason: 'no candle in the empty area',
      );
      final quarter = await legendAt(tester, 0.25);

      await tester.drag(find.byType(CandleChart), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(await legendAt(tester, 0.25), quarter, reason: 'at the limit');
    });

    testWidgets('a new candle keeps the empty area', (tester) async {
      await openChart(tester);
      await tester.drag(find.byType(CandleChart), const Offset(-2000, 0));
      await tester.pumpAndSettle();

      repo.pushCandle(FakeRepository.candleAt(300, close: 4321.5));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), contains('4321.50'));
      expect(await legendAt(tester, 0.75), contains('4321.50'));
    });

    testWidgets('switching the interval resets the empty area', (tester) async {
      final newest = await openChart(tester);
      await tester.drag(find.byType(CandleChart), const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(await legendAt(tester, 0.75), newest);

      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(
        await legendAt(tester, 0.75),
        isNot(newest),
        reason: 'aligned again: a candle under the crosshair',
      );
    });
  });

  group('live chart', () {
    late FakeRepository repo;

    /// Opens the BTCUSDT chart (interval 1d) with live streams enabled.
    Future<void> openLiveChart(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    /// The legend text of the first moving average (e.g. `MA100 123.45`).
    String maLegend(WidgetTester tester) {
      final label = '${state.setupFor('BTCUSDT').indicators.first.label} ';
      final finder = find.byWidgetPredicate(
        (w) => w is Text && (w.data?.startsWith(label) ?? false),
      );
      return tester.widget<Text>(finder).data!;
    }

    testWidgets('a live change of the newest candle shows in the legends',
        (tester) async {
      await openLiveChart(tester);
      final maBefore = maLegend(tester);

      repo.pushCandle(FakeRepository.candleAt(299, close: 1234.5));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), contains('1234.50'));
      expect(maLegend(tester), isNot(maBefore));

      repo.pushCandle(FakeRepository.candleAt(300, close: 2345.5));
      await tester.pumpAndSettle();
      expect(
        priceLegend(tester),
        contains('2345.50'),
        reason: 'the view stays aligned with the new candle',
      );
    });

    testWidgets('a scrolled-back view and a held crosshair do not move',
        (tester) async {
      await openLiveChart(tester);
      final chart = find.byType(CandleChart);
      await tester.drag(chart, const Offset(300, 0));
      await tester.pumpAndSettle();
      final scrolled = priceLegend(tester);

      repo.pushCandle(FakeRepository.candleAt(300, close: 3456.5));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), scrolled, reason: 'candles in view kept');

      final gesture = await tester.startGesture(tester.getCenter(chart));
      await tester.pump(const Duration(seconds: 1));
      final held = priceLegend(tester);
      expect(held, isNot(contains('3456.50')));

      repo.pushCandle(FakeRepository.candleAt(301, close: 4567.5));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), held, reason: 'crosshair kept');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('switching the interval drops the previous stream',
        (tester) async {
      await openLiveChart(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(repo.candleCancelled.first, isTrue);
      expect(repo.candleWatchArgs.last, ('BTCUSDT', '4h'));

      repo.candleStreams.first.add(
        LiveUpdate(
          CandleUpdate(
            symbol: 'BTCUSDT',
            interval: '1d',
            candle: FakeRepository.candleAt(299, close: 5678.5),
            closed: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(priceLegend(tester), isNot(contains('5678.50')));

      repo.pushCandle(
        FakeRepository.candleAt(299, close: 6789.5),
        interval: '4h',
      );
      await tester.pumpAndSettle();
      expect(priceLegend(tester), contains('6789.50'));
    });
  });

  group('remembered view', () {
    late FakeRepository repo;

    /// The price legend: the values of the last candle in view.
    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    Future<void> pumpWith(WidgetTester tester, AppState appState) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: appState, repository: repo));
      await tester.pumpAndSettle();
    }

    /// Opens [symbol] from the watchlist; returns its price legend.
    Future<String> open(WidgetTester tester, String symbol) async {
      await tester.tap(find.text(symbol));
      await tester.pumpAndSettle();
      return priceLegend(tester);
    }

    /// Drags the chart by [dx] (positive = towards older candles).
    Future<String> drag(WidgetTester tester, double dx) async {
      await tester.drag(find.byType(CandleChart), Offset(dx, 0));
      await tester.pumpAndSettle();
      return priceLegend(tester);
    }

    testWidgets('leaving and reopening keeps a scrolled-back view',
        (tester) async {
      await pumpWith(tester, state);
      final newest = await open(tester, 'BTCUSDT');
      final scrolled = await drag(tester, 300);
      expect(scrolled, isNot(newest));
      await tapBack(tester);

      expect(await open(tester, 'ETHUSDT'), newest, reason: 'default view');
      await tapBack(tester);
      expect(await open(tester, 'BTCUSDT'), scrolled);
    });

    testWidgets('a view at the newest candle follows candles formed meanwhile',
        (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      final before = await drag(tester, -2000);
      await tapBack(tester);

      repo.candleCount = 301;
      final newest = await open(tester, 'ETHUSDT');
      expect(newest, isNot(before));
      await tapBack(tester);
      expect(await open(tester, 'BTCUSDT'), newest);
    });

    testWidgets('each interval keeps its own view', (tester) async {
      await pumpWith(tester, state);
      final newest = await open(tester, 'BTCUSDT');
      final daily = await drag(tester, 300);

      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), newest, reason: 'default view on 4h');
      final fourHours = await drag(tester, 150);
      expect(fourHours, isNot(daily));

      await tester.tap(find.widgetWithText(ChoiceChip, '1d'));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), daily);
      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(priceLegend(tester), fourHours);
    });

    testWidgets('a restart keeps the view', (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      final scrolled = await drag(tester, 300);

      // A new app with state loaded from the same stored preferences.
      await tester.pumpWidget(const SizedBox());
      final restarted = AppState(SettingsStore());
      await restarted.load();
      await pumpWith(tester, restarted);
      expect(await open(tester, 'BTCUSDT'), scrolled);
    });

    testWidgets('a failed load keeps the remembered view', (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      final scrolled = await drag(tester, 300);
      final saved = state.viewFor('BTCUSDT', '1d');
      await tapBack(tester);

      repo.candlesError = const MarketDataException.network('offline');
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price-legend')), findsNothing);
      expect(state.viewFor('BTCUSDT', '1d'), saved);
      await tapBack(tester);

      repo.candlesError = null;
      expect(await open(tester, 'BTCUSDT'), scrolled);
    });

    testWidgets('a drag while the next interval loads is not remembered',
        (tester) async {
      await pumpWith(tester, state);
      final newest = await open(tester, 'BTCUSDT');
      await drag(tester, 300);
      final daily = state.viewFor('BTCUSDT', '1d');
      expect(daily, isNotNull);

      final gate = Completer<void>();
      repo.candlesGate = gate;
      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pump();
      // Still the 1d candles on screen while 4h loads.
      await tester.drag(find.byType(CandleChart), const Offset(200, 0));
      await tester.pump();
      expect(state.viewFor('BTCUSDT', '4h'), isNull);
      expect(state.viewFor('BTCUSDT', '1d'), daily);

      repo.candlesGate = null;
      gate.complete();
      await tester.pumpAndSettle();
      expect(priceLegend(tester), newest, reason: 'default view on 4h');
    });
  });

  group('per-symbol indicators', () {
    const rsiLegend = Key('rsi-legend-value');
    const macdLegend = Key('macd-legend-histogram');

    Future<void> pumpWith(WidgetTester tester, AppState appState) async {
      await tester.pumpWidget(
        FinChartApp(state: appState, repository: FakeRepository()),
      );
      await tester.pumpAndSettle();
    }

    Future<void> open(WidgetTester tester, String symbol) async {
      await tester.tap(find.text(symbol));
      await tester.pumpAndSettle();
    }

    /// Turns a switch of the indicator sheet and closes the sheet.
    Future<void> toggleInSheet(WidgetTester tester, Key switchKey) async {
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tapVisible(tester, switchKey);
      Navigator.of(tester.element(find.byKey(switchKey))).pop();
      await tester.pumpAndSettle();
    }

    testWidgets('each symbol shows only its own indicators', (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      await toggleInSheet(tester, const Key('rsi-switch'));
      expect(find.byKey(rsiLegend), findsOneWidget);
      await tapBack(tester);

      await open(tester, 'ETHUSDT');
      expect(find.byKey(rsiLegend), findsNothing);
      await toggleInSheet(tester, const Key('macd-switch'));
      expect(find.byKey(macdLegend), findsOneWidget);
      await tapBack(tester);

      await open(tester, 'BTCUSDT');
      expect(find.byKey(rsiLegend), findsOneWidget);
      expect(find.byKey(macdLegend), findsNothing);
    });

    testWidgets('a new symbol starts from the default and keeps it apart',
        (tester) async {
      await state.setRsi(
        'BTCUSDT',
        state.setupFor('BTCUSDT').rsi.copyWith(enabled: true),
      );
      await state.addSymbol('SOLUSDT');
      await pumpWith(tester, state);
      await open(tester, 'SOLUSDT');
      expect(find.byKey(rsiLegend), findsNothing, reason: 'default setup');
      expect(state.hasOwnSetup('SOLUSDT'), isTrue);

      await toggleInSheet(tester, const Key('macd-switch'));
      expect(find.byKey(macdLegend), findsOneWidget);
      expect(state.defaultSetup.macd.enabled, isFalse);
    });

    testWidgets('every interval of a symbol shows the same indicators',
        (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      await toggleInSheet(tester, const Key('rsi-switch'));
      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(find.byKey(rsiLegend), findsOneWidget);
    });

    testWidgets('the setup of an earlier version shows on every symbol',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'rsi': '{"enabled":true,"period":14}',
      });
      final updated = AppState(SettingsStore());
      await updated.load();
      await pumpWith(tester, updated);
      for (final symbol in ['BTCUSDT', 'ETHUSDT']) {
        await open(tester, symbol);
        expect(find.byKey(rsiLegend), findsOneWidget, reason: symbol);
        await tapBack(tester);
      }
    });

    testWidgets('a restart keeps every symbol its own setup', (tester) async {
      await pumpWith(tester, state);
      await open(tester, 'BTCUSDT');
      await toggleInSheet(tester, const Key('rsi-switch'));

      await tester.pumpWidget(const SizedBox());
      final restarted = AppState(SettingsStore());
      await restarted.load();
      await pumpWith(tester, restarted);
      await open(tester, 'BTCUSDT');
      expect(find.byKey(rsiLegend), findsOneWidget);
      await tapBack(tester);
      await open(tester, 'ETHUSDT');
      expect(find.byKey(rsiLegend), findsNothing);
    });
  });

  group('reset and default', () {
    const rsiLegend = Key('rsi-legend-value');
    const macdLegend = Key('macd-legend-histogram');

    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    Future<void> open(WidgetTester tester, String symbol) async {
      await tester.tap(find.text(symbol));
      await tester.pumpAndSettle();
    }

    Future<String> drag(WidgetTester tester, double dx) async {
      await tester.drag(find.byType(CandleChart), Offset(dx, 0));
      await tester.pumpAndSettle();
      return priceLegend(tester);
    }

    Future<void> chooseInterval(WidgetTester tester, String interval) async {
      await tester.tap(find.widgetWithText(ChoiceChip, interval));
      await tester.pumpAndSettle();
    }

    Future<void> openSheet(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
    }

    Future<void> closeSheet(WidgetTester tester) async {
      Navigator.of(tester.element(find.byKey(const Key('rsi-switch')))).pop();
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('a cancelled reset changes nothing', (tester) async {
      await pumpApp(tester);
      await open(tester, 'BTCUSDT');
      final scrolled = await drag(tester, 300);
      await openSheet(tester);
      await tapVisible(tester, const Key('rsi-switch'));

      await tapVisible(tester, const Key('reset-symbol'));
      expect(find.byType(AlertDialog), findsOneWidget);
      await tapKey(tester, 'cancel-reset');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('reset-symbol')), findsOneWidget);
      expect(state.setupFor('BTCUSDT').rsi.enabled, isTrue);

      await closeSheet(tester);
      expect(find.byKey(rsiLegend), findsOneWidget);
      expect(priceLegend(tester), scrolled);
    });

    testWidgets('a confirmed reset restores the default for one symbol',
        (tester) async {
      await pumpApp(tester);
      await open(tester, 'ETHUSDT');
      await openSheet(tester);
      await tapVisible(tester, const Key('macd-switch'));
      await closeSheet(tester);
      final ethView = await drag(tester, 300);
      await tapBack(tester);

      await open(tester, 'BTCUSDT');
      final newest = priceLegend(tester);
      await chooseInterval(tester, '4h');
      final fourHoursNewest = priceLegend(tester);
      await drag(tester, 200);
      await chooseInterval(tester, '1d');
      expect(await drag(tester, 300), isNot(newest));
      await openSheet(tester);
      await tapVisible(tester, const Key('rsi-switch'));

      await tapVisible(tester, const Key('reset-symbol'));
      await tapKey(tester, 'confirm-reset');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('reset-symbol')), findsNothing,
          reason: 'the sheet closes');
      expect(find.byKey(rsiLegend), findsNothing);
      expect(priceLegend(tester), newest, reason: 'default view');
      await chooseInterval(tester, '4h');
      expect(priceLegend(tester), fourHoursNewest, reason: 'default view');
      await tapBack(tester);

      await open(tester, 'ETHUSDT');
      expect(find.byKey(macdLegend), findsOneWidget);
      expect(priceLegend(tester), ethView);
    });

    testWidgets('a new default applies to symbols opened afterwards',
        (tester) async {
      await state.addSymbol('SOLUSDT');
      await pumpApp(tester);
      await open(tester, 'BTCUSDT');
      await openSheet(tester);
      await tapVisible(tester, const Key('macd-switch'));

      await tapVisible(tester, const Key('make-default'));
      await tapKey(tester, 'cancel-make-default');
      expect(state.defaultSetup.macd.enabled, isFalse);

      await tapVisible(tester, const Key('make-default'));
      await tapKey(tester, 'confirm-make-default');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('make-default')), findsOneWidget,
          reason: 'the sheet stays open');
      await closeSheet(tester);
      await tapBack(tester);

      await open(tester, 'SOLUSDT');
      expect(find.byKey(macdLegend), findsOneWidget);
    });

    testWidgets('the dialogs follow the language', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await pumpApp(tester);
      await open(tester, 'BTCUSDT');
      await openSheet(tester);

      await tapVisible(tester, const Key('reset-symbol'));
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Reset this chart'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('The indicators of BTCUSDT return to the default setup, '
            'and all of its charts to the default view.'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Confirm'), findsOneWidget);
      await tapKey(tester, 'cancel-reset');

      await tapVisible(tester, const Key('make-default'));
      expect(
        find.text('Symbols opened for the first time from now on start with '
            'the setup of BTCUSDT; other symbols stay unchanged.'),
        findsOneWidget,
      );
      await tapKey(tester, 'cancel-make-default');
    });
  });

  group('change percentage', () {
    late FakeRepository repo;

    Future<void> openLiveWatchlist(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
    }

    Text changeText(WidgetTester tester, String symbol) =>
        tester.widget<Text>(find.byKey(Key('change-$symbol')));

    testWidgets('each row shows its change since the day open in color',
        (tester) async {
      await openLiveWatchlist(tester);
      // Default fake day opens are 2 % below the prices.
      final btc = changeText(tester, 'BTCUSDT');
      expect(btc.data, '+2.00%');
      expect(btc.style?.color, CandleChartPainter.bull);
      expect(find.text('50000.00'), findsOneWidget, reason: 'price unchanged');

      repo.pushPrice('ETHUSDT', 2000);
      await tester.pumpAndSettle();
      final eth = changeText(tester, 'ETHUSDT');
      expect(eth.data, '-18.40%');
      expect(eth.style?.color, CandleChartPainter.bear);
    });

    testWidgets('an unchanged price is 0.00% in the neutral color',
        (tester) async {
      await openLiveWatchlist(tester);
      repo.pushPrice('BTCUSDT', 50000 / 1.02);
      await tester.pumpAndSettle();
      final btc = changeText(tester, 'BTCUSDT');
      expect(btc.data, '0.00%');
      final context = tester.element(find.byKey(const Key('change-BTCUSDT')));
      expect(btc.style?.color, Theme.of(context).colorScheme.onSurfaceVariant);
    });

    testWidgets('a live price updates the change in the same frame',
        (tester) async {
      await openLiveWatchlist(tester);
      repo.pushPrice('BTCUSDT', 50000 / 1.02 * 1.1);
      await tester.pumpAndSettle();
      expect(changeText(tester, 'BTCUSDT').data, '+10.00%');
      expect(find.text('53921.57'), findsOneWidget);
    });

    testWidgets('a symbol without a day open shows a dash', (tester) async {
      await state.addSymbol('XRPUSDT');
      await openLiveWatchlist(tester);
      expect(changeText(tester, 'XRPUSDT').data, '—');
      expect(changeText(tester, 'BTCUSDT').data, '+2.00%');
    });
  });

  group('order and sort', () {
    late FakeRepository repo;

    /// Watchlist BTCUSDT, ETHUSDT, SOLUSDT (plus [more]) with the changes
    /// +3 %, -1 % and +1 %.
    Future<void> openThree(
      WidgetTester tester, {
      List<String> more = const [],
    }) async {
      await state.addSymbol('SOLUSDT');
      for (final symbol in more) {
        await state.addSymbol(symbol);
      }
      repo = FakeRepository()..enableLive();
      repo.setChanges({'BTCUSDT': 3, 'ETHUSDT': -1, 'SOLUSDT': 1});
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
    }

    /// [symbols] in the order their rows are shown, top first.
    List<String> shown(WidgetTester tester, List<String> symbols) =>
        List.of(symbols)
          ..sort(
            (a, b) => tester
                .getTopLeft(find.text(a))
                .dy
                .compareTo(tester.getTopLeft(find.text(b)).dy),
          );

    const three = ['BTCUSDT', 'ETHUSDT', 'SOLUSDT'];

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    Future<void> chooseSort(WidgetTester tester, String key) async {
      await tapKey(tester, 'sort-button');
      await tapKey(tester, key);
    }

    Future<void> moveRow(WidgetTester tester, String symbol, String key) async {
      await tapKey(tester, 'row-menu-$symbol');
      await tapKey(tester, key);
    }

    /// A point inside the list below its rows (no row is tapped).
    const belowRows = Offset(200, 550);

    testWidgets('the row menu moves rows and the order survives a restart',
        (tester) async {
      await openThree(tester);
      await moveRow(tester, 'SOLUSDT', 'move-up');
      await moveRow(tester, 'SOLUSDT', 'move-up');
      expect(shown(tester, three), ['SOLUSDT', 'BTCUSDT', 'ETHUSDT']);
      await moveRow(tester, 'BTCUSDT', 'move-down');
      expect(shown(tester, three), ['SOLUSDT', 'ETHUSDT', 'BTCUSDT']);

      final restarted = AppState(SettingsStore());
      await restarted.load();
      await tester.pumpWidget(
        FinChartApp(state: restarted, repository: FakeRepository()),
      );
      await tester.pumpAndSettle();
      expect(shown(tester, three), ['SOLUSDT', 'ETHUSDT', 'BTCUSDT']);
    });

    testWidgets('sorting by change descending puts the largest gainer first',
        (tester) async {
      await openThree(tester);
      await chooseSort(tester, 'sort-change-desc');
      expect(shown(tester, three), ['BTCUSDT', 'SOLUSDT', 'ETHUSDT']);
    });

    testWidgets('a live price that changes the leader reorders the rows',
        (tester) async {
      await openThree(tester);
      await chooseSort(tester, 'sort-change-desc');
      repo.pushPrice('ETHUSDT', 2700);
      await tester.pumpAndSettle();
      expect(shown(tester, three), ['ETHUSDT', 'BTCUSDT', 'SOLUSDT']);
    });

    testWidgets('a reorder waits while a pointer is held on the list',
        (tester) async {
      await openThree(tester);
      await chooseSort(tester, 'sort-change-desc');
      final gesture = await tester.startGesture(belowRows);
      repo.pushPrice('ETHUSDT', 2700);
      await tester.pumpAndSettle();
      expect(shown(tester, three), ['BTCUSDT', 'SOLUSDT', 'ETHUSDT']);
      expect(find.text('2700.00'), findsOneWidget, reason: 'prices still move');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(shown(tester, three), ['ETHUSDT', 'BTCUSDT', 'SOLUSDT']);
    });

    testWidgets('a reorder waits while the list scrolls', (tester) async {
      final padding = [
        for (var i = 10; i < 25; i++) 'A${i}USDT',
      ];
      await openThree(tester, more: padding);
      await chooseSort(tester, 'sort-change-desc');
      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(RefreshIndicator),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      unawaited(
        scrollable.position.animateTo(
          40,
          duration: const Duration(seconds: 1),
          curve: Curves.linear,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      repo.pushPrice('ETHUSDT', 2700);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(tester, three), ['BTCUSDT', 'SOLUSDT', 'ETHUSDT']);
      await tester.pumpAndSettle();
      expect(shown(tester, three), ['ETHUSDT', 'BTCUSDT', 'SOLUSDT']);
    });

    testWidgets('a symbol added during a hold waits at the end of the list',
        (tester) async {
      await openThree(tester);
      repo.prices = {...repo.prices, 'XRPUSDT': 1};
      repo.setChanges({
        'BTCUSDT': 3,
        'ETHUSDT': -1,
        'SOLUSDT': 1,
        'XRPUSDT': 9,
      });
      await chooseSort(tester, 'sort-change-desc');
      final gesture = await tester.startGesture(belowRows);
      await state.addSymbol('XRPUSDT');
      await tester.pumpAndSettle();
      const four = [...three, 'XRPUSDT'];
      expect(shown(tester, four), ['BTCUSDT', 'SOLUSDT', 'ETHUSDT', 'XRPUSDT']);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(shown(tester, four), ['XRPUSDT', 'BTCUSDT', 'SOLUSDT', 'ETHUSDT']);
    });

    testWidgets('moves are disabled while sorted; manual order comes back',
        (tester) async {
      await openThree(tester);
      await chooseSort(tester, 'sort-change-desc');
      await tapKey(tester, 'row-menu-ETHUSDT');
      for (final key in ['move-up', 'move-down']) {
        final item = tester.widget<PopupMenuItem<Object?>>(
          find.byKey(Key(key)),
        );
        expect(item.enabled, isFalse, reason: key);
      }
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await chooseSort(tester, 'sort-manual');
      expect(shown(tester, three), three);
    });

    testWidgets('a new symbol under a name sort appears at its place',
        (tester) async {
      await openThree(tester);
      await chooseSort(tester, 'sort-name-desc');
      expect(shown(tester, three), ['SOLUSDT', 'ETHUSDT', 'BTCUSDT']);
      await state.addSymbol('CRVUSDT');
      await tester.pumpAndSettle();
      expect(shown(tester, [...three, 'CRVUSDT']), [
        'SOLUSDT',
        'ETHUSDT',
        'CRVUSDT',
        'BTCUSDT',
      ]);
    });
  });

  group('groups', () {
    late FakeRepository repo;

    Future<void> openApp(WidgetTester tester, {AppState? appState}) async {
      repo = FakeRepository();
      await tester.pumpWidget(
        FinChartApp(state: appState ?? state, repository: repo),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    /// Types [name] into the open name dialog and saves it.
    Future<void> saveName(WidgetTester tester, String name) async {
      await tester.enterText(find.byKey(const Key('group-name-field')), name);
      await tapKey(tester, 'group-name-save');
    }

    Future<void> createGroup(WidgetTester tester, String name) async {
      await tapKey(tester, 'new-group');
      await saveName(tester, name);
    }

    /// Sets the membership of [symbol] in group [id] from its row menu.
    Future<void> toggleMembership(
      WidgetTester tester,
      String symbol,
      String id,
    ) async {
      await tapKey(tester, 'row-menu-$symbol');
      await tapKey(tester, 'edit-groups');
      await tapKey(tester, 'group-check-$id');
      await tapKey(tester, 'groups-done');
    }

    bool selected(WidgetTester tester, String key) =>
        tester.widget<ChoiceChip>(find.byKey(Key(key))).selected;

    testWidgets('a new group is shown; symbols are added from All and kept',
        (tester) async {
      await openApp(tester);
      expect(selected(tester, 'list-all'), isTrue);
      await createGroup(tester, 'Majors');
      expect(find.widgetWithText(ChoiceChip, 'Majors'), findsOneWidget);
      expect(selected(tester, 'list-g1'), isTrue);
      expect(find.text(zh.emptyGroupHint), findsOneWidget);

      await tapKey(tester, 'list-all');
      await toggleMembership(tester, 'BTCUSDT', 'g1');
      expect(find.text('ETHUSDT'), findsOneWidget, reason: 'All unchanged');
      await tapKey(tester, 'list-g1');
      expect(find.text('BTCUSDT'), findsOneWidget);
      expect(find.text('ETHUSDT'), findsNothing);

      final restarted = AppState(SettingsStore());
      await restarted.load();
      await openApp(tester, appState: restarted);
      expect(selected(tester, 'list-g1'), isTrue);
      expect(find.text('BTCUSDT'), findsOneWidget);
      expect(find.text('ETHUSDT'), findsNothing);
      await tapKey(tester, 'list-all');
      expect(find.text('ETHUSDT'), findsOneWidget);
    });

    testWidgets('a symbol can be in several groups', (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await createGroup(tester, 'Watching');
      await tapKey(tester, 'list-all');
      await toggleMembership(tester, 'BTCUSDT', 'g1');
      await toggleMembership(tester, 'BTCUSDT', 'g2');
      await tapKey(tester, 'row-menu-BTCUSDT');
      await tapKey(tester, 'edit-groups');
      for (final id in ['g1', 'g2']) {
        expect(
          tester
              .widget<CheckboxListTile>(find.byKey(Key('group-check-$id')))
              .value,
          isTrue,
        );
      }
      await tapKey(tester, 'groups-done');
      expect(find.text('BTCUSDT'), findsOneWidget);
      expect(state.symbolsOf(const ListId.group('g2')), ['BTCUSDT']);
    });

    testWidgets('the groups dialog shows a hint without groups',
        (tester) async {
      await openApp(tester);
      await tapKey(tester, 'row-menu-BTCUSDT');
      await tapKey(tester, 'edit-groups');
      expect(find.text(zh.noGroupsHint), findsOneWidget);
      await tapKey(tester, 'groups-done');
    });

    testWidgets('adding while a group is shown adds to the group too',
        (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'add-symbol');
      await tester.enterText(
        find.byKey(const Key('symbol-search-field')),
        'sol',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'SOLUSDT'));
      await tester.pumpAndSettle();
      expect(find.text('SOLUSDT'), findsOneWidget);
      expect(state.watchlist, contains('SOLUSDT'));
      expect(state.symbolsOf(const ListId.group('g1')), ['SOLUSDT']);

      await tapKey(tester, 'add-symbol');
      await tester.enterText(
        find.byKey(const Key('symbol-search-field')),
        'sol',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'SOLUSDT'));
      await tester.pumpAndSettle();
      expect(
        find.text(zh.symbolAlreadyInGroup('SOLUSDT', 'Majors')),
        findsOneWidget,
      );
    });

    testWidgets('removing in a group keeps the symbol in All, in All not',
        (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await createGroup(tester, 'Watching');
      await tapKey(tester, 'list-all');
      await toggleMembership(tester, 'BTCUSDT', 'g1');
      await toggleMembership(tester, 'BTCUSDT', 'g2');
      await tapKey(tester, 'list-g1');
      await tapKey(tester, 'remove-BTCUSDT');
      expect(find.text('BTCUSDT'), findsNothing);
      await tapKey(tester, 'list-all');
      expect(find.text('BTCUSDT'), findsOneWidget);
      await tapKey(tester, 'list-g2');
      expect(find.text('BTCUSDT'), findsOneWidget);

      await tapKey(tester, 'list-all');
      await tapKey(tester, 'remove-BTCUSDT');
      await tapKey(tester, 'list-g2');
      expect(find.text('BTCUSDT'), findsNothing);
      expect(state.watchlist, isNot(contains('BTCUSDT')));
    });

    testWidgets('rename refuses empty, duplicate and reserved names',
        (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Watching');
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'list-g2');

      Future<void> rename(String name) async {
        await tapKey(tester, 'app-menu');
        await tapKey(tester, 'menu-rename-group');
        await saveName(tester, name);
      }

      await rename('  ');
      expect(find.text(zh.groupNameEmpty), findsOneWidget);
      await saveName(tester, 'watching');
      expect(find.text(zh.groupNameDuplicate), findsOneWidget);
      await saveName(tester, zh.listAll);
      expect(find.text(zh.groupNameDuplicate), findsOneWidget);
      await tapKey(tester, 'group-name-cancel');
      expect(find.byKey(const Key('group-name-field')), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Majors'), findsOneWidget);

      await rename('Large caps');
      expect(find.byKey(const Key('group-name-field')), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Large caps'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Majors'), findsNothing);
    });

    testWidgets('delete asks first and keeps the symbols in All',
        (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'list-all');
      await toggleMembership(tester, 'BTCUSDT', 'g1');
      await tapKey(tester, 'list-g1');

      await tapKey(tester, 'app-menu');
      await tapKey(tester, 'menu-delete-group');
      expect(find.text(zh.deleteGroupMessage('Majors')), findsOneWidget);
      await tapKey(tester, 'cancel-delete-group');
      expect(selected(tester, 'list-g1'), isTrue);

      await tapKey(tester, 'app-menu');
      await tapKey(tester, 'menu-delete-group');
      await tapKey(tester, 'confirm-delete-group');
      expect(find.byKey(const Key('list-g1')), findsNothing);
      expect(selected(tester, 'list-all'), isTrue);
      expect(find.text('BTCUSDT'), findsOneWidget);
      expect(find.text('ETHUSDT'), findsOneWidget);
    });

    testWidgets('All cannot be renamed or deleted', (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'list-all');
      await tapKey(tester, 'app-menu');
      expect(find.byKey(const Key('menu-language')), findsOneWidget);
      expect(find.byKey(const Key('menu-rename-group')), findsNothing);
      expect(find.byKey(const Key('menu-delete-group')), findsNothing);
    });

    testWidgets('each list keeps its own sort', (tester) async {
      await state.addSymbol('SOLUSDT');
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'list-all');
      for (final symbol in ['BTCUSDT', 'ETHUSDT', 'SOLUSDT']) {
        await toggleMembership(tester, symbol, 'g1');
      }
      await tapKey(tester, 'list-g1');
      await tapKey(tester, 'sort-button');
      await tapKey(tester, 'sort-name-desc');

      double top(String symbol) => tester.getTopLeft(find.text(symbol)).dy;
      expect(top('SOLUSDT'), lessThan(top('ETHUSDT')));
      expect(top('ETHUSDT'), lessThan(top('BTCUSDT')));
      await tapKey(tester, 'list-all');
      expect(top('BTCUSDT'), lessThan(top('ETHUSDT')));
      expect(top('ETHUSDT'), lessThan(top('SOLUSDT')));
      await tapKey(tester, 'list-g1');
      expect(top('SOLUSDT'), lessThan(top('BTCUSDT')));
    });

    testWidgets('a chart opened from a group goes back to the group',
        (tester) async {
      await openApp(tester);
      await createGroup(tester, 'Majors');
      await tapKey(tester, 'list-all');
      await toggleMembership(tester, 'ETHUSDT', 'g1');
      await tapKey(tester, 'list-g1');
      await tester.tap(find.text('ETHUSDT'));
      await tester.pumpAndSettle();
      expect(find.byType(ChartScreen), findsOneWidget);
      await tapBack(tester);
      expect(selected(tester, 'list-g1'), isTrue);
      expect(find.text('ETHUSDT'), findsOneWidget);
      expect(find.text('BTCUSDT'), findsNothing);
    });

    testWidgets('chips and dialogs follow the language', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await openApp(tester);
      expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
      expect(find.text('New group'), findsOneWidget);
      await tapKey(tester, 'new-group');
      expect(find.text('Group name'), findsOneWidget);
      await saveName(tester, '');
      expect(find.text('Enter a group name'), findsOneWidget);
      await saveName(tester, 'Majors');
      await tapKey(tester, 'app-menu');
      await tapKey(tester, 'menu-delete-group');
      expect(
        find.text('Delete the group "Majors"? Its symbols stay in All.'),
        findsOneWidget,
      );
      await tapKey(tester, 'cancel-delete-group');
    });
  });

  group('drawings', () {
    late FakeRepository repo;

    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );

    CandleChartPainter painter(WidgetTester tester) =>
        tester.widget<CustomPaint>(painterFinder).painter!
            as CandleChartPainter;

    /// The geometry the chart paints and handles gestures with.
    ChartFrame frame(WidgetTester tester) =>
        painter(tester).frame(tester.getSize(painterFinder));

    /// [local] (in the chart's coordinates) on the screen.
    Offset onScreen(WidgetTester tester, Offset local) =>
        tester.getTopLeft(painterFinder) + local;

    /// A point in the price pane, [fraction] of its height from the top.
    Offset inPricePane(ChartFrame f, double fraction) => Offset(
          f.chartWidth / 2,
          f.layout.priceTop + f.layout.priceHeight * fraction,
        );

    bool toolSelected(WidgetTester tester, String key) =>
        tester.widget<IconButton>(find.byKey(Key(key))).isSelected ?? false;

    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    Future<void> openChart(
      WidgetTester tester, [
      String symbol = 'BTCUSDT',
    ]) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text(symbol));
      await tester.pumpAndSettle();
    }

    /// Starts the app again from the stored settings and opens BTCUSDT.
    Future<void> restart(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      state = AppState(SettingsStore());
      await state.load();
      await openChart(tester);
    }

    /// Adds a horizontal line at the snapped price [fraction] of the price
    /// pane from the top; returns its price.
    Future<double> addLine(WidgetTester tester, double fraction) async {
      final f = frame(tester);
      final price = snapPrice(f.priceAt(inPricePane(f, fraction).dy));
      await state.addDrawing('BTCUSDT', HorizontalLine(price: price));
      await tester.pumpAndSettle();
      return price;
    }

    /// Taps the line at [price] to select it.
    Future<void> tapLine(WidgetTester tester, double price) async {
      final f = frame(tester);
      await tester.tapAt(
        onScreen(tester, Offset(f.chartWidth / 2, f.yOf(price))),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the tool and one tap place a line at the snapped price',
        (tester) async {
      await openChart(tester);
      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      expect(toolSelected(tester, 'tool-hline'), isTrue);

      final f = frame(tester);
      final at = inPricePane(f, 0.3);
      // SC-001: two taps (the tool, then the chart).
      await tester.tapAt(onScreen(tester, at));
      await tester.pumpAndSettle();

      final placed =
          HorizontalLine(id: 'd1', price: snapPrice(f.priceAt(at.dy)));
      expect(state.drawingsFor('BTCUSDT'), [placed]);
      expect(painter(tester).drawings, [placed]);
      expect(toolSelected(tester, 'tool-hline'), isFalse, reason: 'put away');
    });

    testWidgets('a tap outside the price pane places nothing', (tester) async {
      await openChart(tester);
      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      final f = frame(tester);
      // On the price axis, right of the plot area.
      await tester.tapAt(
        onScreen(tester, Offset(f.chartWidth + 20, inPricePane(f, 0.5).dy)),
      );
      await tester.pumpAndSettle();
      expect(state.drawingsFor('BTCUSDT'), isEmpty);
      expect(toolSelected(tester, 'tool-hline'), isTrue);
    });

    testWidgets('dragging the selected line moves it and persists',
        (tester) async {
      await openChart(tester);
      final price = await addLine(tester, 0.4);
      await tapLine(tester, price);
      expect(painter(tester).selectedDrawingId, 'd1');

      final f = frame(tester);
      final y0 = f.yOf(price);
      await tester.dragFrom(
        onScreen(tester, Offset(f.chartWidth / 2, y0)),
        const Offset(0, 40),
      );
      await tester.pumpAndSettle();

      final moved = snapPrice(price + f.priceAt(y0 + 40) - f.priceAt(y0));
      expect(state.drawingsFor('BTCUSDT'), [
        HorizontalLine(id: 'd1', price: moved),
      ]);
      expect(state.viewFor('BTCUSDT', '1d'), isNull, reason: 'no pan');
      await restart(tester);
      expect(state.drawingsFor('BTCUSDT'), [
        HorizontalLine(id: 'd1', price: moved),
      ]);
    });

    testWidgets('a selected line is deleted for good', (tester) async {
      await openChart(tester);
      expect(find.byKey(const Key('drawing-delete')), findsNothing);
      final price = await addLine(tester, 0.5);
      await tapLine(tester, price);
      await tester.tap(find.byKey(const Key('drawing-delete')));
      await tester.pumpAndSettle();

      expect(state.drawingsFor('BTCUSDT'), isEmpty);
      expect(painter(tester).drawings, isEmpty);
      expect(find.byKey(const Key('drawing-delete')), findsNothing);
      await restart(tester);
      expect(state.drawingsFor('BTCUSDT'), isEmpty);
    });

    testWidgets('a tap away from every line clears the selection',
        (tester) async {
      await openChart(tester);
      final price = await addLine(tester, 0.5);
      await tapLine(tester, price);
      expect(painter(tester).selectedDrawingId, 'd1');
      await tester.tapAt(onScreen(tester, inPricePane(frame(tester), 0.1)));
      await tester.pumpAndSettle();
      expect(painter(tester).selectedDrawingId, isNull);
    });

    testWidgets(
        'a line shows on every interval and after a restart only on '
        'its symbol', (tester) async {
      await openChart(tester);
      final price = await addLine(tester, 0.5);
      final line = HorizontalLine(id: 'd1', price: price);

      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(painter(tester).drawings, [line]);

      await restart(tester);
      expect(painter(tester).drawings, [line]);
      await tapBack(tester);
      await tester.tap(find.text('ETHUSDT'));
      await tester.pumpAndSettle();
      expect(painter(tester).drawings, isEmpty);
    });

    testWidgets('a line outside the range does not change the axis',
        (tester) async {
      await openChart(tester);
      final before = frame(tester);
      await state.addDrawing('BTCUSDT', const HorizontalLine(price: 1e6));
      await tester.pumpAndSettle();
      final after = frame(tester);
      expect(painter(tester).drawings, hasLength(1));
      expect(after.lo, before.lo);
      expect(after.hi, before.hi);
    });

    testWidgets(
        'without a tool a drag pans and a long press shows the '
        'crosshair', (tester) async {
      await openChart(tester);
      final price = await addLine(tester, 0.5);
      final newest = priceLegend(tester);

      // A drag starting on a line that is not selected pans the chart.
      final f = frame(tester);
      await tester.dragFrom(
        onScreen(tester, Offset(f.chartWidth / 2, f.yOf(price))),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(state.viewFor('BTCUSDT', '1d'), isNotNull);
      expect(priceLegend(tester), isNot(newest));
      expect(state.drawingsFor('BTCUSDT'), [
        HorizontalLine(id: 'd1', price: price),
      ]);

      final scrolled = priceLegend(tester);
      final gesture = await tester.startGesture(
        onScreen(tester,
            inPricePane(frame(tester), 0.8) - Offset(f.chartWidth * 0.4, 0)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(priceLegend(tester), isNot(scrolled), reason: 'crosshair');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(state.drawingsFor('BTCUSDT'), hasLength(1));
    });

    group('trend lines', () {
      Future<void> chooseTrend(WidgetTester tester) async {
        await tester.tap(find.byKey(const Key('tool-trend')));
        await tester.pumpAndSettle();
      }

      ChartPoint pointAt(ChartFrame f, Offset p) =>
          ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy));

      /// The first point: lower left of the price pane.
      Offset first(ChartFrame f) => Offset(
            f.chartWidth * 0.3,
            f.layout.priceTop + f.layout.priceHeight * 0.7,
          );

      /// The second point: upper right, at [x] of the plot width.
      Offset second(ChartFrame f, [double x = 0.7]) => Offset(
            f.chartWidth * x,
            f.layout.priceTop + f.layout.priceHeight * 0.3,
          );

      /// Draws a line with the tool (3 taps); returns it as stored.
      Future<TrendLine> draw(WidgetTester tester, [double x = 0.7]) async {
        await chooseTrend(tester);
        final f = frame(tester);
        await tester.tapAt(onScreen(tester, first(f)));
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, second(f, x)));
        await tester.pumpAndSettle();
        return state.drawingsFor('BTCUSDT').single as TrendLine;
      }

      /// The screen-independent ends of [line] in [f].
      (Offset, Offset) endsOf(ChartFrame f, TrendLine line) => (
            Offset(f.xOfTime(line.a.time), f.yOf(line.a.price)),
            Offset(f.xOfTime(line.b.time), f.yOf(line.b.price)),
          );

      testWidgets(
          'two taps create a line through the tapped moments and '
          'prices, with a preview after the first', (tester) async {
        await openChart(tester);
        await chooseTrend(tester);
        final f = frame(tester);
        await tester.tapAt(onScreen(tester, first(f)));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
        final preview = painter(tester).preview;
        expect(preview, isA<TrendLine>());
        expect((preview! as TrendLine).a, pointAt(f, first(f)));

        // SC-001: three taps (the tool, then two points).
        await tester.tapAt(onScreen(tester, second(f)));
        await tester.pumpAndSettle();
        // Trend line prices are not snapped; the tap position goes through a
        // screen-to-local conversion, so prices agree to rounding only.
        final line = state.drawingsFor('BTCUSDT').single as TrendLine;
        final a = pointAt(f, first(f));
        final b = pointAt(f, second(f));
        expect(line.id, 'd1');
        expect(line.a.time, a.time);
        expect(line.b.time, b.time);
        expect(line.a.price, closeTo(a.price, 1e-9));
        expect(line.b.price, closeTo(b.price, 1e-9));
        expect(painter(tester).preview, isNull);
        expect(toolSelected(tester, 'tool-trend'), isFalse, reason: 'put away');
      });

      testWidgets('dragging an end moves only that end', (tester) async {
        await openChart(tester);
        final line = await draw(tester);
        final f = frame(tester);
        final (pa, pb) = endsOf(f, line);
        await tester.tapAt(onScreen(tester, (pa + pb) / 2));
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, 'd1');

        const by = Offset(-30, 20);
        await tester.dragFrom(onScreen(tester, pb), by);
        await tester.pumpAndSettle();
        final to = pb + by;
        final dt = f.timeAt(to.dx).difference(f.timeAt(pb.dx));
        final dp = f.priceAt(to.dy) - f.priceAt(pb.dy);
        expect(state.drawingsFor('BTCUSDT'), [
          line.withEnd(1, line.b.moveBy(dt, dp)),
        ]);
        expect(
          (state.drawingsFor('BTCUSDT').single as TrendLine).a,
          line.a,
        );
      });

      testWidgets(
          'dragging the body moves both points by the same time and '
          'price', (tester) async {
        await openChart(tester);
        final line = await draw(tester);
        final f = frame(tester);
        final (pa, pb) = endsOf(f, line);
        final mid = (pa + pb) / 2;
        await tester.tapAt(onScreen(tester, mid));
        await tester.pumpAndSettle();

        const by = Offset(40, 30);
        await tester.dragFrom(onScreen(tester, mid), by);
        await tester.pumpAndSettle();
        final dt = f.timeAt(mid.dx + by.dx).difference(f.timeAt(mid.dx));
        final dp = f.priceAt(mid.dy + by.dy) - f.priceAt(mid.dy);
        expect(state.drawingsFor('BTCUSDT'), [line.moveBy(dt, dp)]);
      });

      testWidgets('switching the interval and restarting keep both points',
          (tester) async {
        await openChart(tester);
        final line = await draw(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect(painter(tester).drawings, [line]);
        await restart(tester);
        expect(painter(tester).drawings, [line]);
      });

      testWidgets(
          'an end in the empty area keeps its moment when a candle '
          'arrives', (tester) async {
        await openChart(tester);
        await tester.drag(find.byType(CandleChart), const Offset(-2000, 0));
        await tester.pumpAndSettle();
        final line = await draw(tester, 0.95);
        expect(
          line.b.time.isAfter(FakeRepository.candleAt(299).time),
          isTrue,
          reason: 'after the newest candle',
        );

        repo.pushCandle(FakeRepository.candleAt(300));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), [line]);
        expect(painter(tester).drawings, [line]);
      });

      testWidgets('switching the interval after one tap creates nothing',
          (tester) async {
        await openChart(tester);
        await chooseTrend(tester);
        await tester.tapAt(onScreen(tester, first(frame(tester))));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect(painter(tester).preview, isNull);
        expect(toolSelected(tester, 'tool-trend'), isFalse);

        await tester.tapAt(onScreen(tester, second(frame(tester))));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
      });

      testWidgets('putting the tool away after one tap creates nothing',
          (tester) async {
        await openChart(tester);
        await chooseTrend(tester);
        await tester.tapAt(onScreen(tester, first(frame(tester))));
        await tester.pumpAndSettle();
        await chooseTrend(tester);
        expect(painter(tester).preview, isNull);

        await chooseTrend(tester);
        await tester.tapAt(onScreen(tester, second(frame(tester))));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty, reason: 'first point');
        expect(painter(tester).preview, isNotNull);
      });
    });

    group('Fibonacci retracements', () {
      Future<void> chooseFib(WidgetTester tester) async {
        await tester.tap(find.byKey(const Key('tool-fib')));
        await tester.pumpAndSettle();
      }

      ChartPoint pointAt(ChartFrame f, Offset p) =>
          ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy));

      /// The first point: upper right, so the second is earlier in time.
      Offset first(ChartFrame f) => Offset(
            f.chartWidth * 0.7,
            f.layout.priceTop + f.layout.priceHeight * 0.3,
          );

      /// The second point: lower left.
      Offset second(ChartFrame f) => Offset(
            f.chartWidth * 0.3,
            f.layout.priceTop + f.layout.priceHeight * 0.7,
          );

      /// Draws a retracement with the tool (3 taps); returns it as stored.
      Future<FibRetracement> draw(WidgetTester tester) async {
        await chooseFib(tester);
        final f = frame(tester);
        await tester.tapAt(onScreen(tester, first(f)));
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, second(f)));
        await tester.pumpAndSettle();
        return state.drawingsFor('BTCUSDT').single as FibRetracement;
      }

      /// Where [fib]'s points are drawn in [f].
      (Offset, Offset) pointsOf(ChartFrame f, FibRetracement fib) => (
            Offset(f.xOfTime(fib.first.time), f.yOf(fib.first.price)),
            Offset(f.xOfTime(fib.second.time), f.yOf(fib.second.price)),
          );

      testWidgets(
          'three taps place it with the points in the order set, with a '
          'preview after the first', (tester) async {
        await openChart(tester);
        await chooseFib(tester);
        expect(toolSelected(tester, 'tool-fib'), isTrue);
        final f = frame(tester);
        await tester.tapAt(onScreen(tester, first(f)));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
        final preview = painter(tester).preview;
        expect(preview, isA<FibRetracement>());
        // The tap goes through a screen-to-local conversion, so the price
        // agrees to rounding only.
        final previewFirst = (preview! as FibRetracement).first;
        expect(previewFirst.time, pointAt(f, first(f)).time);
        expect(previewFirst.price, closeTo(pointAt(f, first(f)).price, 1e-9));

        // SC-001: three taps (the tool, then two points).
        await tester.tapAt(onScreen(tester, second(f)));
        await tester.pumpAndSettle();
        final fib = state.drawingsFor('BTCUSDT').single as FibRetracement;
        final a = pointAt(f, first(f));
        final b = pointAt(f, second(f));
        expect(fib.id, 'd1');
        expect(fib.first.time, a.time);
        expect(fib.second.time, b.time);
        expect(fib.first.price, closeTo(a.price, 1e-9));
        expect(fib.second.price, closeTo(b.price, 1e-9));
        expect(fib.second.time.isBefore(fib.first.time), isTrue,
            reason: 'not reordered by time');
        expect(painter(tester).preview, isNull);
        expect(toolSelected(tester, 'tool-fib'), isFalse, reason: 'put away');
      });

      testWidgets('a second tap at the first moment keeps waiting',
          (tester) async {
        await openChart(tester);
        await chooseFib(tester);
        final f = frame(tester);
        await tester.tapAt(onScreen(tester, first(f)));
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, Offset(first(f).dx, second(f).dy)));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
        expect(painter(tester).preview, isA<FibRetracement>());
        expect(toolSelected(tester, 'tool-fib'), isTrue);

        await tester.tapAt(onScreen(tester, second(f)));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), hasLength(1));
      });

      testWidgets('changing the tool or the interval drops the first point',
          (tester) async {
        await openChart(tester);
        await chooseFib(tester);
        await tester.tapAt(onScreen(tester, first(frame(tester))));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tool-trend')));
        await tester.pumpAndSettle();
        expect(painter(tester).preview, isNull);

        await chooseFib(tester);
        await tester.tapAt(onScreen(tester, first(frame(tester))));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect(painter(tester).preview, isNull);
        expect(toolSelected(tester, 'tool-fib'), isFalse);
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
      });

      testWidgets('a selected retracement offers delete but no alert',
          (tester) async {
        await openChart(tester);
        final fib = await draw(tester);
        final (pf, _) = pointsOf(frame(tester), fib);
        await tester.tapAt(onScreen(tester, pf));
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, 'd1');
        expect(find.byKey(const Key('drawing-delete')), findsOneWidget);
        expect(find.byKey(const Key('drawing-alert')), findsNothing);

        await tester.tap(find.byKey(const Key('drawing-delete')));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
      });

      testWidgets('dragging a point moves only it; dragging the line moves all',
          (tester) async {
        await openChart(tester);
        final fib = await draw(tester);
        final f = frame(tester);
        final (pf, _) = pointsOf(f, fib);
        await tester.tapAt(onScreen(tester, pf));
        await tester.pumpAndSettle();

        const by = Offset(-30, 20);
        await tester.dragFrom(onScreen(tester, pf), by);
        await tester.pumpAndSettle();
        final dt = f.timeAt(pf.dx + by.dx).difference(f.timeAt(pf.dx));
        final dp = f.priceAt(pf.dy + by.dy) - f.priceAt(pf.dy);
        final ended = fib.withEnd(0, fib.first.moveBy(dt, dp));
        expect(state.drawingsFor('BTCUSDT'), [ended]);

        // The middle of the joining line moves the whole drawing.
        final (pf2, ps2) = pointsOf(f, ended);
        final mid = (pf2 + ps2) / 2;
        const by2 = Offset(40, 30);
        await tester.dragFrom(onScreen(tester, mid), by2);
        await tester.pumpAndSettle();
        final dt2 = f.timeAt(mid.dx + by2.dx).difference(f.timeAt(mid.dx));
        final dp2 = f.priceAt(mid.dy + by2.dy) - f.priceAt(mid.dy);
        expect(state.drawingsFor('BTCUSDT'), [ended.moveBy(dt2, dp2)]);
      });

      testWidgets(
          'panning and zooming leave it stored as it was; the interval and '
          'a restart keep it', (tester) async {
        await openChart(tester);
        final fib = await draw(tester);

        await tester.drag(find.byType(CandleChart), const Offset(200, 0));
        await tester.pumpAndSettle();
        final centre = tester.getCenter(find.byType(CandleChart));
        final g1 = await tester.startGesture(centre - const Offset(40, 0));
        final g2 = await tester.startGesture(centre + const Offset(40, 0));
        await g1.moveBy(const Offset(-40, 0));
        await g2.moveBy(const Offset(40, 0));
        await g1.up();
        await g2.up();
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), [fib]);

        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect(painter(tester).drawings, [fib]);
        await restart(tester);
        expect(painter(tester).drawings, [fib]);
        await tapBack(tester);
        await tester.tap(find.text('ETHUSDT'));
        await tester.pumpAndSettle();
        expect(painter(tester).drawings, isEmpty);
      });

      testWidgets('the tool tooltip in both languages', (tester) async {
        await openChart(tester);
        expect(
          tester.widget<IconButton>(find.byKey(const Key('tool-fib'))).tooltip,
          AppStringsZhHant().toolFibonacci,
        );
        await state.setLanguage(AppLanguage.en);
        await tester.pumpAndSettle();
        expect(
          tester.widget<IconButton>(find.byKey(const Key('tool-fib'))).tooltip,
          'Fibonacci retracement',
        );
      });
    });

    group('text notes', () {
      final zh = AppStringsZhHant();
      final dialog = find.byKey(const Key('note-dialog'));
      final field = find.byKey(const Key('note-field'));

      Finder inDialog(String text) =>
          find.descendant(of: dialog, matching: find.text(text));

      bool saveEnabled(WidgetTester tester) =>
          tester
              .widget<TextButton>(find.byKey(const Key('note-save')))
              .onPressed !=
          null;

      String fieldText(WidgetTester tester) =>
          tester.widget<TextField>(field).controller!.text;

      /// Where the text tool is tapped.
      Offset spot(ChartFrame f) => Offset(
            f.chartWidth * 0.4,
            f.layout.priceTop + f.layout.priceHeight * 0.4,
          );

      /// Chooses the text tool and taps [spot]: the dialog opens.
      Future<void> tapWithTool(WidgetTester tester) async {
        await tester.tap(find.byKey(const Key('tool-text')));
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, spot(frame(tester))));
        await tester.pumpAndSettle();
      }

      /// Stores a note at [spot] and selects it by tapping its anchor.
      Future<TextNote> addAndSelect(WidgetTester tester) async {
        final f = frame(tester);
        final p = spot(f);
        final note = (await state.addDrawing(
          'BTCUSDT',
          TextNote(at: ChartPoint(f.timeAt(p.dx), f.priceAt(p.dy)), text: 'x'),
        ))! as TextNote;
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, p));
        await tester.pumpAndSettle();
        return note;
      }

      testWidgets(
          'the tool and one tap open the dialog; save stores the trimmed '
          'text at the tapped place', (tester) async {
        await openChart(tester);
        await tapWithTool(tester);
        expect(dialog, findsOneWidget);
        expect(inDialog(zh.noteAddTitle), findsOneWidget);
        expect(inDialog(zh.save), findsOneWidget);
        expect(inDialog(zh.cancel), findsOneWidget);
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
        expect(saveEnabled(tester), isFalse);

        await tester.enterText(field, '   ');
        await tester.pump();
        expect(saveEnabled(tester), isFalse, reason: 'spaces only');

        await tester.enterText(field, '  breakout\n');
        await tester.pump();
        expect(saveEnabled(tester), isTrue);
        await tester.tap(find.byKey(const Key('note-save')));
        await tester.pumpAndSettle();

        expect(dialog, findsNothing);
        final f = frame(tester);
        final note = state.drawingsFor('BTCUSDT').single as TextNote;
        expect(note.id, 'd1');
        expect(note.text, 'breakout');
        expect(note.at.time, f.timeAt(spot(f).dx));
        expect(note.at.price, closeTo(f.priceAt(spot(f).dy), 1e-9));
        expect(painter(tester).drawings, [note]);
        expect(toolSelected(tester, 'tool-text'), isFalse, reason: 'put away');
      });

      testWidgets('cancel creates nothing and puts the tool away',
          (tester) async {
        await openChart(tester);
        await tapWithTool(tester);
        await tester.enterText(field, 'breakout');
        await tester.tap(find.byKey(const Key('note-cancel')));
        await tester.pumpAndSettle();
        expect(dialog, findsNothing);
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
        expect(toolSelected(tester, 'tool-text'), isFalse);
      });

      testWidgets('the field stops at 100 characters and shows the limit',
          (tester) async {
        await openChart(tester);
        await tapWithTool(tester);
        await tester.enterText(field, 'x' * 120);
        await tester.pump();
        expect(fieldText(tester), 'x' * TextNote.maxLength);
        expect(inDialog('100/100'), findsOneWidget);
        await tester.tap(find.byKey(const Key('note-save')));
        await tester.pumpAndSettle();
        expect(
          (state.drawingsFor('BTCUSDT').single as TextNote).text,
          'x' * TextNote.maxLength,
        );
      });

      testWidgets(
          'a selected note offers edit and delete but no alert; edit saves, '
          'cancel keeps; a restart keeps the text', (tester) async {
        await openChart(tester);
        expect(find.byKey(const Key('drawing-edit')), findsNothing);
        await addAndSelect(tester);
        expect(painter(tester).selectedDrawingId, 'd1');
        expect(find.byKey(const Key('drawing-edit')), findsOneWidget);
        expect(find.byKey(const Key('drawing-delete')), findsOneWidget);
        expect(find.byKey(const Key('drawing-alert')), findsNothing);

        await tester.tap(find.byKey(const Key('drawing-edit')));
        await tester.pumpAndSettle();
        expect(inDialog(zh.noteEditTitle), findsOneWidget);
        expect(fieldText(tester), 'x');
        await tester.enterText(field, 'false breakout');
        await tester.pump();
        await tester.tap(find.byKey(const Key('note-save')));
        await tester.pumpAndSettle();
        expect((state.drawingsFor('BTCUSDT').single as TextNote).text,
            'false breakout');

        await tester.tap(find.byKey(const Key('drawing-edit')));
        await tester.pumpAndSettle();
        expect(fieldText(tester), 'false breakout');
        await tester.enterText(field, 'something else');
        await tester.tap(find.byKey(const Key('note-cancel')));
        await tester.pumpAndSettle();
        expect((state.drawingsFor('BTCUSDT').single as TextNote).text,
            'false breakout');

        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect((painter(tester).drawings.single as TextNote).text,
            'false breakout');
        await restart(tester);
        expect((state.drawingsFor('BTCUSDT').single as TextNote).text,
            'false breakout');
        await tapBack(tester);
        await tester.tap(find.text('ETHUSDT'));
        await tester.pumpAndSettle();
        expect(painter(tester).drawings, isEmpty);
      });

      testWidgets('dragging a selected note moves it; delete removes it',
          (tester) async {
        await openChart(tester);
        final note = await addAndSelect(tester);
        final f = frame(tester);
        // Inside the box, right of the anchor.
        final from = spot(f) + const Offset(6, 0);
        const by = Offset(40, 30);
        await tester.dragFrom(onScreen(tester, from), by);
        await tester.pumpAndSettle();
        final dt = f.timeAt(from.dx + by.dx).difference(f.timeAt(from.dx));
        final dp = f.priceAt(from.dy + by.dy) - f.priceAt(from.dy);
        final expected = note.moveBy(dt, dp);
        final moved = state.drawingsFor('BTCUSDT').single as TextNote;
        expect(moved.at.time, expected.at.time);
        expect(moved.at.price, closeTo(expected.at.price, 1e-9));
        expect(moved.text, note.text);

        await tester.tap(find.byKey(const Key('drawing-delete')));
        await tester.pumpAndSettle();
        expect(state.drawingsFor('BTCUSDT'), isEmpty);
      });

      testWidgets(
          'English texts; a note text is not translated when the language '
          'changes', (tester) async {
        await openChart(tester);
        expect(
          tester.widget<IconButton>(find.byKey(const Key('tool-text'))).tooltip,
          zh.toolText,
        );
        await addAndSelect(tester);
        await state.setLanguage(AppLanguage.en);
        await tester.pumpAndSettle();
        expect(
          tester.widget<IconButton>(find.byKey(const Key('tool-text'))).tooltip,
          'Text',
        );
        expect(
          tester
              .widget<IconButton>(find.byKey(const Key('drawing-edit')))
              .tooltip,
          'Edit text',
        );
        expect((painter(tester).drawings.single as TextNote).text, 'x');

        await tester.tap(find.byKey(const Key('drawing-edit')));
        await tester.pumpAndSettle();
        expect(inDialog('Edit text'), findsOneWidget);
        await tester.tap(find.byKey(const Key('note-cancel')));
        await tester.pumpAndSettle();

        await tapWithTool(tester);
        expect(inDialog('Add text'), findsOneWidget);
        expect(inDialog('Enter text'), findsOneWidget);
        expect(inDialog('Save'), findsOneWidget);
        expect(inDialog('Cancel'), findsOneWidget);
      });
    });

    group('alerts', () {
      late FakeAlertNotifier notifier;

      Future<void> pumpAlerts(WidgetTester tester) async {
        repo = FakeRepository()..enableLive();
        await tester.pumpWidget(
          FinChartApp(state: state, repository: repo, notifier: notifier),
        );
        await tester.pumpAndSettle();
      }

      Future<void> openSymbol(WidgetTester tester, String symbol) async {
        await tester.tap(find.text(symbol));
        await tester.pumpAndSettle();
      }

      /// A line at [price] on [symbol] with an alert, set through the state.
      Future<String> alertLine(
        double price, {
        String symbol = 'BTCUSDT',
        AlertRepeat repeat = AlertRepeat.once,
      }) async {
        final line =
            await state.addDrawing(symbol, HorizontalLine(price: price));
        await state.setAlert(symbol, line!.id, repeat);
        return line.id;
      }

      /// Prices of [symbol] on every live price stream, delivered.
      Future<void> prices(
        WidgetTester tester,
        List<double> values, [
        String symbol = 'BTCUSDT',
      ]) async {
        for (final value in values) {
          repo.pushPriceToAll(symbol, value);
          await tester.pump();
        }
        await tester.pump();
      }

      Future<void> tapKey(WidgetTester tester, String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      Alert? alertOf(String id, [String symbol = 'BTCUSDT']) =>
          state.drawingsFor(symbol).firstWhere((d) => d.id == id).alert;

      setUp(() {
        notifier = FakeAlertNotifier();
      });

      testWidgets(
          'two taps turn on an alert on the selected line and ask '
          'for permission once', (tester) async {
        await pumpAlerts(tester);
        await openSymbol(tester, 'BTCUSDT');
        expect(find.byKey(const Key('drawing-alert')), findsNothing);
        final price = await addLine(tester, 0.5);
        await tapLine(tester, price);

        // SC-001: two taps after the selection.
        await tapKey(tester, 'drawing-alert');
        await tapKey(tester, 'alert-once');
        expect(alertOf('d1'), const Alert.on(AlertRepeat.once));
        expect(notifier.requests, 1);
        expect(painter(tester).drawings.single.alert, isNotNull);

        await tapKey(tester, 'drawing-alert');
        await tapKey(tester, 'alert-every');
        expect(alertOf('d1')!.repeat, AlertRepeat.everyTime);
        expect(notifier.requests, 1, reason: 'asked only once');

        await tapKey(tester, 'drawing-alert');
        await tapKey(tester, 'alert-off');
        expect(alertOf('d1')!.state, AlertState.off);
      });

      testWidgets(
          'a coloured line keeps its colour while its alert waits and after '
          'it fires (013 US3)', (tester) async {
        final green = DrawingStyle(color: drawingColors[4], size: 1);
        final id = await alertLine(51000);
        await state.setDrawingStyle('BTCUSDT', id, green);
        await pumpAlerts(tester);
        await openSymbol(tester, 'BTCUSDT');
        Drawing painted() =>
            painter(tester).drawings.firstWhere((d) => d.id == id);
        expect(painted().style, green);
        expect(painted().alert!.state, AlertState.waiting);
        var stroke = CandleChartPainter.strokeOf(painted(), false);
        expect(stroke.color, Color(drawingColors[4]));
        expect(stroke.dashed, isTrue, reason: 'waiting: dashed');

        await prices(tester, [50000, 51000.5]);
        await tester.pumpAndSettle();
        expect(alertOf(id)!.state, AlertState.triggered);
        expect(painted().style, green, reason: 'still green after firing');
        stroke = CandleChartPainter.strokeOf(painted(), false);
        expect(stroke.color, Color(drawingColors[4]));
        expect(stroke.dashed, isFalse, reason: 'triggered: solid');
      });

      testWidgets('a firing shows a SnackBar on the chart page',
          (tester) async {
        await alertLine(51000);
        await pumpAlerts(tester);
        await openSymbol(tester, 'BTCUSDT');
        await prices(tester, [50000, 51000.5]);
        expect(find.byKey(const Key('alert-snackbar')), findsOneWidget);
        expect(
          find.text(
              zh.alertFired(zh.titleOf('BTCUSDT'), '51000.00', '51000.50')),
          findsOneWidget,
        );
        expect(alertOf('d1')!.state, AlertState.triggered);
      });

      testWidgets(
          'a firing on the watchlist page opens the chart from its '
          'action', (tester) async {
        await alertLine(51000);
        await pumpAlerts(tester);
        await prices(tester, [50000, 51001]);
        expect(find.byKey(const Key('alert-snackbar')), findsOneWidget);
        // Let the SnackBar slide in before tapping its action.
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.byKey(const Key('alert-snackbar-open')));
        await tester.pumpAndSettle();
        expect(find.byType(ChartScreen), findsOneWidget);
        expect(find.widgetWithText(AppBar, 'BTCUSDT'), findsOneWidget);
      });

      testWidgets('every time does not fire twice within the quiet period',
          (tester) async {
        await alertLine(51000, repeat: AlertRepeat.everyTime);
        await pumpAlerts(tester);
        await prices(tester, [50000, 51001]);
        expect(find.byKey(const Key('alert-snackbar')), findsOneWidget);
        expect(alertOf('d1')!.watching, AlertSide.falling);
        ScaffoldMessenger.of(
          tester.element(find.byKey(const Key('alert-snackbar'))),
        ).removeCurrentSnackBar();
        await tester.pumpAndSettle();

        await prices(tester, [50999]);
        expect(find.byKey(const Key('alert-snackbar')), findsNothing);
      });

      testWidgets('an alert on a symbol outside the watchlist still fires',
          (tester) async {
        await alertLine(160, symbol: 'SOLUSDT');
        await pumpAlerts(tester);
        expect(state.watchlist, isNot(contains('SOLUSDT')));
        await prices(tester, [150, 160.5], 'SOLUSDT');
        expect(find.byKey(const Key('alert-snackbar')), findsOneWidget);
      });

      testWidgets('the alert list shows every symbol and changes alerts',
          (tester) async {
        await alertLine(51000);
        await alertLine(2600, symbol: 'ETHUSDT', repeat: AlertRepeat.everyTime);
        await pumpAlerts(tester);
        await tapKey(tester, 'alerts-button');
        expect(find.byType(AlertsScreen), findsOneWidget);
        expect(find.byKey(const Key('alert-row-BTCUSDT-d1')), findsOneWidget);
        expect(find.byKey(const Key('alert-row-ETHUSDT-d1')), findsOneWidget);
        expect(find.text(zh.alertStateWaiting), findsNWidgets(2));

        await tapKey(tester, 'alert-switch-BTCUSDT-d1');
        expect(alertOf('d1')!.state, AlertState.off);
        expect(find.text(zh.alertStateOff), findsOneWidget);

        await tapKey(tester, 'alert-menu-ETHUSDT-d1');
        await tapKey(tester, 'alert-menu-once');
        expect(alertOf('d1', 'ETHUSDT')!.repeat, AlertRepeat.once);

        await tapKey(tester, 'alert-menu-ETHUSDT-d1');
        await tapKey(tester, 'alert-menu-delete');
        expect(alertOf('d1', 'ETHUSDT'), isNull);
        expect(state.drawingsFor('ETHUSDT'), hasLength(1), reason: 'line kept');
        expect(find.byKey(const Key('alert-row-ETHUSDT-d1')), findsNothing);

        await tapKey(tester, 'alert-menu-BTCUSDT-d1');
        await tapKey(tester, 'alert-menu-chart');
        expect(find.byType(ChartScreen), findsOneWidget);
        expect(find.widgetWithText(AppBar, 'BTCUSDT'), findsOneWidget);

        // From the chart page too.
        await tapKey(tester, 'alerts-button');
        expect(find.byType(AlertsScreen), findsOneWidget);
      });

      testWidgets('an empty list shows the hint', (tester) async {
        await pumpAlerts(tester);
        await tapKey(tester, 'alerts-button');
        expect(find.text(zh.noAlertsHint), findsOneWidget);
      });

      testWidgets('the list says when notifications are off', (tester) async {
        notifier.current = NotificationPermission.denied;
        await alertLine(51000);
        await pumpAlerts(tester);
        await tapKey(tester, 'alerts-button');
        expect(find.byKey(const Key('notifications-off')), findsOneWidget);
        expect(find.byKey(const Key('notifications-allow')), findsNothing);
      });

      testWidgets('notifications not asked yet can be allowed from the list',
          (tester) async {
        await pumpAlerts(tester);
        await tapKey(tester, 'alerts-button');
        expect(find.byKey(const Key('notifications-off')), findsOneWidget);
        await tapKey(tester, 'notifications-allow');
        expect(notifier.requests, 1);
        expect(find.byKey(const Key('notifications-off')), findsNothing);
      });

      testWidgets('a restart keeps alerts and their states', (tester) async {
        await alertLine(51000);
        await pumpAlerts(tester);
        await prices(tester, [50000, 51001]);
        expect(alertOf('d1')!.state, AlertState.triggered);

        await tester.pumpWidget(const SizedBox());
        state = AppState(SettingsStore());
        await state.load();
        await pumpAlerts(tester);
        await tapKey(tester, 'alerts-button');
        expect(find.text(zh.alertStateTriggered), findsOneWidget);
      });

      testWidgets('a reload on /alerts shows the list over the watchlist',
          (tester) async {
        tester.binding.platformDispatcher.defaultRouteNameTestValue = '/alerts';
        addTearDown(
          tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
        );
        await alertLine(51000);
        await pumpAlerts(tester);
        expect(find.byType(AlertsScreen), findsOneWidget);
        expect(find.byKey(const Key('alert-row-BTCUSDT-d1')), findsOneWidget);
        await tapBack(tester);
        expect(find.text(zh.watchlistTitle), findsOneWidget);
      });
    });

    group('drawing style', () {
      Future<void> tapKey(WidgetTester tester, String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      /// Whether the sheet marks choice [key] as the current one.
      bool marked(WidgetTester tester, String key) => tester
          .widget<Semantics>(
            find
                .ancestor(
                    of: find.byKey(Key(key)), matching: find.byType(Semantics))
                .first,
          )
          .properties
          .selected!;

      Drawing stored(String id) =>
          state.drawingsFor('BTCUSDT').firstWhere((d) => d.id == id);

      Drawing painted(WidgetTester tester, String id) =>
          painter(tester).drawings.firstWhere((d) => d.id == id);

      /// A trend line across the middle of the price pane; returns where its
      /// middle is on the screen.
      Future<Offset> addTrend(WidgetTester tester) async {
        final f = frame(tester);
        final a = Offset(f.chartWidth * 0.3, inPricePane(f, 0.6).dy);
        final b = Offset(f.chartWidth * 0.7, inPricePane(f, 0.4).dy);
        await state.addDrawing(
          'BTCUSDT',
          TrendLine(
            a: ChartPoint(f.timeAt(a.dx), f.priceAt(a.dy)),
            b: ChartPoint(f.timeAt(b.dx), f.priceAt(b.dy)),
          ),
        );
        await tester.pumpAndSettle();
        final line = state.drawingsFor('BTCUSDT').last as TrendLine;
        final g = frame(tester);
        return onScreen(
          tester,
          Offset(
            (g.xOfTime(line.a.time) + g.xOfTime(line.b.time)) / 2,
            (g.yOf(line.a.price) + g.yOf(line.b.price)) / 2,
          ),
        );
      }

      testWidgets('no style button without a selection; a tool clears it',
          (tester) async {
        await openChart(tester);
        expect(find.byKey(const Key('drawing-style')), findsNothing);
        final price = await addLine(tester, 0.4);
        expect(find.byKey(const Key('drawing-style')), findsNothing);
        await tapLine(tester, price);
        expect(find.byKey(const Key('drawing-style')), findsOneWidget);
        expect(find.byKey(const Key('drawing-alert')), findsOneWidget);

        await tapKey(tester, 'tool-trend');
        expect(painter(tester).selectedDrawingId, isNull);
        for (final key in [
          'drawing-style',
          'drawing-alert',
          'drawing-edit',
          'drawing-delete',
        ]) {
          expect(find.byKey(Key(key)), findsNothing, reason: key);
        }
        await tapKey(tester, 'tool-trend');
        expect(toolSelected(tester, 'tool-trend'), isFalse);
        expect(find.byKey(const Key('drawing-style')), findsNothing);
      });

      testWidgets('three taps restyle a trend line at once (SC-001)',
          (tester) async {
        await openChart(tester);
        final middle = await addTrend(tester);
        await tester.tapAt(middle);
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, 'd1');

        await tapKey(tester, 'drawing-style');
        expect(find.byKey(const Key('style-sheet')), findsOneWidget);
        expect(find.text(zh.drawingStyleTitle), findsOneWidget);
        expect(find.text(zh.drawingWidthLabel), findsOneWidget);
        expect(marked(tester, 'style-color-0'), isTrue);
        expect(marked(tester, 'style-size-0'), isTrue);

        await tapKey(tester, 'style-color-3');
        expect(stored('d1').style.color, drawingColors[3]);
        expect(painted(tester, 'd1').style.color, drawingColors[3]);
        await tapKey(tester, 'style-size-3');
        final style = DrawingStyle(color: drawingColors[3], size: 3);
        expect(stored('d1').style, style);
        expect(painted(tester, 'd1').style, style);
        expect(find.byKey(const Key('style-sheet')), findsOneWidget,
            reason: 'the sheet stays open');
        expect(marked(tester, 'style-color-3'), isTrue);
        expect(marked(tester, 'style-color-0'), isFalse);
        expect(marked(tester, 'style-size-3'), isTrue);
      });

      testWidgets('horizontal lines and retracements restyle the same way',
          (tester) async {
        await openChart(tester);
        final price = await addLine(tester, 0.4);
        await tapLine(tester, price);
        await tapKey(tester, 'drawing-style');
        await tapKey(tester, 'style-color-1');
        await tapKey(tester, 'style-size-2');
        expect(
            stored('d1').style, DrawingStyle(color: drawingColors[1], size: 2));
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        final f = frame(tester);
        final first = Offset(f.chartWidth * 0.2, inPricePane(f, 0.8).dy);
        final second = Offset(f.chartWidth * 0.4, inPricePane(f, 0.2).dy);
        await state.addDrawing(
          'BTCUSDT',
          FibRetracement(
            first: ChartPoint(f.timeAt(first.dx), f.priceAt(first.dy)),
            second: ChartPoint(f.timeAt(second.dx), f.priceAt(second.dy)),
          ),
        );
        await tester.pumpAndSettle();
        final fib = state.drawingsFor('BTCUSDT').last as FibRetracement;
        final g = frame(tester);
        await tester.tapAt(
          onScreen(tester,
              Offset(g.xOfTime(fib.first.time), g.yOf(fib.first.price))),
        );
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, fib.id);
        await tapKey(tester, 'drawing-style');
        expect(find.text(zh.drawingWidthLabel), findsOneWidget);
        await tapKey(tester, 'style-color-5');
        await tapKey(tester, 'style-size-1');
        expect(stored(fib.id).style,
            DrawingStyle(color: drawingColors[5], size: 1));
        expect(
            stored('d1').style, DrawingStyle(color: drawingColors[1], size: 2),
            reason: 'the other drawing is unchanged');
      });

      testWidgets('a note restyles its text size and colour', (tester) async {
        await openChart(tester);
        final f = frame(tester);
        final at = inPricePane(f, 0.5);
        await state.addDrawing(
          'BTCUSDT',
          TextNote(
            at: ChartPoint(f.timeAt(at.dx), f.priceAt(at.dy)),
            text: 'note',
          ),
        );
        await tester.pumpAndSettle();
        final before = frame(tester).noteRect(stored('d1') as TextNote);
        await tester.tapAt(onScreen(tester, before.center));
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, 'd1');

        await tapKey(tester, 'drawing-style');
        expect(find.text(zh.drawingTextSizeLabel), findsOneWidget);
        expect(marked(tester, 'style-size-1'), isTrue);
        await tapKey(tester, 'style-color-4');
        await tapKey(tester, 'style-size-3');
        final note = stored('d1') as TextNote;
        expect(note.style, DrawingStyle(color: drawingColors[4], size: 3));
        expect(note.text, 'note');
        final after = frame(tester).noteRect(note);
        expect(after.height, greaterThan(before.height));
      });

      testWidgets('the style is kept on another interval and after a restart',
          (tester) async {
        await openChart(tester);
        final middle = await addTrend(tester);
        await tester.tapAt(middle);
        await tester.pumpAndSettle();
        await tapKey(tester, 'drawing-style');
        await tapKey(tester, 'style-color-2');
        await tapKey(tester, 'style-size-3');
        final style = DrawingStyle(color: drawingColors[2], size: 3);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(ChoiceChip, '1h'));
        await tester.pumpAndSettle();
        expect(painted(tester, 'd1').style, style);

        await restart(tester);
        expect(painted(tester, 'd1').style, style);
      });

      testWidgets('drawings stored before 013 show and restyle',
          (tester) async {
        await openChart(tester);
        final f = frame(tester);
        final price = snapPrice(f.priceAt(inPricePane(f, 0.4).dy));
        await tester.pumpWidget(const SizedBox());
        SharedPreferences.setMockInitialValues({
          'drawings.BTCUSDT': '{"v":1,"drawings":['
              '{"id":"d1","type":"hline","price":$price}]}',
        });
        await restart(tester);
        expect(painted(tester, 'd1').style, DrawingStyle.lineDefault);
        await tapLine(tester, price);
        await tapKey(tester, 'drawing-style');
        await tapKey(tester, 'style-color-6');
        expect(stored('d1').style.color, drawingColors[6]);
      });

      testWidgets('restyling keeps a line\'s alert', (tester) async {
        await openChart(tester);
        final price = await addLine(tester, 0.4);
        await state.setAlert('BTCUSDT', 'd1', AlertRepeat.once);
        await tester.pumpAndSettle();
        final alert = stored('d1').alert;
        expect(alert, isNotNull);
        await tapLine(tester, price);
        await tapKey(tester, 'drawing-style');
        await tapKey(tester, 'style-color-1');
        expect(stored('d1').alert, alert);
        expect((stored('d1') as HorizontalLine).price, price);
        expect(stored('d1').style.color, drawingColors[1]);
      });

      testWidgets('the sheet texts in English', (tester) async {
        await state.setLanguage(AppLanguage.en);
        await openChart(tester);
        final price = await addLine(tester, 0.4);
        await tapLine(tester, price);
        expect(
          tester
              .widget<IconButton>(find.byKey(const Key('drawing-style')))
              .tooltip,
          'Style',
        );
        await tapKey(tester, 'drawing-style');
        expect(find.text('Drawing style'), findsOneWidget);
        expect(find.text('Colour'), findsOneWidget);
        expect(find.text('Line width'), findsOneWidget);
        expect(find.bySemanticsLabel('Colour 1'), findsOneWidget);
        expect(find.bySemanticsLabel('Size 4'), findsOneWidget);
      });

      testWidgets(
          'new drawings and their previews start with the style last chosen '
          'for their kind, also after a restart (US2)', (tester) async {
        await openChart(tester);
        final middle = await addTrend(tester);
        await tester.tapAt(middle);
        await tester.pumpAndSettle();
        await tapKey(tester, 'drawing-style');
        await tapKey(tester, 'style-color-3');
        await tapKey(tester, 'style-size-3');
        final style = DrawingStyle(color: drawingColors[3], size: 3);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        CandleChart chart() =>
            tester.widget<CandleChart>(find.byType(CandleChart));

        /// Places a trend line with the tool away from the first one; checks
        /// the preview after the first tap; returns the placed line.
        Future<Drawing> drawTrend() async {
          await tapKey(tester, 'tool-trend');
          expect(chart().newDrawingStyle, style);
          final f = frame(tester);
          await tester.tapAt(onScreen(
              tester, Offset(f.chartWidth * 0.1, inPricePane(f, 0.15).dy)));
          await tester.pumpAndSettle();
          expect(painter(tester).preview!.style, style, reason: 'preview');
          await tester.tapAt(onScreen(
              tester, Offset(f.chartWidth * 0.25, inPricePane(f, 0.1).dy)));
          await tester.pumpAndSettle();
          expect(painter(tester).preview, isNull);
          return state.drawingsFor('BTCUSDT').last;
        }

        final second = await drawTrend();
        expect(second.id, 'd2');
        expect(second.style, style);
        expect(painted(tester, 'd2').style, style);

        await tapKey(tester, 'tool-hline');
        expect(chart().newDrawingStyle, DrawingStyle.lineDefault);
        final f = frame(tester);
        await tester.tapAt(onScreen(
            tester, Offset(f.chartWidth * 0.5, inPricePane(f, 0.9).dy)));
        await tester.pumpAndSettle();
        final line = state.drawingsFor('BTCUSDT').last;
        expect(line, isA<HorizontalLine>());
        expect(line.style, DrawingStyle.lineDefault, reason: 'its own kind');

        final at = inPricePane(f, 0.8);
        final note = await state.addDrawing(
          'BTCUSDT',
          TextNote(
              at: ChartPoint(f.timeAt(at.dx), f.priceAt(at.dy)), text: 'n'),
        );
        expect(note!.style, DrawingStyle.noteDefault);

        await restart(tester);
        final third = await drawTrend();
        expect(third.style, style, reason: 'remembered after a restart');
      });
    });
  });

  group('MVRV Z-Score', () {
    // Values for the first 299 of the 300 fake days; the newest day has none
    // published yet.
    final days = mvrvDays(
      DateTime.utc(2024),
      299,
      marketValue: (i) => 1000.0 + i * i,
      mvrv: (i) => 1.5 + (i % 10) / 10,
    );
    final z = mvrvZScore(days);
    late FakeOnChainRepository onChain;

    setUp(() {
      onChain = FakeOnChainRepository(days: {'btc': days});
    });

    /// Starts the app with the fake on-chain source and opens BTCUSDT (1d).
    Future<void> openBtc(
      WidgetTester tester, {
      AppState? appState,
      FakeRepository? market,
    }) async {
      await tester.pumpWidget(
        FinChartApp(
          state: appState ?? state,
          repository: market ?? FakeRepository(),
          onChain: onChain,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    /// Turns MVRV Z on or off in three taps from the chart: the indicators
    /// button, the switch, and the barrier above the sheet.
    Future<void> toggleMvrv(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tapVisible(tester, const Key('mvrv-switch'));
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
    }

    String mvrvLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('mvrv-legend-value'))).data!;

    MvrvPane mvrvPane(WidgetTester tester) => tester
        .widget<CandleChart>(find.byType(CandleChart))
        .subPanes
        .whereType<MvrvPane>()
        .single;

    testWidgets(
        'three taps add the sub-pane; the newest day shows a dash and a long '
        'press shows the value of that day', (tester) async {
      await openBtc(tester);
      expect(find.byKey(const Key('mvrv-legend-value')), findsNothing);
      expect(onChain.dayRequests('btc'), 0, reason: 'nothing while off');

      await toggleMvrv(tester);
      expect(find.byKey(const Key('mvrv-switch')), findsNothing,
          reason: 'the sheet is closed');
      expect(state.setupFor('BTCUSDT').mvrv.enabled, isTrue);
      expect(onChain.dayRequests('btc'), 1);
      expect(find.text('MVRV Z'), findsOneWidget);
      expect(mvrvLegend(tester), '—');
      expect(mvrvPane(tester).upperZone, isTrue);
      expect(mvrvPane(tester).values, hasLength(300));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(CandleChart)));
      await tester.pump(const Duration(seconds: 1));
      final shown = [
        for (var i = 0; i < 300; i++)
          if (find
              .text(
                  formatTime(FakeRepository.candleAt(i).time, withTime: false))
              .evaluate()
              .isNotEmpty)
            i,
      ].single;
      expect(
        mvrvLegend(tester),
        z[FakeRepository.candleAt(shown).time]!.toStringAsFixed(2),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    // FR-011 (owner report 2026-11-27: on 15m every visible candle was after
    // the latest published day and the pane looked broken).
    String latestText(AppStrings strings) {
      final day = FakeRepository.candleAt(298).time;
      return strings.mvrvLatest(z[day]!.toStringAsFixed(2), formatUtcDate(day));
    }

    Finder latestLegend() => find.byKey(const Key('mvrv-legend-latest'));

    testWidgets(
        'a candle after the latest published day also shows that day; a '
        'candle with a value does not', (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await openBtc(tester);
      expect(mvrvLegend(tester), '—');
      expect(tester.widget<Text>(latestLegend()).data, latestText(zh));

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(CandleChart)));
      await tester.pump(const Duration(seconds: 1));
      expect(mvrvLegend(tester), isNot('—'));
      expect(latestLegend(), findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(latestLegend(), findsOneWidget);
    });

    testWidgets('the latest published day in English', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await openBtc(tester);
      final day = FakeRepository.candleAt(298).time;
      expect(
        tester.widget<Text>(latestLegend()).data,
        'Latest ${z[day]!.toStringAsFixed(2)} (${formatUtcDate(day)})',
      );
    });

    testWidgets(
        'switching 1d → 1h → 1w keeps the sub-pane and aligns the values; a '
        'live 1h candle of a new UTC day shows a dash', (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      final market = FakeRepository()..enableLive();
      await openBtc(tester, market: market);
      double? zOf(int i) => z[FakeRepository.candleAt(i).time];
      expect(mvrvPane(tester).values[100], zOf(100));

      // The fake candles are one day apart on every interval, so each 1h
      // candle takes its own day and each 1w candle the latest published day
      // of the 7 days from its start.
      await tester.tap(find.widgetWithText(ChoiceChip, '1h'));
      await tester.pumpAndSettle();
      expect(mvrvPane(tester).values[100], zOf(100));
      expect(mvrvLegend(tester), '—');

      market.pushCandle(FakeRepository.candleAt(300), interval: '1h');
      await tester.pumpAndSettle();
      expect(mvrvPane(tester).values, hasLength(301));
      expect(mvrvLegend(tester), '—');
      expect(latestLegend(), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, '1w'));
      await tester.pumpAndSettle();
      final values = mvrvPane(tester).values;
      expect(values[0], zOf(6));
      expect(values[100], zOf(106));
      expect(values[295], zOf(298), reason: 'the latest published day');
      expect(values[299], isNull);
      expect(onChain.dayRequests('btc'), 1, reason: 'fresh: no new request');
    });

    testWidgets('an interval switch asks again after a failure',
        (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      onChain.daysError = StateError('offline');
      await openBtc(tester);
      expect(find.byKey(const Key('mvrv-retry')), findsOneWidget);
      expect(onChain.dayRequests('btc'), 1);

      onChain.daysError = null;
      await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
      await tester.pumpAndSettle();
      expect(onChain.dayRequests('btc'), 2);
      expect(find.byKey(const Key('mvrv-retry')), findsNothing);
      expect(mvrvLegend(tester), '—');
    });

    testWidgets('coming back to the app asks again after a failure',
        (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      onChain.daysError = StateError('offline');
      await openBtc(tester);
      expect(onChain.dayRequests('btc'), 1);

      onChain.daysError = null;
      // The listener only accepts the platform's order of states.
      Future<void> lifecycle(List<AppLifecycleState> states) async {
        for (final s in states) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        await tester.pumpAndSettle();
      }

      await lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden]);
      expect(onChain.dayRequests('btc'), 1, reason: 'nothing while hidden');
      await lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);
      expect(onChain.dayRequests('btc'), 2);
      expect(find.byKey(const Key('mvrv-retry')), findsNothing);
    });

    testWidgets('the candles do not wait for the values', (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      onChain.daysGate = Completer<void>();
      await openBtc(tester);
      expect(find.byKey(const Key('price-legend')), findsOneWidget);
      expect(find.byKey(const Key('mvrv-legend-status')), findsOneWidget);
      expect(find.text(zh.mvrvLoading), findsOneWidget);
      expect(find.byKey(const Key('mvrv-legend-value')), findsNothing);

      onChain.daysGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(zh.mvrvLoading), findsNothing);
      expect(mvrvLegend(tester), '—');
      expect(onChain.dayRequests('btc'), 1);
    });

    testWidgets(
        'a failure offers a retry; live candles go on meanwhile and the retry '
        'loads the values', (tester) async {
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      onChain.daysError = StateError('offline');
      final market = FakeRepository()..enableLive();
      await openBtc(tester, market: market);
      expect(find.byKey(const Key('mvrv-retry')), findsOneWidget);
      expect(find.text(zh.mvrvUnavailable), findsOneWidget);
      expect(mvrvPane(tester).status, MvrvPaneStatus.unavailable);

      market.pushCandle(FakeRepository.candleAt(299, close: 1234.5));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data,
        contains('1234.50'),
      );
      expect(find.byKey(const Key('mvrv-retry')), findsOneWidget);
      expect(onChain.dayRequests('btc'), 1);

      onChain.daysError = null;
      await tester.tap(find.byKey(const Key('mvrv-retry')));
      await tester.pumpAndSettle();
      expect(onChain.dayRequests('btc'), 2);
      expect(find.byKey(const Key('mvrv-retry')), findsNothing);
      expect(mvrvLegend(tester), '—');
    });

    testWidgets('the pane takes part in the pane order and can be turned off',
        (tester) async {
      await openBtc(tester);
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tapVisible(tester, const Key('rsi-switch'));
      await tapVisible(tester, const Key('mvrv-switch'));
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      expect(top('rsi-legend-value'), lessThan(top('mvrv-legend-value')));

      // Above MACD, then above RSI.
      await tapVisible(tester, const Key('pane-up-mvrv'));
      await tapVisible(tester, const Key('pane-up-mvrv'));
      final order = state.setupFor('BTCUSDT').paneOrder;
      expect(order.indexOf(ChartPane.mvrv),
          lessThan(order.indexOf(ChartPane.rsi)));
      expect(top('mvrv-legend-value'), lessThan(top('rsi-legend-value')));

      await tapVisible(tester, const Key('pane-down-mvrv'));
      expect(top('rsi-legend-value'), lessThan(top('mvrv-legend-value')));

      await tapVisible(tester, const Key('mvrv-switch'));
      expect(find.byKey(const Key('mvrv-legend-value')), findsNothing);
      expect(find.text(zh.paneOff(zh.paneMvrv)), findsOneWidget);
    });

    testWidgets('a restart keeps it on for BTCUSDT and not for ETHUSDT',
        (tester) async {
      await openBtc(tester);
      await toggleMvrv(tester);

      final restarted = AppState(SettingsStore());
      await restarted.load();
      await tester.pumpWidget(const SizedBox());
      await openBtc(tester, appState: restarted);
      expect(mvrvLegend(tester), '—');

      await tapBack(tester);
      await tester.tap(find.text('ETHUSDT'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mvrv-legend-value')), findsNothing);
      expect(restarted.setupFor('ETHUSDT').mvrv.enabled, isFalse);
    });

    /// Starts the app and opens the chart of [symbol] (1d).
    Future<void> openChart(WidgetTester tester, String symbol) async {
      await tester.pumpWidget(
        FinChartApp(
            state: state, repository: FakeRepository(), onChain: onChain),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(symbol));
      await tester.pumpAndSettle();
    }

    /// Opens the indicator sheet and scrolls the MVRV switch into view.
    Future<Switch> openSheetAtMvrv(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('mvrv-switch')));
      await tester.pumpAndSettle();
      return tester.widget<Switch>(find.byKey(const Key('mvrv-switch')));
    }

    Future<void> closeSheet(WidgetTester tester) async {
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
    }

    testWidgets('ETHUSDT shows the values of ETH without the upper zone',
        (tester) async {
      final ethDays = mvrvDays(
        DateTime.utc(2024),
        299,
        marketValue: (i) => 500.0 + 2 * i * i,
        mvrv: (i) => 0.8 + (i % 5) / 10,
      );
      onChain.days['eth'] = ethDays;
      final ethZ = mvrvZScore(ethDays);
      await state.setMvrv('ETHUSDT', const MvrvConfig(enabled: true));
      await openChart(tester, 'ETHUSDT');

      final pane = mvrvPane(tester);
      expect(pane.status, MvrvPaneStatus.ready);
      expect(pane.upperZone, isFalse);
      expect(pane.values[100], ethZ[FakeRepository.candleAt(100).time]);
      expect(pane.values[100], isNot(z[FakeRepository.candleAt(100).time]));
      expect(onChain.dayRequests('eth'), 1);
      expect(onChain.dayRequests('btc'), 0);
    });

    testWidgets(
        'an asset outside the catalog has the switch disabled with the '
        'reason, and nothing is requested for it', (tester) async {
      onChain.assets = {'btc'};
      await openChart(tester, 'ETHUSDT');
      final sw = await openSheetAtMvrv(tester);
      expect(sw.onChanged, isNull);
      expect(find.text(zh.mvrvUnsupported), findsOneWidget);
      expect(onChain.assetRequests, 1);

      await closeSheet(tester);
      await openSheetAtMvrv(tester);
      expect(onChain.assetRequests, 1, reason: 'the catalog once per run');
      expect(onChain.dayRequests('eth'), 0);
    });

    testWidgets(
        'a default with MVRV Z on shows the reason in the sub-pane of an '
        'unsupported symbol', (tester) async {
      onChain.assets = {'btc'};
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await state.makeDefault('BTCUSDT');
      await openChart(tester, 'ETHUSDT');

      expect(state.setupFor('ETHUSDT').mvrv.enabled, isTrue);
      expect(mvrvPane(tester).status, MvrvPaneStatus.unsupported);
      expect(find.text('MVRV Z'), findsOneWidget);
      expect(find.text(zh.mvrvUnsupported), findsOneWidget);
      expect(onChain.assetRequests, 1);
      expect(onChain.dayRequests('eth'), 0);
    });

    testWidgets(
        'while the catalog fails the switch stays enabled and turning it on '
        'requests the values', (tester) async {
      onChain.assetsError = StateError('offline');
      await openChart(tester, 'ETHUSDT');
      final sw = await openSheetAtMvrv(tester);
      expect(sw.onChanged, isNotNull);
      expect(find.text(zh.mvrvUnsupported), findsNothing);

      await tester.tap(find.byKey(const Key('mvrv-switch')));
      await tester.pumpAndSettle();
      expect(state.setupFor('ETHUSDT').mvrv.enabled, isTrue);
      expect(onChain.dayRequests('eth'), 1);
    });

    testWidgets('the reason in English', (tester) async {
      await state.setLanguage(AppLanguage.en);
      onChain.assets = {'btc'};
      await openChart(tester, 'ETHUSDT');
      await openSheetAtMvrv(tester);
      expect(find.text('Not available for this asset'), findsOneWidget);
    });

    testWidgets('English texts', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      onChain.daysGate = Completer<void>();
      await openBtc(tester);
      expect(find.text('MVRV Z'), findsOneWidget);
      expect(find.text('Loading…'), findsOneWidget);

      onChain.daysError = StateError('offline');
      onChain.daysGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Values unavailable – tap to retry'), findsOneWidget);
    });
  });

  group('coin icons (017)', () {
    late FakeCoinIconRepository icons;

    setUp(() {
      icons = FakeCoinIconRepository(
        icons: {
          'BTC': testSvg(),
          'ETH': testSvg('#627EEA'),
          'SOL': testSvg('#9945FF'),
        },
      );
    });

    Future<void> pumpWithIcons(WidgetTester tester) async {
      await tester.pumpWidget(
        FinChartApp(
          state: state,
          repository: FakeRepository(),
          coinIcons: icons,
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder inside(Finder of, String key) =>
        find.descendant(of: of, matching: find.byKey(Key(key)));

    testWidgets('rows show the badge, then the icon, without moving the title',
        (tester) async {
      icons.gate = Completer<void>();
      await pumpWithIcons(tester);
      final avatar = find.byKey(const ValueKey('avatar-BTCUSDT'));
      expect(inside(avatar, 'coin-badge'), findsOneWidget);
      expect(inside(avatar, 'coin-icon'), findsNothing);
      final titleBefore = tester.getTopLeft(find.text('BTCUSDT'));
      final sizeBefore = tester.getSize(avatar);

      icons.gate!.complete();
      await tester.pumpAndSettle();
      expect(inside(avatar, 'coin-icon'), findsOneWidget);
      expect(
        inside(find.byKey(const ValueKey('avatar-ETHUSDT')), 'coin-icon'),
        findsOneWidget,
      );
      expect(tester.getTopLeft(find.text('BTCUSDT')), titleBefore);
      expect(tester.getSize(avatar), sizeBefore);
      expect(sizeBefore, const Size(40, 40));
    });

    testWidgets('search results show their coin icon', (tester) async {
      await pumpWithIcons(tester);
      await tester.tap(find.byKey(const Key('add-symbol')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('symbol-search-field')),
        'sol',
      );
      await tester.pumpAndSettle();
      final avatar = find.byKey(const ValueKey('search-avatar-SOLUSDT'));
      expect(avatar, findsOneWidget);
      expect(inside(avatar, 'coin-icon'), findsOneWidget);
      expect(tester.getSize(avatar), const Size(32, 32));
      expect(icons.requestsFor('SOL'), 1);
    });

    testWidgets('the chart title shows the avatar before the symbol',
        (tester) async {
      await pumpWithIcons(tester);
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      final avatar = find.byKey(const Key('chart-avatar'));
      expect(inside(avatar, 'coin-icon'), findsOneWidget);
      expect(tester.getSize(avatar), const Size(28, 28));
      final title = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('BTCUSDT'),
      );
      expect(title, findsOneWidget);
      expect(
        tester.getTopLeft(title).dx,
        greaterThan(tester.getTopRight(avatar).dx),
      );
      // Opening the chart asks for nothing new.
      expect(icons.requestsFor('BTC'), 1);
    });

    testWidgets('a restart without network shows the stored icons',
        (tester) async {
      await pumpWithIcons(tester);
      expect(icons.requests.toSet(), {'BTC', 'ETH'});
      await tester.pumpWidget(const SizedBox());

      icons
        ..allError = const MarketDataException.network('offline')
        ..requests.clear();
      state = AppState(SettingsStore());
      await state.load();
      await pumpWithIcons(tester);
      expect(find.text('50000.00'), findsOneWidget);
      expect(
        inside(find.byKey(const ValueKey('avatar-BTCUSDT')), 'coin-icon'),
        findsOneWidget,
      );
      expect(icons.requests, isEmpty);
    });

    testWidgets('a row reads its symbol once, never the badge letters',
        (tester) async {
      final semantics = tester.ensureSemantics();
      icons.icons.remove('ETH');
      await pumpWithIcons(tester);
      expect(
        inside(find.byKey(const ValueKey('avatar-ETHUSDT')), 'coin-badge'),
        findsOneWidget,
      );
      for (final symbol in ['BTCUSDT', 'ETHUSDT']) {
        final label = tester
            .getSemantics(find.byKey(ValueKey('row-$symbol')))
            .getSemanticsData()
            .label;
        expect(RegExp(symbol.substring(0, 3)).allMatches(label), hasLength(1),
            reason: label);
      }
      expect(find.bySemanticsLabel('ETH'), findsNothing);
      semantics.dispose();
    });

    testWidgets('the licence page lists the web3icons notice', (tester) async {
      await pumpWithIcons(tester);
      final entries = await tester.runAsync(
        () => LicenseRegistry.licenses.toList(),
      );
      final web3icons = entries!.where(
        (entry) => entry.packages.contains('web3icons'),
      );
      expect(web3icons, isNotEmpty);
      final text = web3icons.first.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('MIT License'));
      expect(text, contains('0xa3k5'));
    });
  });

  group('about (030 contract R5)', () {
    Future<void> openAbout(WidgetTester tester, {String? version}) async {
      await tester.pumpWidget(version == null
          ? FinChartApp(state: state, repository: FakeRepository())
          : FinChartApp(
              state: state,
              repository: FakeRepository(),
              appVersion: version,
            ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-menu')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byKey(const Key('menu-about'))).dy,
        greaterThan(
            tester.getTopLeft(find.byKey(const Key('menu-language'))).dy),
        reason: 'About follows the language entry',
      );
      await tester.tap(find.byKey(const Key('menu-about')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('about-dialog')), findsOneWidget);
    }

    testWidgets('a release build shows its version', (tester) async {
      await openAbout(tester, version: '0.2.0+2');
      expect(find.text(zh.aboutMenu), findsNothing, reason: 'the menu closed');
      expect(find.text('fin_chart'), findsOneWidget);
      expect(find.text(zh.appVersion('0.2.0', '2')), findsOneWidget);
      expect(find.text(zh.developmentBuild), findsNothing);
    });

    testWidgets('any other build says it is a development build',
        (tester) async {
      await openAbout(tester);
      expect(find.text('fin_chart'), findsOneWidget);
      expect(find.text(zh.developmentBuild), findsOneWidget);
    });

    testWidgets('an unreadable version is a development build too',
        (tester) async {
      await openAbout(tester, version: 'not a version');
      expect(find.text(zh.developmentBuild), findsOneWidget);
    });

    testWidgets('English texts', (tester) async {
      await state.setLanguage(AppLanguage.en);
      await tester.pumpWidget(FinChartApp(
          state: state, repository: FakeRepository(), appVersion: '0.2.0+2'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-menu')));
      await tester.pumpAndSettle();
      expect(find.text('About'), findsOneWidget);
      await tester.tap(find.byKey(const Key('menu-about')));
      await tester.pumpAndSettle();
      expect(find.text('0.2.0 (build 2)'), findsOneWidget);
    });

    testWidgets('the licences button opens the licence page with web3icons',
        (tester) async {
      await openAbout(tester, version: '0.2.0+2');
      final dialog = tester.element(find.byKey(const Key('about-dialog')));
      await tester.tap(
          find.text(MaterialLocalizations.of(dialog).viewLicensesButtonLabel));
      // The licence page spins a progress indicator while it loads, so it
      // never settles: pump the route transition, then poll.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(LicensePage), findsOneWidget);
      // The licence list is collected asynchronously, outside the fake clock.
      for (var i = 0;
          i < 20 && find.text('web3icons').evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      expect(find.text('web3icons'), findsOneWidget);
    });
  });

  group('chart source (017 US2)', () {
    Future<void> openBtc(WidgetTester tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    String sourceLine(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('chart-source'))).data!;

    testWidgets('Traditional Chinese: the source as is, the kind translated',
        (tester) async {
      await openBtc(tester);
      expect(
          sourceLine(tester), zh.sourceAndKind('Binance', zh.marketKindSpot));
      expect(sourceLine(tester), startsWith('Binance · '));
      expect(find.byKey(const Key('chart-source-icon')), findsOneWidget);
    });

    testWidgets('English, and a language change changes only the kind',
        (tester) async {
      await openBtc(tester);
      final zhLine = sourceLine(tester);
      await state.setLanguage(AppLanguage.en);
      await tester.pumpAndSettle();
      expect(sourceLine(tester), 'Binance · Spot');
      expect(zhLine.split(' · ').first, 'Binance');
      expect(find.byKey(const Key('chart-source-icon')), findsOneWidget);
    });

    testWidgets('the source icon sits on the source line, after the symbol',
        (tester) async {
      await openBtc(tester);
      final icon = find.byKey(const Key('chart-source-icon'));
      final line = find.byKey(const Key('chart-source'));
      final symbol = find.descendant(
        of: find.byType(AppBar),
        matching: find.text('BTCUSDT'),
      );
      expect(tester.getTopLeft(icon).dy,
          greaterThan(tester.getTopLeft(symbol).dy));
      expect(tester.getTopRight(icon).dx,
          lessThanOrEqualTo(tester.getTopLeft(line).dx));
      expect(tester.getSize(icon).height, lessThanOrEqualTo(16));
    });

    testWidgets('a screen reader reads symbol, source and kind once',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await state.setLanguage(AppLanguage.en);
      await openBtc(tester);
      final data = tester
          .getSemantics(find.byKey(const Key('chart-title')))
          .getSemanticsData();
      expect(data.label, 'BTCUSDT, Binance, Spot');
      expect(find.bySemanticsLabel('Binance · Spot'), findsNothing);
      expect(find.bySemanticsLabel('BTCUSDT'), findsNothing);
      semantics.dispose();
    });

    testWidgets('the Traditional Chinese reading uses its own placement',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await openBtc(tester);
      final label = tester
          .getSemantics(find.byKey(const Key('chart-title')))
          .getSemanticsData()
          .label;
      expect(label,
          zh.chartTitleSemantics('BTCUSDT', 'Binance', zh.marketKindSpot));
      semantics.dispose();
    });
  });

  group('source with every symbol (017 US3)', () {
    Finder sourceIn(Finder avatar) => find.descendant(
          of: avatar,
          matching: find.byKey(const Key('coin-source-icon')),
        );

    testWidgets('rows carry the source mark inside the avatar box',
        (tester) async {
      await pumpApp(tester);
      for (final symbol in ['BTCUSDT', 'ETHUSDT']) {
        final avatar = find.byKey(ValueKey('avatar-$symbol'));
        expect(sourceIn(avatar), findsOneWidget, reason: symbol);
        final box = tester.getRect(avatar);
        final mark = tester.getRect(
          find.descendant(
            of: avatar,
            matching: find.byKey(const Key('coin-source')),
          ),
        );
        expect(box.size, const Size(40, 40));
        expect(box.contains(mark.topLeft), isTrue, reason: symbol);
        expect(mark.right, moreOrLessEquals(box.right), reason: symbol);
        expect(mark.bottom, moreOrLessEquals(box.bottom), reason: symbol);
        // The title starts after the avatar box alone.
        final title = tester.getTopLeft(find.text(symbol));
        expect(title.dx, greaterThan(box.right), reason: symbol);
      }
    });

    testWidgets('search results carry the source mark', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('add-symbol')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('symbol-search-field')),
        'sol',
      );
      await tester.pumpAndSettle();
      expect(
        sourceIn(find.byKey(const ValueKey('search-avatar-SOLUSDT'))),
        findsOneWidget,
      );
    });

    testWidgets('the chart title shows the source on its own line only',
        (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
      expect(sourceIn(find.byKey(const Key('chart-avatar'))), findsNothing);
      expect(find.byKey(const Key('chart-source-icon')), findsOneWidget);
    });

    testWidgets('a screen reader reads the source name with each row',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      for (final symbol in ['BTCUSDT', 'ETHUSDT']) {
        final label = tester
            .getSemantics(find.byKey(ValueKey('row-$symbol')))
            .getSemanticsData()
            .label;
        expect(label, contains('Binance'), reason: label);
        expect(RegExp(symbol).allMatches(label), hasLength(1), reason: label);
      }
      semantics.dispose();
    });
  });
}
