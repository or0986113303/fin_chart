import 'dart:async';
import 'dart:convert';

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/indicators/holder_supply.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/holder_supply_config.dart';
import 'package:fin_chart/models/indicator_setup.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_holder_supply_repository.dart';
import '../support/fake_repository.dart';

/// The holder sub-pane in the app (029 spec US1, P1-P3, SC-002, SC-004,
/// SC-005).
void main() {
  const zh = AppStringsZhHant();
  const en = AppStringsEn();
  const btcTime = (HolderCoin.btc, HolderForm.holdingTime);
  const btcAmount = (HolderCoin.btc, HolderForm.holdingAmount);
  const ethTime = (HolderCoin.eth, HolderForm.holdingTime);

  /// The fake candles are daily from 2024-01-01 (300 of them, whatever the
  /// interval); the series cover them and differ per day.
  final last = DateTime.utc(2024, 11, 15);
  final series = {
    btcTime: FakeHolderSupplyRepository.daysOf(HolderForm.holdingTime, last),
    btcAmount:
        FakeHolderSupplyRepository.daysOf(HolderForm.holdingAmount, last),
    ethTime: FakeHolderSupplyRepository.daysOf(HolderForm.holdingTime, last),
  };

  late FakeHolderSupplyRepository holders;

  setUp(() {
    holders = FakeHolderSupplyRepository(days: Map.of(series));
  });

  /// The stored setup with the holder sub-pane on in [form] for each of
  /// the listing keys [on].
  Future<AppState> stateWith(
    List<String> on, {
    HolderForm form = HolderForm.holdingTime,
    IndicatorSetup? setup,
    AppLanguage language = AppLanguage.zhHant,
  }) async {
    SharedPreferences.setMockInitialValues({
      'language': language.tag,
      for (final key in on)
        'setup.$key': jsonEncode((setup ??
                IndicatorSetup.defaults.copyWith(
                    holders: HolderSupplyConfig(enabled: true, form: form)))
            .toJson()),
    });
    final state = AppState(SettingsStore());
    await state.load();
    return state;
  }

  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  CandleChart chart(WidgetTester tester) =>
      tester.widget<CandleChart>(find.byType(CandleChart));

  HoldersPane? holdersPane(WidgetTester tester) =>
      chart(tester).subPanes.whereType<HoldersPane>().firstOrNull;

  Future<void> pumpApp(
    WidgetTester tester,
    AppState state, {
    Map<Market, FakeRepository> markets = const {},
  }) async {
    await tester.pumpWidget(
      FinChartApp(
        state: state,
        repository: FakeRepository(),
        markets: markets,
        holders: holders,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Opens the chart of the watchlist row of listing [key].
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

  Future<void> goBack(WidgetTester tester) async {
    final context = tester.element(find.byType(CandleChart));
    await tester.tap(
        find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  /// The pane on screen holds the values of [key]'s series for every
  /// candle of [interval].
  void expectAligned(
    WidgetTester tester,
    (HolderCoin, HolderForm) key,
    Duration interval,
  ) {
    final candles = painter(tester).candles;
    final pane = holdersPane(tester)!;
    final expected = holderSupplyForCandles(candles, interval,
        HolderSeries(coin: key.$1, form: key.$2, days: series[key]!));
    expect(pane.values, hasLength(candles.length));
    expect(pane.values, expected);
    expect(pane.values.whereType<List<double>>(), isNotEmpty);
  }

  group('US1: the holding-time lines on a chart', () {
    testWidgets('BTCUSDT: values of every candle, one request, credited',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      final pane = holdersPane(tester)!;
      expect(pane.status, HoldersPaneStatus.ready);
      expect(pane.form, HolderForm.holdingTime);
      expect(pane.intraday, isFalse);
      expectAligned(tester, btcTime, const Duration(days: 1));
      // The first candle (2024-01-01) has that day's values.
      expect(
          pane.values.first,
          series[btcTime]!
              .firstWhere((d) => d.day == DateTime.utc(2024))
              .values);
      expect(pane.latest!.day, last);
      expect(holders.requests.map((r) => (r.coin, r.form)), [btcTime]);
      expect(find.byKey(const Key('holders-legend-source')), findsOneWidget);
      expect(find.text(zh.holdersTitle), findsOneWidget);
    });

    testWidgets(
        '1h and 1w: the candle day, the whole-day note, the newest '
        'day of the week (A1, A2)', (tester) async {
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      await tester.tap(find.text('1h'));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.intraday, isTrue);
      expectAligned(tester, btcTime, const Duration(hours: 1));
      await tester.tap(find.text('1w'));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.intraday, isFalse);
      expectAligned(tester, btcTime, const Duration(days: 7));
      expect(holders.requests, hasLength(1), reason: 'one load per run');
    });

    testWidgets('ETHUSDT and a BTC pair of another market (P2, SC-005)',
        (tester) async {
      const bybit = 'bybit-spot:BTCUSDT';
      final state = await stateWith(['BTCUSDT', 'ETHUSDT', bybit]);
      await state.addSymbol(bybit);
      await pumpApp(tester, state,
          markets: {Listing.parse(bybit)!.market: FakeRepository()});

      await openChart(tester, 'ETHUSDT');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expectAligned(tester, ethTime, const Duration(days: 1));
      await goBack(tester);

      await openChart(tester, 'BTCUSDT');
      expectAligned(tester, btcTime, const Duration(days: 1));
      await goBack(tester);
      await openChart(tester, bybit);
      expectAligned(tester, btcTime, const Duration(days: 1));
      expect(holders.requests.map((r) => (r.coin, r.form)), [ethTime, btcTime],
          reason: 'one load per series, shared by every chart');
    });

    testWidgets('a second chart shares the running load (SC-005)',
        (tester) async {
      holders.gates[btcTime] = Completer<void>();
      const bybit = 'bybit-spot:BTCUSDT';
      final state = await stateWith(['BTCUSDT', bybit]);
      await state.addSymbol(bybit);
      await pumpApp(tester, state,
          markets: {Listing.parse(bybit)!.market: FakeRepository()});
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.loading);
      expect(painter(tester).candles, isNotEmpty, reason: 'L1');
      await goBack(tester);
      await openChart(tester, bybit);
      expect(holdersPane(tester)!.status, HoldersPaneStatus.loading);
      holders.gates[btcTime]!.complete();
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(holders.requests, hasLength(1));
    });

    testWidgets(
        'off: the chart is as before and nothing is requested '
        '(SC-004)', (tester) async {
      final state = await stateWith(
        ['BTCUSDT'],
        setup: IndicatorSetup.defaults.copyWith(
          volume: const VolumeConfig(enabled: true),
          rsi: const RsiConfig(enabled: true),
        ),
      );
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester), isNull);
      expect([for (final p in chart(tester).subPanes) p.runtimeType],
          [VolumePane, RsiPane]);
      expect(holders.requests, isEmpty);
    });

    testWidgets('a failure offers a retry; a tap loads the lines (L2)',
        (tester) async {
      holders.errors[btcTime] = Exception('offline');
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.unavailable);
      holders.errors.remove(btcTime);
      await tester.tap(find.byKey(const Key('holders-retry')));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(holders.requests, hasLength(2));
    });
  });

  group('the switch and the form (P1-P3, SC-002)', () {
    testWidgets('two taps turn it on; the form switches and is kept',
        (tester) async {
      final state = await stateWith(const []);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester), isNull);

      // Tap 1: the indicators button; tap 2: the switch.
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('holders-form')), findsNothing,
          reason: 'the form shows only while on');
      await tapKey(tester, const Key('holders-switch'));
      expect(state.setupFor('BTCUSDT').holders.enabled, isTrue);
      expect(holdersPane(tester)?.status, HoldersPaneStatus.ready,
          reason: 'at once, behind the sheet');

      await tapKey(tester, const Key('holders-form-amount'));
      expect(state.setupFor('BTCUSDT').holders.form, HolderForm.holdingAmount);
      expect(holdersPane(tester)!.form, HolderForm.holdingAmount);
      expect(holdersPane(tester)!.values.whereType<List<double>>().first,
          hasLength(5));
      expect(
          holders.requests.map((r) => (r.coin, r.form)), [btcTime, btcAmount]);
      await tapKey(tester, const Key('holders-form-time'));
      expect(holdersPane(tester)!.form, HolderForm.holdingTime);
      expect(holders.requests, hasLength(2), reason: 'kept for the run');
      await tapKey(tester, const Key('holders-form-amount'));

      // Restart: kept for BTCUSDT only.
      final restarted = AppState(SettingsStore());
      await restarted.load();
      expect(
          restarted.setupFor('BTCUSDT').holders,
          const HolderSupplyConfig(
              enabled: true, form: HolderForm.holdingAmount));
      expect(restarted.setupFor('ETHUSDT').holders, const HolderSupplyConfig());
    });

    testWidgets('ETH: the wallet-size form is disabled with a note (P3)',
        (tester) async {
      final state = await stateWith(['ETHUSDT'], language: AppLanguage.en);
      await pumpApp(tester, state);
      await openChart(tester, 'ETHUSDT');
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('holders-form')));
      await tester.pumpAndSettle();
      expect(find.text(en.holdersBtcOnly), findsOneWidget);
      await tester.tap(find.byKey(const Key('holders-form-amount')));
      await tester.pumpAndSettle();
      expect(state.setupFor('ETHUSDT').holders.form, HolderForm.holdingTime);
      expect(holdersPane(tester)!.form, HolderForm.holdingTime);
    });

    testWidgets(
        'ETH with a balance form from make default shows the holding '
        'time', (tester) async {
      final state =
          await stateWith(['ETHUSDT'], form: HolderForm.holdingAmount);
      await pumpApp(tester, state);
      await openChart(tester, 'ETHUSDT');
      expect(holdersPane(tester)!.form, HolderForm.holdingTime);
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(holders.requests.map((r) => (r.coin, r.form)), [ethTime]);
    });

    testWidgets('another coin: the switch is disabled with a note (P2)',
        (tester) async {
      final state = await stateWith(const [], language: AppLanguage.en);
      await state.addSymbol('SOLUSDT');
      await pumpApp(tester, state);
      await openChart(tester, 'SOLUSDT');
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('holders-switch')));
      await tester.pumpAndSettle();
      expect(find.text(en.holdersUnsupported), findsOneWidget);
      await tester.tap(find.byKey(const Key('holders-switch')));
      await tester.pumpAndSettle();
      expect(state.setupFor('SOLUSDT').holders.enabled, isFalse);
      expect(holders.requests, isEmpty);
    });

    testWidgets('the switch row in both languages', (tester) async {
      final state = await stateWith(const []);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('holders-switch')));
      expect(find.text(zh.holdersTitle), findsWidgets);
      expect(find.text(zh.holdersHint), findsOneWidget);
    });
  });

  group('US3: order, reset, default, heights (P4, FR-006)', () {
    testWidgets('moves in the pane order like any sub-pane', (tester) async {
      final state = await stateWith(
        ['BTCUSDT'],
        setup: IndicatorSetup.defaults.copyWith(
          rsi: const RsiConfig(enabled: true),
          holders: const HolderSupplyConfig(enabled: true),
        ),
      );
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect([for (final p in chart(tester).subPanes) p.runtimeType],
          [RsiPane, HoldersPane]);
      expect(state.setupFor('BTCUSDT').paneOrder.last, ChartPane.holders);

      await tester.tap(find.byKey(const Key('indicators-button')));
      await tester.pumpAndSettle();
      // Up past the hidden kinds until it is above RSI.
      for (var i = 0;
          i < ChartPane.values.length &&
              chart(tester).subPanes.first is! HoldersPane;
          i++) {
        await tapKey(tester, const ValueKey('pane-up-holders'));
      }
      expect([for (final p in chart(tester).subPanes) p.runtimeType],
          [HoldersPane, RsiPane]);
      final order = state.setupFor('BTCUSDT').paneOrder;
      expect(order.indexOf(ChartPane.holders),
          lessThan(order.indexOf(ChartPane.rsi)));
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
    });

    testWidgets(
        'reset this chart turns it off; make default carries it to a '
        'chart opened later', (tester) async {
      final state =
          await stateWith(['BTCUSDT'], form: HolderForm.holdingAmount);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester)!.form, HolderForm.holdingAmount);

      await state.resetSymbol('BTCUSDT');
      await tester.pumpAndSettle();
      expect(holdersPane(tester), isNull);
      expect(state.setupFor('BTCUSDT').holders, const HolderSupplyConfig());

      await state.setHolders(
          'BTCUSDT',
          const HolderSupplyConfig(
              enabled: true, form: HolderForm.holdingAmount));
      await state.makeDefault('BTCUSDT');
      await tester.pumpAndSettle();
      await goBack(tester);
      // ETHUSDT has no setup of its own yet: it takes the new default, and
      // shows the holding time, the form ETH has (P3).
      await openChart(tester, 'ETHUSDT');
      expect(state.setupFor('ETHUSDT').holders.enabled, isTrue);
      expect(holdersPane(tester)!.form, HolderForm.holdingTime);
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
    });

    testWidgets(
        'its height is resized like any sub-pane and kept for the kind '
        '(028)', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = await stateWith(['BTCUSDT', 'ETHUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      final before = painter(tester).frame(tester.getSize(painterFinder));
      final border = tester.getTopLeft(painterFinder) +
          Offset(150, before.layout.separators.first);
      await tester.dragFrom(border, const Offset(0, -60));
      await tester.pumpAndSettle();
      final after = painter(tester).frame(tester.getSize(painterFinder));
      expect(after.layout.subPaneHeight(0),
          closeTo(before.layout.subPaneHeight(0) + 60, 1));
      final share = state.paneHeights.shares[ChartPane.holders];
      expect(share, isNotNull);

      await goBack(tester);
      await openChart(tester, 'ETHUSDT');
      expect(holdersPane(tester), isNotNull);
      expect(painter(tester).subShares!.single, closeTo(share!, 1e-12));
    });
  });

  group('US4: stored days, failures and the budget (L1-L4)', () {
    testWidgets('a restart shows the stored lines without a request (L3)',
        (tester) async {
      // Up to today, so the stored series is not due for a refresh, and
      // back past the first fake candle (2024-01-01).
      final now = DateTime.now().toUtc();
      holders.days[btcTime] = FakeHolderSupplyRepository.daysOf(
          HolderForm.holdingTime, DateTime.utc(now.year, now.month, now.day),
          count: 1200);
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      final shown = holdersPane(tester)!.values;
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(holders.requests, hasLength(1));

      await tester.pumpWidget(const SizedBox());
      final restarted = AppState(SettingsStore());
      await restarted.load();
      await pumpApp(tester, restarted);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(holdersPane(tester)!.values, shown);
      expect(holders.requests, hasLength(1));
    });

    testWidgets(
        'the balance form failing leaves the holding time ready '
        '(spec Edge Cases)', (tester) async {
      holders.errors[btcAmount] = Exception('offline');
      final state = await stateWith(['BTCUSDT']);
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);

      await state.setHolders(
          'BTCUSDT',
          const HolderSupplyConfig(
              enabled: true, form: HolderForm.holdingAmount));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.status, HoldersPaneStatus.unavailable);
      expect(find.byKey(const Key('holders-retry')), findsOneWidget);

      await state.setHolders(
          'BTCUSDT', const HolderSupplyConfig(enabled: true));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.status, HoldersPaneStatus.ready);
      expect(
          holders.requests.map((r) => (r.coin, r.form)), [btcTime, btcAmount]);
    });

    testWidgets('over the budget: unavailable, nothing requested (L4)',
        (tester) async {
      final state = await stateWith(['BTCUSDT']);
      final now = DateTime.now().toUtc();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'holdersRequests',
        jsonEncode({
          'v': 1,
          't': [
            for (var i = 0; i < 6; i++)
              now.subtract(Duration(minutes: i)).millisecondsSinceEpoch,
          ],
        }),
      );
      await pumpApp(tester, state);
      await openChart(tester, 'BTCUSDT');
      expect(painter(tester).candles, isNotEmpty, reason: 'L1');
      expect(holdersPane(tester)!.status, HoldersPaneStatus.unavailable);
      await tester.tap(find.byKey(const Key('holders-retry')));
      await tester.pumpAndSettle();
      expect(holdersPane(tester)!.status, HoldersPaneStatus.unavailable);
      expect(holders.requests, isEmpty);
    });
  });
}
