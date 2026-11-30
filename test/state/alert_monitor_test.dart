import 'package:fin_chart/data/alert_notifier.dart';
import 'package:fin_chart/data/market_hub.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/state/alert_monitor.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/util/format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_alert_notifier.dart';
import '../support/fake_repository.dart';

void main() {
  const zh = AppStringsZhHant();
  late AppState state;
  late FakeRepository repo;
  late FakeAlertNotifier notifier;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
    repo = FakeRepository()..enableLive();
    notifier = FakeAlertNotifier(current: NotificationPermission.granted);
    clock = DateTime.utc(2024, 11, 24, 12);
  });

  AlertMonitor monitorOf() => AlertMonitor(
        state: state,
        hub: binanceHub(repo),
        notifier: notifier,
        now: () => clock,
      );

  /// A horizontal line at [price] on [symbol] with an alert; returns its id.
  Future<String> lineWithAlert(
    double price, {
    String symbol = 'BTCUSDT',
    AlertRepeat repeat = AlertRepeat.once,
  }) async {
    final line = await state.addDrawing(symbol, HorizontalLine(price: price));
    await state.setAlert(symbol, line!.id, repeat);
    return line.id;
  }

  Alert alertOf(String id, [String symbol = 'BTCUSDT']) =>
      state.drawingsFor(symbol).firstWhere((d) => d.id == id).alert!;

  /// Pushes [price] of [symbol] and delivers it.
  Future<void> price(
    WidgetTester tester,
    double price, [
    String symbol = 'BTCUSDT',
  ]) async {
    repo.pushPrice(symbol, price);
    await tester.pump();
  }

  testWidgets('without waiting alerts there is no subscription',
      (tester) async {
    await state.addDrawing('BTCUSDT', const HorizontalLine(price: 1));
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    expect(monitor.symbols, isEmpty);
    expect(repo.priceWatchArgs, isEmpty);
  });

  testWidgets(
      'subscribes to the symbols with a waiting alert and follows '
      'changes', (tester) async {
    await lineWithAlert(51000);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    expect(repo.priceWatchArgs, [
      {'BTCUSDT'},
    ]);

    final eth = await lineWithAlert(2600, symbol: 'ETHUSDT');
    expect(repo.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT'});
    expect(repo.priceCancelled.first, isTrue);

    await state.setAlert('ETHUSDT', eth, null);
    expect(repo.priceWatchArgs.last, {'BTCUSDT'});
    await state.setAlert('BTCUSDT', 'd1', null);
    expect(monitor.symbols, isEmpty);
    expect(repo.priceCancelled.last, isTrue);
    expect(repo.priceWatchArgs, hasLength(3), reason: 'none for no symbols');
  });

  testWidgets('SC-004: in front a crossing price is a firing at once',
      (tester) async {
    final id = await lineWithAlert(51000);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);

    await price(tester, 50000);
    expect(firings, isEmpty);
    expect(alertOf(id).watching, AlertSide.rising);

    // Delivered while the price event is handled: no timer runs.
    await price(tester, 51000.5);
    expect(firings, hasLength(1));
    final firing = firings.single;
    expect(firing.symbol, 'BTCUSDT');
    expect(firing.drawingId, id);
    expect(firing.kind, AlertLineKind.hline);
    expect(firing.level, 51000);
    expect(firing.price, 51000.5);
    expect(firing.time, clock);
    expect(alertOf(id).state, AlertState.triggered);
    expect(notifier.shown, isEmpty);

    await price(tester, 52000);
    expect(firings, hasLength(1), reason: 'once');
  });

  testWidgets('hidden with permission shows one notification', (tester) async {
    await lineWithAlert(51000);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);
    monitor.setInFront(false);

    await price(tester, 50000);
    await price(tester, 51010);
    expect(notifier.shown, [
      (
        zh.alertTitle(zh.titleOf('BTCUSDT')),
        zh.alertBody(formatPrice(51000), formatPrice(51010)),
        zh.alertChannelName,
      ),
    ]);
    expect(firings, isEmpty);
    monitor.setInFront(true);
    await tester.pump();
    expect(firings, isEmpty, reason: 'delivered once');
  });

  testWidgets('hidden without permission is queued until in front',
      (tester) async {
    notifier.current = NotificationPermission.denied;
    await lineWithAlert(51000);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);
    monitor.setInFront(false);

    await price(tester, 50000);
    await price(tester, 51010);
    expect(notifier.shown, isEmpty);
    expect(firings, isEmpty);

    monitor.setInFront(true);
    await tester.pump();
    expect(firings, hasLength(1));
    monitor.setInFront(false);
    monitor.setInFront(true);
    await tester.pump();
    expect(firings, hasLength(1), reason: 'delivered once');
  });

  testWidgets('every time fires again only after the quiet period',
      (tester) async {
    final id = await lineWithAlert(51000, repeat: AlertRepeat.everyTime);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);

    await price(tester, 50990);
    await price(tester, 51010);
    expect(firings, hasLength(1));
    expect(alertOf(id).watching, AlertSide.falling);

    clock = clock.add(const Duration(seconds: 10));
    await price(tester, 50990);
    expect(firings, hasLength(1), reason: 'quiet period');

    clock = clock.add(const Duration(seconds: 51));
    await price(tester, 50980);
    expect(firings, hasLength(2));
    expect(alertOf(id).state, AlertState.waiting);
  });

  testWidgets('a trend line alert fires along its slope', (tester) async {
    final line = await state.addDrawing(
      'BTCUSDT',
      TrendLine(
        a: ChartPoint(clock.subtract(const Duration(hours: 12)), 50000),
        b: ChartPoint(clock.add(const Duration(hours: 12)), 52000),
      ),
    );
    await state.setAlert('BTCUSDT', line!.id, AlertRepeat.once);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);

    await price(tester, 50900);
    await price(tester, 50999);
    expect(firings, isEmpty);
    await price(tester, 51001);
    expect(firings, hasLength(1));
    expect(firings.single.kind, AlertLineKind.trend);
    expect(firings.single.level, closeTo(51000, 1e-6));
  });

  testWidgets('after a reconnect the stored side fires', (tester) async {
    await lineWithAlert(51000);
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);
    await price(tester, 50000);

    repo.pushPriceResumed();
    await tester.pump();
    await price(tester, 51500);
    expect(firings, hasLength(1));
  });

  testWidgets('a new monitor over stored state fires from the stored side',
      (tester) async {
    final id = await lineWithAlert(51000);
    await state.updateAlert(
      'BTCUSDT',
      id,
      const Alert(repeat: AlertRepeat.once, watching: AlertSide.rising),
    );
    state = AppState(SettingsStore());
    await state.load();
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    final firings = <AlertFiring>[];
    monitor.firings.listen(firings.add);

    await price(tester, 51200);
    expect(firings, hasLength(1), reason: 'the first price fires');
  });

  testWidgets('not paused while hidden; dispose cancels', (tester) async {
    await lineWithAlert(51000);
    final monitor = monitorOf();
    monitor.setInFront(false);
    await tester.pump();
    expect(repo.priceCancelled.single, isFalse);
    monitor.dispose();
    expect(repo.priceCancelled.single, isTrue);
  });

  testWidgets('ensurePermission asks only when not asked yet', (tester) async {
    notifier.current = NotificationPermission.notAsked;
    final monitor = monitorOf();
    addTearDown(monitor.dispose);
    expect(await monitor.ensurePermission(), NotificationPermission.granted);
    expect(await monitor.ensurePermission(), NotificationPermission.granted);
    expect(notifier.requests, 1);
    expect(monitor.notificationPermission, NotificationPermission.granted);

    notifier.current = NotificationPermission.denied;
    expect(await monitor.ensurePermission(), NotificationPermission.denied);
    expect(notifier.requests, 1, reason: 'a refusal is not asked again');
  });

  group('one price stream per market (018 US3)', () {
    const perp = 'bybit-perpetual:BTCUSDT';
    const hlPerp = 'hyperliquid-perpetual:BTC';
    late FakeRepository bybit;
    late FakeRepository hyperliquid;

    setUp(() {
      bybit = FakeRepository()..enableLive();
      hyperliquid = FakeRepository()..enableLive();
    });

    AlertMonitor marketsMonitor() => AlertMonitor(
          state: state,
          hub: MarketHub({
            Market.binanceSpot: repo,
            Market.bybitPerpetual: bybit,
            Market.hyperliquidPerpetual: hyperliquid,
          }),
          notifier: notifier,
          now: () => clock,
        );

    Future<void> push(
      WidgetTester tester,
      FakeRepository fake,
      String symbol,
      List<double> values,
    ) async {
      for (final v in values) {
        fake.pushPrice(symbol, v);
        await tester.pump();
      }
    }

    testWidgets(
        'each market with waiting alerts gets one stream of its source '
        'symbols; a market without them gets none', (tester) async {
      await lineWithAlert(51000, symbol: perp);
      final monitor = marketsMonitor();
      addTearDown(monitor.dispose);
      expect(bybit.priceWatchArgs, [
        {'BTCUSDT'},
      ]);
      expect(repo.priceWatchArgs, isEmpty);
      expect(hyperliquid.priceWatchArgs, isEmpty);

      await lineWithAlert(52000, symbol: hlPerp);
      await lineWithAlert(2600, symbol: 'ETHUSDT');
      expect(hyperliquid.priceWatchArgs, [
        {'BTC'},
      ]);
      expect(repo.priceWatchArgs, [
        {'ETHUSDT'},
      ]);
      expect(bybit.priceWatchArgs, hasLength(1),
          reason: 'another market\'s change leaves this stream');
      expect(bybit.priceCancelled.single, isFalse);
      expect(monitor.symbols, {perp, hlPerp, 'ETHUSDT'});
    });

    testWidgets(
        'an alert on Bybit perpetual BTCUSDT fires only on that market\'s '
        'prices', (tester) async {
      final id = await lineWithAlert(51000, symbol: perp);
      await lineWithAlert(51000);
      final monitor = marketsMonitor();
      addTearDown(monitor.dispose);
      final firings = <AlertFiring>[];
      monitor.firings.listen(firings.add);

      await push(tester, repo, 'BTCUSDT', [50000, 51000.5]);
      expect(firings.map((f) => f.symbol), ['BTCUSDT']);
      expect(alertOf(id, perp).state, AlertState.waiting);

      await push(tester, bybit, 'BTCUSDT', [50000, 51000.5]);
      expect(firings.map((f) => f.symbol), ['BTCUSDT', perp]);
      expect(alertOf(id, perp).state, AlertState.triggered);

      // A symbol the stream was not asked for is dropped.
      await lineWithAlert(60000, symbol: perp);
      await push(tester, bybit, 'ETHUSDT', [59000, 61000]);
      expect(firings, hasLength(2));
    });

    testWidgets('hidden: notified with permission, queued without, per market',
        (tester) async {
      await lineWithAlert(51000, symbol: perp);
      await lineWithAlert(52000, symbol: hlPerp);
      final monitor = marketsMonitor();
      addTearDown(monitor.dispose);
      final firings = <AlertFiring>[];
      monitor.firings.listen(firings.add);
      monitor.setInFront(false);

      await push(tester, bybit, 'BTCUSDT', [50000, 51010]);
      expect(notifier.shown.map((s) => s.$1), [
        zh.alertTitle(zh.titleOf(perp)),
      ]);

      notifier.current = NotificationPermission.denied;
      await push(tester, hyperliquid, 'BTC', [51000, 52010]);
      expect(notifier.shown, hasLength(1));
      expect(firings, isEmpty);

      monitor.setInFront(true);
      await tester.pump();
      expect(firings.map((f) => f.symbol), [hlPerp]);
      expect(firings.single.price, 52010);
    });

    testWidgets('a reconnect of one market does not resubscribe the others',
        (tester) async {
      await lineWithAlert(51000, symbol: perp);
      await lineWithAlert(51000);
      // Disposed at the end of the test.
      final monitor = marketsMonitor();
      final firings = <AlertFiring>[];
      monitor.firings.listen(firings.add);

      bybit.pushPriceStatus(LiveStatus.reconnecting);
      await tester.pump();
      bybit
        ..pushPriceStatus(LiveStatus.live)
        ..pushPriceResumed();
      await tester.pump();
      expect(repo.priceWatchArgs, hasLength(1));
      expect(repo.priceCancelled.single, isFalse);
      expect(bybit.priceWatchArgs, hasLength(1));
      expect(bybit.priceCancelled.single, isFalse);

      await push(tester, repo, 'BTCUSDT', [50000, 51000.5]);
      await push(tester, bybit, 'BTCUSDT', [50000, 51000.5]);
      expect(firings.map((f) => f.symbol), ['BTCUSDT', perp]);

      monitor.dispose();
      expect(repo.priceCancelled.single, isTrue);
      expect(bybit.priceCancelled.single, isTrue);
    });
  });
}
