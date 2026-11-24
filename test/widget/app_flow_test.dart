import 'dart:async';

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tool/language_scan.dart' show isCjk;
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
        find.text(zh.pricesError(zh.networkError('offline'))),
        findsOneWidget,
      );

      await chooseLanguage(tester, AppLanguage.en);
      expect(
        find.text(
          'Could not load prices: '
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
      await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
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
}
