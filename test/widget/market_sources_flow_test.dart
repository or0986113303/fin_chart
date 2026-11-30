import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/util/format.dart';
import 'package:fin_chart/data/alert_notifier.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/bollinger_config.dart';
import 'package:fin_chart/models/cvd_config.dart';
import 'package:fin_chart/models/delta_config.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import '../support/fake_onchain_repository.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/screens/symbol_search_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_alert_notifier.dart';
import '../support/fake_repository.dart';

/// Widget flows of 018 (more market sources) with one fake per market.
void main() {
  const en = AppStringsEn();
  late AppState state;
  late Map<Market, FakeRepository> fakes;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
    await state.setLanguage(AppLanguage.en);
    fakes = {
      Market.binanceSpot: FakeRepository()..enableLive(),
      Market.bybitSpot: FakeRepository()
        ..enableLive()
        ..prices = {'KASUSDT': 0.1, 'BTCUSDT': 50010},
      Market.bybitPerpetual: FakeRepository()
        ..enableLive()
        ..prices = {'KASUSDT': 0.1001, 'BTCUSDT': 50020},
      Market.hyperliquidPerpetual: FakeRepository()
        ..enableLive()
        ..prices = {'kPEPE': 0.0033, 'BTC': 50030},
      Market.hyperliquidSpot: FakeRepository()
        ..enableLive()
        ..prices = {'HYPE/USDC': 30},
      Market.coinbaseSpot: FakeRepository()
        ..enableLive()
        ..prices = {'BTC-USD': 50040},
    };
  });

  /// The app with a fake for each of the six markets.
  Future<void> pumpMarkets(WidgetTester tester) async {
    await tester.pumpWidget(FinChartApp(
      state: state,
      repository: fakes[Market.binanceSpot]!,
      markets: {
        for (final e in fakes.entries)
          if (e.key != Market.binanceSpot) e.key: e.value,
      },
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> openSearch(WidgetTester tester, String query) async {
    await tapKey(tester, 'add-symbol');
    await tester.enterText(find.byKey(const Key('symbol-search-field')), query);
    await tester.pumpAndSettle();
  }

  Finder result(String key) => find.byKey(ValueKey('search-result-$key'));

  group('search across markets (018 US1)', () {
    testWidgets(
        '"KAS" lists Bybit spot and perpetual with avatars, source marks and '
        'the perpetual mark', (tester) async {
      await pumpMarkets(tester);
      await openSearch(tester, 'KAS');
      for (final key in ['bybit-spot:KASUSDT', 'bybit-perpetual:KASUSDT']) {
        expect(result(key), findsOneWidget, reason: key);
        expect(find.byKey(ValueKey('search-avatar-$key')), findsOneWidget);
        expect(
            find.descendant(
              of: find.byKey(ValueKey('search-avatar-$key')),
              matching: find.byKey(const Key('coin-source')),
            ),
            findsOneWidget);
      }
      expect(find.byKey(const ValueKey('search-perp-bybit-perpetual:KASUSDT')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('search-perp-bybit-spot:KASUSDT')),
          findsNothing);
      expect(
          find.descendant(
            of: result('bybit-spot:KASUSDT'),
            matching: find.text(en.sourceAndKind('Bybit', en.marketKindSpot)),
          ),
          findsOneWidget);
      expect(find.text(en.perpetualMark), findsOneWidget);
    });

    testWidgets('source and kind chips narrow the results', (tester) async {
      await pumpMarkets(tester);
      await openSearch(tester, 'btc');
      const all = [
        'BTCUSDT',
        'bybit-spot:BTCUSDT',
        'bybit-perpetual:BTCUSDT',
        'hyperliquid-perpetual:BTC',
        'coinbase-spot:BTC-USD',
      ];
      for (final key in all) {
        expect(result(key), findsOneWidget, reason: key);
      }
      for (final id in ['all', 'binance', 'bybit', 'hyperliquid', 'coinbase']) {
        expect(find.byKey(ValueKey('search-source-$id')), findsOneWidget);
      }

      await tapKey(tester, 'search-source-bybit');
      expect(result('bybit-spot:BTCUSDT'), findsOneWidget);
      expect(result('bybit-perpetual:BTCUSDT'), findsOneWidget);
      expect(result('BTCUSDT'), findsNothing);
      expect(result('coinbase-spot:BTC-USD'), findsNothing);

      await tapKey(tester, 'search-kind-perpetual');
      expect(result('bybit-perpetual:BTCUSDT'), findsOneWidget);
      expect(result('bybit-spot:BTCUSDT'), findsNothing);

      await tapKey(tester, 'search-source-all');
      expect(result('bybit-perpetual:BTCUSDT'), findsOneWidget);
      expect(result('hyperliquid-perpetual:BTC'), findsOneWidget);
      expect(result('BTCUSDT'), findsNothing);

      await tapKey(tester, 'search-kind-spot');
      expect(result('BTCUSDT'), findsOneWidget);
      expect(result('coinbase-spot:BTC-USD'), findsOneWidget);
      expect(result('hyperliquid-perpetual:BTC'), findsNothing);
    });

    testWidgets('kpepe and KPEPE both find Hyperliquid kPEPE', (tester) async {
      await pumpMarkets(tester);
      await openSearch(tester, 'kpepe');
      expect(result('hyperliquid-perpetual:kPEPE'), findsOneWidget);
      await tester.enterText(
          find.byKey(const Key('symbol-search-field')), 'KPEPE');
      await tester.pumpAndSettle();
      expect(result('hyperliquid-perpetual:kPEPE'), findsOneWidget);
    });

    testWidgets('choosing a result adds its listing key', (tester) async {
      await pumpMarkets(tester);
      await openSearch(tester, 'KAS');
      await tester.tap(result('bybit-spot:KASUSDT'));
      await tester.pumpAndSettle();
      expect(state.watchlist, contains('bybit-spot:KASUSDT'));
    });

    testWidgets('a typed symbol confirmed without a result is Binance spot',
        (tester) async {
      await pumpMarkets(tester);
      await openSearch(tester, 'xyzusdt');
      expect(find.text(en.searchNoMatch), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(state.watchlist, contains('XYZUSDT'));
    });
  });

  group('search when a market fails (018 US4)', () {
    testWidgets(
        'the failed market is named with a retry; the others still list',
        (tester) async {
      fakes[Market.bybitSpot]!.pricesError =
          const MarketDataException.network('offline');
      await pumpMarkets(tester);
      await openSearch(tester, 'KAS');
      expect(find.byKey(const ValueKey('search-failed-bybit-spot')),
          findsOneWidget);
      expect(
          find.text(
              en.searchFailed(en.sourceAndKind('Bybit', en.marketKindSpot))),
          findsOneWidget);
      expect(result('bybit-perpetual:KASUSDT'), findsOneWidget);
      expect(result('bybit-spot:KASUSDT'), findsNothing);

      fakes[Market.bybitSpot]!.pricesError = null;
      await tapKey(tester, 'search-retry-bybit-spot');
      expect(
          find.byKey(const ValueKey('search-failed-bybit-spot')), findsNothing);
      expect(result('bybit-spot:KASUSDT'), findsOneWidget);
    });
  });

  group('rows and charts of other markets (018 US1)', () {
    const perp = 'bybit-perpetual:KASUSDT';
    const spot = 'bybit-spot:KASUSDT';

    Finder inRow(String key, Finder matching) => find.descendant(
          of: find.byKey(ValueKey('row-$key')),
          matching: matching,
        );

    String priceLegend(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

    testWidgets(
        'a row shows the source symbol, price, change, avatar and, for '
        'perpetuals, the perpetual mark', (tester) async {
      await state.addSymbol(perp);
      await state.addSymbol(spot);
      await pumpMarkets(tester);
      expect(inRow(perp, find.text('KASUSDT')), findsOneWidget);
      expect(find.text(perp), findsNothing, reason: 'the key is not shown');
      expect(inRow(perp, find.text(formatPrice(0.1001))), findsOneWidget);
      expect(
          inRow(perp, find.byKey(const Key('change-$perp'))), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('change-$perp'))).data,
          formatPercent(2));
      expect(find.byKey(const ValueKey('avatar-$perp')), findsOneWidget);
      expect(find.byKey(const ValueKey('row-perp-$perp')), findsOneWidget);
      expect(find.byKey(const ValueKey('row-perp-$spot')), findsNothing);
      expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('row-perp-$perp')))
              .data,
          en.perpetualMark);
      // The repositories got source symbols.
      expect(fakes[Market.bybitPerpetual]!.priceWatchArgs.last, {'KASUSDT'});
    });

    testWidgets(
        'the chart loads the market\'s candles on all five intervals and '
        'names the source and kind in both languages', (tester) async {
      await state.addSymbol(perp);
      await pumpMarkets(tester);
      await tester.tap(inRow(perp, find.text('KASUSDT')));
      await tester.pumpAndSettle();
      final fake = fakes[Market.bybitPerpetual]!;
      expect(fake.candleFetchArgs.last, ('KASUSDT', '1d'));
      expect(fakes[Market.binanceSpot]!.candleFetches, 0);
      expect(
          find.descendant(
              of: find.byKey(const Key('chart-title')),
              matching: find.text('KASUSDT')),
          findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('chart-source'))).data,
          en.sourceAndKind('Bybit', en.marketKindPerpetual));

      for (final interval in ['15m', '1h', '4h', '1w', '1d']) {
        await tester.tap(find.widgetWithText(ChoiceChip, interval));
        await tester.pumpAndSettle();
        expect(fake.candleFetchArgs.last, ('KASUSDT', interval));
      }

      await state.setLanguage(AppLanguage.zhHant);
      await tester.pumpAndSettle();
      const zh = AppStringsZhHant();
      expect(tester.widget<Text>(find.byKey(const Key('chart-source'))).data,
          zh.sourceAndKind('Bybit', zh.marketKindPerpetual));
    });

    testWidgets('a live price and a live candle update the row and the chart',
        (tester) async {
      await state.addSymbol(perp);
      await pumpMarkets(tester);
      final fake = fakes[Market.bybitPerpetual]!;
      fake.pushPrice('KASUSDT', 0.25);
      await tester.pumpAndSettle();
      expect(inRow(perp, find.text(formatPrice(0.25))), findsOneWidget);

      await tester.tap(inRow(perp, find.text('KASUSDT')));
      await tester.pumpAndSettle();
      fake.pushCandle(FakeRepository.candleAt(299, close: 0.3125),
          symbol: 'KASUSDT');
      await tester.pumpAndSettle();
      expect(priceLegend(tester), contains(formatPrice(0.3125)));
    });

    testWidgets('a reconnect of the market shows live-offline and catches up',
        (tester) async {
      await state.addSymbol(perp);
      await pumpMarkets(tester);
      final fake = fakes[Market.bybitPerpetual]!;
      final fetches = fake.priceFetches;
      fake.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('live-offline')), findsOneWidget);

      fake
        ..pushPriceStatus(LiveStatus.live)
        ..pushPriceResumed();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('live-offline')), findsNothing);
      expect(fake.priceFetches, fetches + 1);
    });
  });

  group('the same pair on several markets (018 US2)', () {
    const binance = 'BTCUSDT';
    const bybitSpot = 'bybit-spot:BTCUSDT';
    const bybitPerp = 'bybit-perpetual:BTCUSDT';
    late FakeAlertNotifier notifier;

    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );

    CandleChartPainter painter(WidgetTester tester) =>
        tester.widget<CustomPaint>(painterFinder).painter!
            as CandleChartPainter;

    ChartFrame frame(WidgetTester tester) =>
        painter(tester).frame(tester.getSize(painterFinder));

    Finder inRow(String key, Finder matching) => find.descendant(
          of: find.byKey(ValueKey('row-$key')),
          matching: matching,
        );

    /// The three BTCUSDT entries and the app with a granting notifier.
    Future<void> pumpThree(WidgetTester tester) async {
      fakes[Market.binanceSpot]!.prices = {
        ...fakes[Market.binanceSpot]!.prices,
        binance: 50000,
      };
      await state.addSymbol(bybitSpot);
      await state.addSymbol(bybitPerp);
      notifier = FakeAlertNotifier(current: NotificationPermission.granted);
      await tester.pumpWidget(FinChartApp(
        state: state,
        repository: fakes[Market.binanceSpot]!,
        markets: {
          for (final e in fakes.entries)
            if (e.key != Market.binanceSpot) e.key: e.value,
        },
        notifier: notifier,
      ));
      await tester.pumpAndSettle();
    }

    Future<void> openRow(WidgetTester tester, String key) async {
      await tester.tap(inRow(key, find.text('BTCUSDT')));
      await tester.pumpAndSettle();
    }

    Future<void> back(WidgetTester tester) async {
      final context = tester.element(find.byType(ChartScreen));
      await tester.tap(
          find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip));
      await tester.pumpAndSettle();
    }

    /// A line at [price] with a waiting alert on [key], through the state.
    Future<void> alertLine(String key, double price) async {
      final line = await state.addDrawing(key, HorizontalLine(price: price));
      await state.setAlert(key, line!.id, AlertRepeat.once);
    }

    /// [values] of the source symbol BTCUSDT on every price stream of
    /// [market], delivered.
    Future<void> prices(
      WidgetTester tester,
      Market market,
      List<double> values,
    ) async {
      for (final value in values) {
        fakes[market]!.pushPriceToAll('BTCUSDT', value);
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    AlertState? stateOf(String key) =>
        state.drawingsFor(key).single.alert?.state;

    testWidgets(
        'three BTCUSDT rows are told apart by source and perpetual marks and '
        'show their own prices', (tester) async {
      await pumpThree(tester);
      for (final (key, price) in [
        (binance, 50000.0),
        (bybitSpot, 50010.0),
        (bybitPerp, 50020.0),
      ]) {
        expect(find.byKey(ValueKey('row-$key')), findsOneWidget, reason: key);
        expect(inRow(key, find.text('BTCUSDT')), findsOneWidget, reason: key);
        expect(inRow(key, find.text(formatPrice(price))), findsOneWidget,
            reason: key);
        expect(inRow(key, find.byKey(const Key('coin-source'))), findsOneWidget,
            reason: key);
      }
      expect(find.byKey(const ValueKey('row-perp-$bybitPerp')), findsOneWidget);
      expect(find.byKey(const ValueKey('row-perp-$bybitSpot')), findsNothing);
      expect(find.byKey(const ValueKey('row-perp-$binance')), findsNothing);

      fakes[Market.bybitPerpetual]!.pushPrice('BTCUSDT', 50500);
      await tester.pumpAndSettle();
      expect(inRow(bybitPerp, find.text(formatPrice(50500))), findsOneWidget);
      expect(inRow(binance, find.text(formatPrice(50000))), findsOneWidget);
      expect(inRow(bybitSpot, find.text(formatPrice(50010))), findsOneWidget);
    });

    testWidgets(
        'a line drawn on the Bybit perpetual chart is absent on the Binance '
        'and Bybit spot charts', (tester) async {
      await pumpThree(tester);
      await openRow(tester, bybitPerp);
      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      final f = frame(tester);
      await tester.tapAt(tester.getTopLeft(painterFinder) +
          Offset(f.chartWidth / 2,
              f.layout.priceTop + f.layout.priceHeight * 0.3));
      await tester.pumpAndSettle();
      expect(state.drawingsFor(bybitPerp), hasLength(1));
      expect(painter(tester).drawings, hasLength(1));

      for (final key in [binance, bybitSpot]) {
        await back(tester);
        await openRow(tester, key);
        expect(state.drawingsFor(key), isEmpty, reason: key);
        expect(painter(tester).drawings, isEmpty, reason: key);
      }
      await back(tester);
      await openRow(tester, bybitPerp);
      expect(painter(tester).drawings, hasLength(1));
    });

    testWidgets('the old route /chart/ETHUSDT?interval=4h opens Binance spot',
        (tester) async {
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/chart/ETHUSDT?interval=4h';
      addTearDown(
          tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
      await pumpMarkets(tester);
      expect(find.byType(ChartScreen), findsOneWidget);
      expect(
          fakes[Market.binanceSpot]!.candleFetchArgs.last, ('ETHUSDT', '4h'));
      expect(tester.widget<Text>(find.byKey(const Key('chart-source'))).data,
          en.sourceAndKind('Binance', en.marketKindSpot));
    });

    testWidgets(
        'a Binance alert ignores the Bybit perpetual BTCUSDT price and fires '
        'on the Binance one, named with its source', (tester) async {
      await alertLine(binance, 51000);
      await pumpThree(tester);
      await prices(tester, Market.bybitPerpetual, [50000, 51000.5]);
      expect(find.byKey(const Key('alert-snackbar')), findsNothing);
      expect(stateOf(binance), AlertState.waiting);

      await prices(tester, Market.binanceSpot, [50000, 51000.5]);
      expect(stateOf(binance), AlertState.triggered);
      expect(
          find.text(en.alertFired(
            en.titleOf(binance),
            formatPrice(51000),
            formatPrice(51000.5),
          )),
          findsOneWidget);
    });

    testWidgets(
        'a Bybit perpetual alert fires on its own prices only and names the '
        'source and the perpetual kind in the SnackBar and the notification',
        (tester) async {
      await alertLine(bybitPerp, 51000);
      await alertLine(binance, 51000);
      await pumpThree(tester);
      expect(en.titleOf(bybitPerp),
          en.listingTitle('BTCUSDT', 'Bybit', en.marketKindPerpetual));

      await prices(tester, Market.bybitPerpetual, [50000, 51000.5]);
      expect(stateOf(bybitPerp), AlertState.triggered);
      expect(stateOf(binance), AlertState.waiting);
      expect(
          find.text(en.alertFired(
            en.titleOf(bybitPerp),
            formatPrice(51000),
            formatPrice(51000.5),
          )),
          findsOneWidget);

      // Hidden: the firing becomes a notification named the same way.
      await state.setAlert(bybitPerp, 'd1', AlertRepeat.once);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
      await prices(tester, Market.bybitPerpetual, [50000, 51001]);
      expect(notifier.shown, hasLength(1));
      expect(notifier.shown.single.$1, en.alertTitle(en.titleOf(bybitPerp)));
      expect(notifier.shown.single.$2,
          en.alertBody(formatPrice(51000), formatPrice(51001)));
      expect(stateOf(binance), AlertState.waiting);
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
    });
  });

  group('indicators, drawings and alerts on every market (018 US3)', () {
    const hlBtc = 'hyperliquid-perpetual:BTC';
    const hlPepe = 'hyperliquid-perpetual:kPEPE';
    const coinbase = 'coinbase-spot:BTC-USD';
    late FakeOnChainRepository onChain;

    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );

    CandleChartPainter painter(WidgetTester tester) =>
        tester.widget<CustomPaint>(painterFinder).painter!
            as CandleChartPainter;

    ChartFrame frame(WidgetTester tester) =>
        painter(tester).frame(tester.getSize(painterFinder));

    Offset onScreen(WidgetTester tester, Offset local) =>
        tester.getTopLeft(painterFinder) + local;

    String textOf(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    setUp(() {
      onChain = FakeOnChainRepository(days: {
        'btc': mvrvDays(
          DateTime.utc(2024),
          299,
          marketValue: (i) => 1000.0 + i * i,
          mvrv: (i) => 1.5 + (i % 10) / 10,
        ),
      });
      // Hyperliquid and Coinbase candles carry no taker buy volume.
      fakes[Market.hyperliquidPerpetual]!.takerBuyVolume = false;
      fakes[Market.coinbaseSpot]!.takerBuyVolume = false;
    });

    Future<void> pumpWithOnChain(WidgetTester tester) async {
      await tester.pumpWidget(FinChartApp(
        state: state,
        repository: fakes[Market.binanceSpot]!,
        markets: {
          for (final e in fakes.entries)
            if (e.key != Market.binanceSpot) e.key: e.value,
        },
        onChain: onChain,
      ));
      await tester.pumpAndSettle();
    }

    /// Opens the chart of [key] from its row, after checking that the row
    /// shows the source symbol [text] (a badge may show the same letters).
    Future<void> openRow(WidgetTester tester, String key, String text) async {
      final row = find.byKey(ValueKey('row-$key'));
      expect(find.descendant(of: row, matching: find.text(text)), findsWidgets);
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    Future<void> back(WidgetTester tester) async {
      final context = tester.element(find.byType(ChartScreen));
      await tester.tap(
          find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip));
      await tester.pumpAndSettle();
    }

    /// Every chart indicator turned on for [key].
    Future<void> allIndicators(String key) async {
      await state.setRsi(key, const RsiConfig(enabled: true));
      await state.setMacd(key, const MacdConfig(enabled: true));
      await state.setBollinger(key, const BollingerConfig(enabled: true));
      await state.setDelta(key, const DeltaConfig(enabled: true));
      await state.setCvd(key, const CvdConfig(enabled: true));
      await state.setMvrv(key, const MvrvConfig(enabled: true));
    }

    testWidgets(
        'a Hyperliquid perpetual BTC chart shows RSI, MACD and Bollinger '
        'values, "—" for Delta and CVD, and the MVRV Z of BTC', (tester) async {
      await state.addSymbol(hlBtc);
      await allIndicators(hlBtc);
      await allIndicators('BTCUSDT');
      await pumpWithOnChain(tester);

      await openRow(tester, hlBtc, 'BTC');
      expect(fakes[Market.hyperliquidPerpetual]!.candleFetchArgs.last,
          ('BTC', '1d'));
      expect(textOf(tester, 'rsi-legend-value'), isNot('—'));
      expect(textOf(tester, 'macd-legend-histogram'), isNot('—'));
      final band = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('band-legend-'));
      expect(band, findsOneWidget);
      expect(textOf(tester, 'delta-legend-value'), '—');
      expect(textOf(tester, 'cvd-legend-value'), '—');
      final hlMvrv = textOf(tester, 'mvrv-legend-latest');
      expect(hlMvrv, isNot('—'));

      await back(tester);
      await openRow(tester, 'BTCUSDT', 'BTCUSDT');
      expect(textOf(tester, 'delta-legend-value'), isNot('—'),
          reason: 'Binance candles carry the taker buy volume');
      expect(textOf(tester, 'mvrv-legend-latest'), hlMvrv,
          reason: 'the same coin, the same on-chain values');
      expect(onChain.dayRequests('btc'), 1, reason: 'shared by both charts');
    });

    testWidgets('a coin without MVRV values shows unsupported', (tester) async {
      await state.addSymbol(hlPepe);
      await state.setMvrv(hlPepe, const MvrvConfig(enabled: true));
      await pumpWithOnChain(tester);
      await openRow(tester, hlPepe, 'kPEPE');
      expect(textOf(tester, 'mvrv-legend-status'), en.mvrvUnsupported);
      expect(onChain.dayRequests('kpepe'), 0);
    });

    testWidgets('drawing tools place and move a line on a Coinbase chart',
        (tester) async {
      await state.addSymbol(coinbase);
      await pumpWithOnChain(tester);
      await openRow(tester, coinbase, 'BTC-USD');
      expect(
          fakes[Market.coinbaseSpot]!.candleFetchArgs.last, ('BTC-USD', '1d'));

      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      var f = frame(tester);
      await tester.tapAt(onScreen(
          tester,
          Offset(f.chartWidth / 2,
              f.layout.priceTop + f.layout.priceHeight * 0.4)));
      await tester.pumpAndSettle();
      final placed = state.drawingsFor(coinbase).single as HorizontalLine;

      // Select it, then drag it down.
      f = frame(tester);
      final at =
          onScreen(tester, Offset(f.chartWidth / 2, f.yOf(placed.price)));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      await tester.dragFrom(at, const Offset(0, 60));
      await tester.pumpAndSettle();
      final moved = state.drawingsFor(coinbase).single as HorizontalLine;
      expect(moved.id, placed.id);
      expect(moved.price, lessThan(placed.price));
      expect(painter(tester).drawings.single, moved);
    });

    testWidgets(
        'the alerts screen names every market\'s listing in both languages',
        (tester) async {
      const keys = [
        'BTCUSDT',
        'bybit-spot:BTCUSDT',
        'bybit-perpetual:BTCUSDT',
        hlBtc,
        'hyperliquid-spot:HYPE/USDC',
        coinbase,
      ];
      for (final key in keys) {
        final line =
            await state.addDrawing(key, const HorizontalLine(price: 51000));
        await state.setAlert(key, line!.id, AlertRepeat.once);
      }
      await pumpWithOnChain(tester);
      await tester.tap(find.byKey(const Key('alerts-button')));
      await tester.pumpAndSettle();

      const zh = AppStringsZhHant();
      for (final AppStrings strings in [en, zh]) {
        if (strings == zh) {
          await state.setLanguage(AppLanguage.zhHant);
          await tester.pumpAndSettle();
        }
        for (final key in keys) {
          final row = find.byKey(Key('alert-row-$key-d1'));
          await tester.scrollUntilVisible(row, 100);
          expect(
              find.descendant(
                  of: row, matching: find.text(strings.titleOf(key))),
              findsOneWidget,
              reason: '$key ${strings.runtimeType}');
        }
        await tester.scrollUntilVisible(
            find.byKey(Key('alert-row-${keys.first}-d1')), -100);
      }
      expect(zh.titleOf('bybit-perpetual:BTCUSDT'),
          zh.listingTitle('BTCUSDT', 'Bybit', zh.marketKindPerpetual));
      expect(
          zh.titleOf(coinbase), zh.listingTitle('BTC-USD', 'Coinbase', null));
    });
  });

  group('one market failing (018 US4)', () {
    const perp = 'bybit-perpetual:KASUSDT';
    const spot = 'bybit-spot:KASUSDT';
    const offline = MarketDataException.network('offline');

    Finder inRow(String key, Finder matching) => find.descendant(
          of: find.byKey(ValueKey('row-$key')),
          matching: matching,
        );

    Future<void> pumpTwo(WidgetTester tester) async {
      await state.addSymbol(perp);
      await state.addSymbol(spot);
      await pumpMarkets(tester);
    }

    testWidgets(
        'a reconnecting market marks only its rows; the other rows update',
        (tester) async {
      await pumpTwo(tester);
      fakes[Market.bybitPerpetual]!.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('row-offline-$perp')), findsOneWidget);
      expect(find.byKey(const ValueKey('row-offline-$spot')), findsNothing);
      expect(find.byKey(const ValueKey('row-offline-BTCUSDT')), findsNothing);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(RegExp.escape(en.rowNotLive))),
          findsOneWidget);
      semantics.dispose();
      expect(find.byKey(const Key('live-offline')), findsOneWidget);

      fakes[Market.bybitSpot]!.pushPrice('KASUSDT', 0.2);
      await tester.pumpAndSettle();
      expect(inRow(spot, find.text(formatPrice(0.2))), findsOneWidget);
      expect(inRow(perp, find.text(formatPrice(0.1001))), findsOneWidget,
          reason: 'its last price is kept');

      fakes[Market.bybitPerpetual]!.pushPriceStatus(LiveStatus.live);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('row-offline-$perp')), findsNothing);
      expect(find.byKey(const Key('live-offline')), findsNothing);
    });

    testWidgets(
        'each market whose prices fail has its own banner naming it; its '
        'retry reloads only that market', (tester) async {
      const rejected = MarketDataException.status(503, 'busy');
      fakes[Market.bybitPerpetual]!.pricesError = offline;
      fakes[Market.bybitSpot]!.pricesError = rejected;
      await pumpTwo(tester);
      Finder banner(Market m) => find.byKey(ValueKey('prices-error-${m.id}'));
      expect(banner(Market.bybitPerpetual), findsOneWidget);
      expect(banner(Market.bybitSpot), findsOneWidget);
      expect(banner(Market.binanceSpot), findsNothing);
      expect(
          find.text(en.pricesError(
            en.sourceAndKind('Bybit', en.marketKindPerpetual),
            en.errorText(offline),
          )),
          findsOneWidget);
      expect(
          find.text(en.pricesError(
            en.sourceAndKind('Bybit', en.marketKindSpot),
            en.errorText(rejected),
          )),
          findsOneWidget);

      final before = {
        for (final e in fakes.entries) e.key: e.value.priceFetches,
      };
      fakes[Market.bybitPerpetual]!.pricesError = null;
      await tapKey(tester, 'prices-retry-bybit-perpetual');
      for (final e in fakes.entries) {
        expect(e.value.priceFetches,
            before[e.key]! + (e.key == Market.bybitPerpetual ? 1 : 0),
            reason: e.key.id);
      }
      expect(banner(Market.bybitPerpetual), findsNothing);
      expect(banner(Market.bybitSpot), findsOneWidget);
      expect(inRow(perp, find.text(formatPrice(0.1001))), findsOneWidget);

      await state.setLanguage(AppLanguage.zhHant);
      await tester.pumpAndSettle();
      const zh = AppStringsZhHant();
      expect(
          find.text(zh.pricesError(
            zh.sourceAndKind('Bybit', zh.marketKindSpot),
            zh.errorText(rejected),
          )),
          findsOneWidget);
    });

    testWidgets(
        'a market whose prices fail shows no price on its rows only; the '
        'search names it and its retry reloads only that market',
        (tester) async {
      fakes[Market.bybitPerpetual]!.pricesError = offline;
      await pumpTwo(tester);
      expect(inRow(perp, find.text(formatPrice(0.1001))), findsNothing);
      expect(inRow(perp, find.text('—')), findsWidgets);
      expect(inRow(spot, find.text(formatPrice(0.1))), findsOneWidget);

      await openSearch(tester, 'KAS');
      expect(find.byKey(const ValueKey('search-failed-bybit-perpetual')),
          findsOneWidget);
      expect(
          find.text(en
              .searchFailed(en.sourceAndKind('Bybit', en.marketKindPerpetual))),
          findsOneWidget);
      expect(result(spot), findsOneWidget);
      expect(result(perp), findsNothing);

      final before = {
        for (final e in fakes.entries) e.key: e.value.priceFetches,
      };
      fakes[Market.bybitPerpetual]!.pricesError = null;
      await tapKey(tester, 'search-retry-bybit-perpetual');
      expect(result(perp), findsOneWidget);
      for (final e in fakes.entries) {
        expect(e.value.priceFetches,
            before[e.key]! + (e.key == Market.bybitPerpetual ? 1 : 0),
            reason: e.key.id);
      }
    });

    testWidgets('its chart shows the load error with a retry', (tester) async {
      fakes[Market.bybitPerpetual]!.candlesError = offline;
      await pumpTwo(tester);
      await tester.tap(inRow(perp, find.text('KASUSDT')));
      await tester.pumpAndSettle();
      expect(find.text(en.errorText(offline)), findsOneWidget);
      expect(find.byKey(const Key('price-legend')), findsNothing);
      expect(fakes[Market.binanceSpot]!.candleFetches, 0);

      fakes[Market.bybitPerpetual]!.candlesError = null;
      await tester.tap(find.text(en.retry));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('price-legend')), findsOneWidget);
    });

    testWidgets('alerts of the other markets still fire', (tester) async {
      fakes[Market.bybitPerpetual]!.pricesError = offline;
      final line =
          await state.addDrawing(spot, const HorizontalLine(price: 0.15));
      await state.setAlert(spot, line!.id, AlertRepeat.once);
      await pumpTwo(tester);
      fakes[Market.bybitPerpetual]!.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pumpAndSettle();

      for (final price in [0.1, 0.16]) {
        fakes[Market.bybitSpot]!.pushPriceToAll('KASUSDT', price);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(state.drawingsFor(spot).single.alert!.state, AlertState.triggered);
      expect(find.byKey(const Key('alert-snackbar')), findsOneWidget);
    });
  });

  group('searchListings', () {
    final catalogs = {
      Market.binanceSpot: [for (var i = 0; i < 150; i++) 'C${i}USDT'],
      Market.hyperliquidPerpetual: ['kPEPE', 'BTC'],
      Market.coinbaseSpot: ['BTC-USD'],
    };

    test('at most 100 results', () {
      expect(searchListings(catalogs, ''), hasLength(100));
      expect(searchListings(catalogs, 'C1'), hasLength(61));
    });

    test('the symbol or the coin matches, ignoring case on both sides', () {
      expect(searchListings(catalogs, 'kpepe').map((l) => l.key),
          ['hyperliquid-perpetual:kPEPE']);
      expect(searchListings(catalogs, 'btc').map((l) => l.key),
          ['hyperliquid-perpetual:BTC', 'coinbase-spot:BTC-USD']);
    });

    test('source and kind narrow the results', () {
      expect(
          searchListings(catalogs, 'btc', source: MarketSource.coinbase)
              .map((l) => l.key),
          ['coinbase-spot:BTC-USD']);
      expect(
          searchListings(catalogs, 'btc', kind: MarketKind.perpetual)
              .map((l) => l.key),
          ['hyperliquid-perpetual:BTC']);
    });
  });
}
