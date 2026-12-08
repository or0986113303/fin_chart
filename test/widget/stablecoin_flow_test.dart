import 'dart:async';
import 'dart:convert';

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/stablecoin_flows.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/indicator_setup.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/models/stablecoin.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_onchain_repository.dart';
import '../support/fake_repository.dart';

/// The stablecoin sub-pane in the app (024 spec US1-US3).
void main() {
  /// The fake candles are daily from 2024-01-01 (300 of them); the flows
  /// cover them and differ per day.
  final series = stablecoinSeriesOf(
    DateTime.utc(2024),
    320,
    flowOf: (coin, i) => switch (coin) {
      Stablecoin.usdt => StablecoinFlow(issued: 1000.0 + i, redeemed: 200),
      Stablecoin.usdc => StablecoinFlow(issued: 300, redeemed: 500.0 + i),
    },
  );

  late FakeOnChainRepository onChain;

  /// The stored [setup] (default: the stablecoin sub-pane on) of each of
  /// the listing keys [on].
  Map<String, Object> storedWith(List<String> on, IndicatorSetup? setup) => {
        for (final key in on)
          'setup.$key': jsonEncode((setup ??
                  IndicatorSetup.defaults.copyWith(
                      stablecoins: const StablecoinConfig(enabled: true)))
              .toJson()),
      };

  Future<AppState> stateWith(List<String> on, {IndicatorSetup? setup}) async {
    SharedPreferences.setMockInitialValues(storedWith(on, setup));
    final state = AppState(SettingsStore());
    await state.load();
    return state;
  }

  setUp(() {
    onChain = FakeOnChainRepository(stablecoinSeries: series);
  });

  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  CandleChart chart(WidgetTester tester) =>
      tester.widget<CandleChart>(find.byType(CandleChart));

  StablecoinPane? stablecoinPane(WidgetTester tester) =>
      chart(tester).subPanes.whereType<StablecoinPane>().firstOrNull;

  Future<void> pumpApp(
    WidgetTester tester,
    AppState state, {
    FakeRepository? market,
    Map<Market, FakeRepository> markets = const {},
  }) async {
    await tester.pumpWidget(
      FinChartApp(
        state: state,
        repository: market ?? FakeRepository(),
        markets: markets,
        onChain: onChain,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens the chart of the watchlist row of listing [key] (a short coin
  /// such as `BTC` also shows on the row's badge: either opens the chart).
  Future<void> openChart(WidgetTester tester, String key) async {
    await tester.tap(
      find
          .descendant(
            of: find.byKey(ValueKey('row-$key')),
            matching: find.text(key.split(':').last),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  /// Every candle of the chart on screen has the flows of its own UTC day.
  void expectAligned(WidgetTester tester) {
    final candles = painter(tester).candles;
    final pane = stablecoinPane(tester)!;
    for (final coin in Stablecoin.values) {
      final values = pane.values[coin]!;
      expect(values, hasLength(candles.length), reason: '$coin');
      for (var i = 0; i < candles.length; i++) {
        final t = candles[i].time.toUtc();
        expect(values[i], series[coin]![DateTime.utc(t.year, t.month, t.day)],
            reason: '$coin candle $i');
      }
    }
  }

  group('US1: the sub-pane on a chart', () {
    testWidgets('bars of every candle and the legend of the latest day',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(onChain.stablecoinRequests, 1);
      final pane = stablecoinPane(tester)!;
      expect(pane.status, StablecoinPaneStatus.ready);
      expect(pane.form, StablecoinForm.issuedRedeemed);
      expect(pane.dayNote, StablecoinDayNote.daily);
      expectAligned(tester);
      // The flows reach past the candles: the newest candle has a flow, but
      // without the crosshair the legend names the latest common day.
      final latest = stablecoinLatest(series)!;
      expect(pane.latest!.day, latest.day);
      expect(find.byKey(const Key('stablecoin-legend-day')), findsOneWidget);
      expect(find.byKey(const Key('stablecoin-legend-source')), findsOneWidget);
    });

    testWidgets('on a chart of every market (P8)', (tester) async {
      const keys = [
        'bybit-spot:BTCUSDT',
        'bybit-perpetual:BTCUSDT',
        'hyperliquid-perpetual:BTC',
        'coinbase-spot:BTC-USD',
      ];
      final state = await stateWith(keys);
      for (final key in keys) {
        await state.addSymbol(key);
      }
      await pumpApp(
        tester,
        state,
        markets: {
          for (final key in keys) Listing.parse(key)!.market: FakeRepository(),
        },
      );
      for (final key in keys) {
        await openChart(tester, key);
        expect(stablecoinPane(tester)?.status, StablecoinPaneStatus.ready,
            reason: key);
        // pageBack() knows the English tooltip only; the app is in
        // Traditional Chinese.
        final context = tester.element(find.byType(CandleChart));
        await tester.tap(find
            .byTooltip(MaterialLocalizations.of(context).backButtonTooltip));
        await tester.pumpAndSettle();
      }
      expect(onChain.stablecoinRequests, 1, reason: 'one load per run');
    });

    testWidgets(
        'scenario 2: pans, zooms and live candles keep each bar on its day',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      final market = FakeRepository()..enableLive();
      await pumpApp(tester, state, market: market);
      await openChart(tester, 'BTCUSDT');
      expectAligned(tester);

      final offset = painter(tester).offset;
      await tester.drag(painterFinder, const Offset(250, 0));
      await tester.pumpAndSettle();
      expect(painter(tester).offset, isNot(offset), reason: 'panned');
      expectAligned(tester);

      final visible = painter(tester).visible;
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester
          .sendEventToBinding(mouse.hover(tester.getCenter(painterFinder)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
      await tester.pumpAndSettle();
      expect(painter(tester).visible, isNot(visible), reason: 'zoomed');
      expectAligned(tester);

      final last = painter(tester).candles.last;
      market.pushCandle(Candle(
        time: last.time.add(const Duration(days: 1)),
        open: 100,
        high: 101,
        low: 99,
        close: 100,
        volume: 5,
      ));
      await tester.pumpAndSettle();
      expect(painter(tester).candles.last.time,
          last.time.add(const Duration(days: 1)));
      expectAligned(tester);
    });

    testWidgets(
        'scenario 6: off, the chart is as before and nothing is requested',
        (tester) async {
      // Volume and RSI on, the stablecoin sub-pane off.
      final state = await stateWith(
        ['BTCUSDT'],
        setup: IndicatorSetup.defaults.copyWith(
          volume: const VolumeConfig(enabled: true),
          rsi: const RsiConfig(enabled: true),
        ),
      );
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(stablecoinPane(tester), isNull);
      expect(
        [for (final p in chart(tester).subPanes) p.runtimeType],
        [VolumePane, RsiPane],
      );
      expect(chart(tester).pricePaneIndex, 0);
      expect(onChain.stablecoinRequests, 0);
    });
  });

  group('US2: the switch, the form and the pane order', () {
    const zh = AppStringsZhHant();
    const en = AppStringsEn();

    Future<void> tapKey(WidgetTester tester, Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }

    /// Closes the indicator sheet by tapping above it.
    Future<void> closeSheet(WidgetTester tester) async {
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'SC-002: two taps turn it on at once; the form switches at once and '
        'is kept (P1, P2)', (tester) async {
      final state = await stateWith(const []);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(stablecoinPane(tester), isNull);

      // Tap 1: the indicators button; tap 2: the switch (scrolling the sheet
      // to it is not a tap).
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('stablecoin-form')), findsNothing,
          reason: 'the form shows only while on');
      await tapKey(tester, const Key('stablecoin-switch'));
      expect(state.setupFor('BTCUSDT').stablecoins.enabled, isTrue);
      expect(stablecoinPane(tester)?.status, StablecoinPaneStatus.ready,
          reason: 'at once, behind the sheet');
      expect(onChain.stablecoinRequests, 1);

      await tapKey(tester, const Key('stablecoin-form-net'));
      expect(state.setupFor('BTCUSDT').stablecoins.form, StablecoinForm.net);
      expect(stablecoinPane(tester)!.form, StablecoinForm.net);
      await tapKey(tester, const Key('stablecoin-form-issued-redeemed'));
      expect(stablecoinPane(tester)!.form, StablecoinForm.issuedRedeemed);
      await tapKey(tester, const Key('stablecoin-form-net'));

      // Restart: kept for BTCUSDT only.
      final restarted = AppState(SettingsStore());
      await restarted.load();
      expect(restarted.setupFor('BTCUSDT').stablecoins,
          const StablecoinConfig(enabled: true, form: StablecoinForm.net));
      expect(
          restarted.setupFor('ETHUSDT').stablecoins, StablecoinConfig.defaults);
    });

    testWidgets('moves in the pane order and stays on across intervals (P6)',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tapKey(tester, const ValueKey('pane-up-stablecoins'));
      final order = state.setupFor('BTCUSDT').paneOrder;
      expect(order.indexOf(ChartPane.stablecoins),
          order.indexOf(ChartPane.mvrv) - 1);
      await closeSheet(tester);

      await tester.tap(find.text('1h'));
      await tester.pumpAndSettle();
      expect(stablecoinPane(tester)?.dayNote, StablecoinDayNote.intraday);
      await tester.tap(find.text('1w'));
      await tester.pumpAndSettle();
      expect(stablecoinPane(tester)?.dayNote, StablecoinDayNote.weekly);
      expect(state.setupFor('BTCUSDT').stablecoins.enabled, isTrue);
    });

    testWidgets('the switch row in both languages (US2 scenario 4)',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('stablecoin-switch')));
      await tester.pumpAndSettle();
      expect(find.text(zh.stablecoinHint), findsOneWidget);
      expect(find.text(zh.stablecoinFormIssuedRedeemed), findsOneWidget);
      expect(find.text(zh.stablecoinFormNet), findsOneWidget);
      await closeSheet(tester);

      await state.setLanguage(AppLanguage.en);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('stablecoin-switch')));
      await tester.pumpAndSettle();
      expect(find.text(en.stablecoinHint), findsOneWidget);
      expect(find.text(en.stablecoinFormNet), findsOneWidget);
      // The title is both the switch label and the pane order name.
      expect(find.text(en.stablecoinTitle), findsWidgets);
    });
  });

  group('US3: loading, failures and missing days', () {
    const zh = AppStringsZhHant();

    Future<void> goBack(WidgetTester tester) async {
      final context = tester.element(find.byType(CandleChart));
      await tester.tap(
          find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip));
      await tester.pumpAndSettle();
    }

    testWidgets('L3 / SC-004: the candles show while the values load',
        (tester) async {
      final gate = Completer<void>();
      onChain.stablecoinGate = gate;
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(painter(tester).candles, isNotEmpty,
          reason: 'the chart never waits for the values');
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.loading);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('stablecoin-legend-status')))
            .data,
        zh.stablecoinLoading,
      );

      gate.complete();
      await tester.pumpAndSettle();
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.ready);
      expect(find.byKey(const Key('stablecoin-legend-status')), findsNothing);
      expectAligned(tester);
      expect(onChain.stablecoinRequests, 1);
    });

    testWidgets('L4: a failure offers a retry; a tap loads the bars',
        (tester) async {
      onChain.stablecoinError = const MarketDataException.network('down');
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(painter(tester).candles, isNotEmpty);
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.unavailable);
      expect(
        find.descendant(
          of: find.byKey(const Key('stablecoin-retry')),
          matching: find.text(zh.stablecoinUnavailable),
        ),
        findsOneWidget,
      );
      expect(onChain.stablecoinRequests, 1);

      onChain.stablecoinError = null;
      await tester.tap(find.byKey(const Key('stablecoin-retry')));
      await tester.pumpAndSettle();
      expect(onChain.stablecoinRequests, 2);
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.ready);
      expect(find.byKey(const Key('stablecoin-retry')), findsNothing);
      expectAligned(tester);
    });

    testWidgets('a second chart shares the running load', (tester) async {
      final gate = Completer<void>();
      onChain.stablecoinGate = gate;
      final state = await stateWith(['BTCUSDT', 'ETHUSDT']);
      await state.addSymbol('ETHUSDT');
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.loading);
      await goBack(tester);

      await openChart(tester, 'ETHUSDT');
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.loading);
      expect(onChain.stablecoinRequests, 1, reason: 'no second request');

      gate.complete();
      await tester.pumpAndSettle();
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.ready);
      await goBack(tester);
      await openChart(tester, 'BTCUSDT');
      expect(stablecoinPane(tester)!.status, StablecoinPaneStatus.ready);
      expect(onChain.stablecoinRequests, 1, reason: 'still one per run');
    });

    testWidgets(
        'scenario 4: newer candles have no bar; the legend names the latest '
        'common day', (tester) async {
      // USDT published 290 days, USDC 280; the fake has 300 daily candles.
      final full = stablecoinSeriesOf(DateTime.utc(2024), 290);
      onChain = FakeOnChainRepository(stablecoinSeries: {
        Stablecoin.usdt: full[Stablecoin.usdt]!,
        Stablecoin.usdc:
            Map.fromEntries(full[Stablecoin.usdc]!.entries.take(280)),
      });
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      final candles = painter(tester).candles;
      final pane = stablecoinPane(tester)!;
      expect(pane.status, StablecoinPaneStatus.ready);
      final usdtEnd = DateTime.utc(2024).add(const Duration(days: 290));
      final usdcEnd = DateTime.utc(2024).add(const Duration(days: 280));
      expect(candles.last.time.toUtc().isBefore(usdtEnd), isFalse,
          reason: 'the candles reach past the published days');
      for (var i = 0; i < candles.length; i++) {
        final t = candles[i].time.toUtc();
        final day = DateTime.utc(t.year, t.month, t.day);
        expect(pane.values[Stablecoin.usdt]![i] == null, !day.isBefore(usdtEnd),
            reason: 'USDT candle $i');
        expect(pane.values[Stablecoin.usdc]![i] == null, !day.isBefore(usdcEnd),
            reason: 'USDC candle $i');
      }
      // Day 279 from 2024-01-01 is the latest day both coins have.
      expect(pane.latest!.day, DateTime.utc(2024, 10, 6));
      expect(
        tester
            .widget<Text>(find.byKey(const Key('stablecoin-legend-day')))
            .data,
        zh.stablecoinLatest('2024-10-06'),
      );
    });
  });
}
