import 'dart:async';

import 'package:fin_chart/data/market_hub.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/day_open.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/state/price_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repository.dart';

void main() {
  late FakeRepository repo;
  late PriceFeed feed;
  late int notifications;

  setUp(() {
    repo = FakeRepository()..enableLive();
    feed = PriceFeed(hub: binanceHub(repo));
    notifications = 0;
    feed.addListener(() => notifications++);
  });

  tearDown(() => feed.dispose());

  group('PriceFeed', () {
    test('setSymbols subscribes with the set, then fetches', () async {
      feed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await pumpEventQueue();
      expect(repo.calls.take(2), ['watchPrices', 'fetchPrices']);
      expect(repo.priceWatchArgs.single, {'BTCUSDT', 'ETHUSDT'});
      expect(feed.prices['BTCUSDT'], 50000);
      expect(feed.error, isNull);
    });

    test('a live price overlays the fetched one and notifies', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      final before = notifications;
      repo.pushPrice('BTCUSDT', 51000);
      await pumpEventQueue();
      expect(feed.prices['BTCUSDT'], 51000);
      expect(notifications, greaterThan(before));
    });

    test('a price buffered during a pending fetch wins over the fetched one',
        () async {
      final gate = repo.pricesGate = Completer<void>();
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.pushPrice('BTCUSDT', 52000);
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();
      expect(feed.prices['BTCUSDT'], 52000);
    });

    test('the same set does nothing; another set resubscribes', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      expect(repo.priceWatchArgs, hasLength(1));

      feed.setSymbols({'BTCUSDT', 'SOLUSDT'});
      await pumpEventQueue();
      expect(repo.priceCancelled.first, isTrue);
      expect(repo.priceWatchArgs.last, {'BTCUSDT', 'SOLUSDT'});
    });

    test(
        'an empty set subscribes to and fetches nothing (018: no market '
        'in use)', () async {
      feed.setSymbols({});
      await pumpEventQueue();
      expect(repo.priceWatchArgs, isEmpty);
      expect(repo.priceFetches, 0);
      expect(feed.prices, isEmpty);
      expect(feed.status, isNull);
    });

    test('a price of a symbol outside the set is ignored', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.pushPrice('ETHUSDT', 1);
      await pumpEventQueue();
      expect(feed.prices['ETHUSDT'], isNull);
    });

    test('refresh() fetches without cancelling the subscription', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.prices = {...repo.prices, 'BTCUSDT': 60000};
      await feed.refresh();
      await pumpEventQueue();
      expect(feed.prices['BTCUSDT'], 60000);
      expect(repo.priceWatchArgs, hasLength(1));
      expect(repo.priceCancelled.single, isFalse);
    });

    test('a fetch error is kept until a fetch succeeds', () async {
      repo.pricesError = const MarketDataException.network('offline');
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      expect(feed.error, isA<MarketDataException>());

      repo.pricesError = null;
      await feed.refresh();
      expect(feed.error, isNull);
      expect(feed.prices['BTCUSDT'], 50000);
    });

    test('prices hold the watched listings only (018 key translation)',
        () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      expect(feed.prices.keys, ['BTCUSDT']);
    });

    test('status follows the stream', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.pushPriceStatus(LiveStatus.reconnecting);
      await pumpEventQueue();
      expect(feed.status, LiveStatus.reconnecting);
    });
  });

  group('PriceFeed catching up and pausing', () {
    test('LiveResumed fetches the prices again', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.prices = {...repo.prices, 'BTCUSDT': 61000};
      repo.pushPriceResumed();
      await pumpEventQueue();
      expect(repo.priceFetches, 2);
      expect(feed.prices['BTCUSDT'], 61000);
    });

    test('pause() cancels; resume() resubscribes and catches up', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      final gate = repo.pricesGate = Completer<void>();
      unawaited(feed.refresh());
      await pumpEventQueue();
      feed.pause();
      await pumpEventQueue();
      expect(repo.priceCancelled.single, isTrue);
      repo.prices = {...repo.prices, 'BTCUSDT': 1};
      gate.complete();
      await pumpEventQueue();
      expect(feed.prices['BTCUSDT'], 50000, reason: 'stale fetch discarded');
      expect(feed.status, isNull);

      repo.pricesGate = null;
      repo.prices = {...repo.prices, 'BTCUSDT': 62000};
      feed.resume();
      await pumpEventQueue();
      expect(repo.priceWatchArgs, hasLength(2));
      expect(repo.priceWatchArgs.last, {'BTCUSDT'});
      expect(feed.prices['BTCUSDT'], 62000);
    });

    test('setSymbols while paused does not subscribe until resume()', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      feed.pause();
      feed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await pumpEventQueue();
      expect(repo.priceWatchArgs, hasLength(1));
      feed.resume();
      await pumpEventQueue();
      expect(repo.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT'});
    });
  });

  // 018: one fake per market; listing keys in, source symbols to the
  // repositories.
  group('PriceFeed per market', () {
    const bybitBtc = 'bybit-perpetual:BTCUSDT';
    const bybitEth = 'bybit-perpetual:ETHUSDT';
    late FakeRepository binance;
    late FakeRepository bybit;
    late FakeRepository hyperliquid;
    late PriceFeed multi;

    setUp(() {
      binance = FakeRepository()..enableLive();
      bybit = FakeRepository()
        ..enableLive()
        ..prices = {'BTCUSDT': 50100, 'ETHUSDT': 2510};
      hyperliquid = FakeRepository()..enableLive();
      multi = PriceFeed(
        hub: MarketHub({
          Market.binanceSpot: binance,
          Market.bybitPerpetual: bybit,
          Market.hyperliquidPerpetual: hyperliquid,
        }),
      );
    });

    tearDown(() => multi.dispose());

    test(
        'the same source symbol on two markets keeps its own price and '
        'change', () async {
      bybit.dayOpens = {
        'BTCUSDT': DayOpen(open: 50100 / 1.1, start: FakeRepository.todayUtc()),
      };
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      expect(binance.priceWatchArgs.single, {'BTCUSDT'});
      expect(bybit.priceWatchArgs.single, {'BTCUSDT'});
      expect(multi.prices, {'BTCUSDT': 50000, bybitBtc: 50100});
      expect(multi.changes['BTCUSDT'], closeTo(2, 1e-9));
      expect(multi.changes[bybitBtc], closeTo(10, 1e-9));
      expect(multi.dayOpens[bybitBtc]!.open, closeTo(50100 / 1.1, 1e-9));

      bybit.pushPrice('BTCUSDT', 51000);
      await pumpEventQueue();
      expect(multi.prices[bybitBtc], 51000);
      expect(multi.prices['BTCUSDT'], 50000);
    });

    test('a source symbol not asked for is dropped', () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      expect(multi.prices.keys, unorderedEquals(['BTCUSDT', bybitBtc]));
      bybit.pushPrice('ETHUSDT', 1);
      await pumpEventQueue();
      expect(multi.prices, isNot(contains(bybitEth)));
      expect(multi.prices, isNot(contains('ETHUSDT')));
      expect(multi.changes.keys, unorderedEquals(['BTCUSDT', bybitBtc]));
    });

    test('one fetch, one stream and one day-open loop per market in use',
        () async {
      multi.setSymbols({'BTCUSDT', 'ETHUSDT', bybitBtc, bybitEth});
      await pumpEventQueue();
      for (final fake in [binance, bybit]) {
        expect(fake.priceFetches, 1);
        expect(fake.priceWatchArgs.single, {'BTCUSDT', 'ETHUSDT'});
        expect(fake.dayOpenFetchArgs.single, {'BTCUSDT', 'ETHUSDT'});
      }
      expect(hyperliquid.calls, isEmpty, reason: 'market not in use');
    });

    test('a change of one market leaves the other alone', () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      multi.setSymbols({'BTCUSDT', bybitBtc, bybitEth});
      await pumpEventQueue();
      expect(binance.priceWatchArgs, hasLength(1));
      expect(binance.priceCancelled.single, isFalse);
      expect(binance.priceFetches, 1);
      expect(bybit.priceWatchArgs.last, {'BTCUSDT', 'ETHUSDT'});
    });

    test('a market leaving the set is unsubscribed and its rows dropped',
        () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      multi.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      expect(bybit.priceCancelled.single, isTrue);
      expect(multi.prices.keys, ['BTCUSDT']);
      expect(multi.dayOpens.keys, ['BTCUSDT']);
    });

    test('status is the worst of the markets in use', () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      binance.pushPriceStatus(LiveStatus.live);
      bybit.pushPriceStatus(LiveStatus.reconnecting);
      await pumpEventQueue();
      expect(multi.status, LiveStatus.reconnecting);
      bybit.pushPriceStatus(LiveStatus.live);
      await pumpEventQueue();
      expect(multi.status, LiveStatus.live);
    });

    test('refresh() fetches every market in use', () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      await multi.refresh();
      expect(binance.priceFetches, 2);
      expect(bybit.priceFetches, 2);
    });

    test(
        'a failing fetch of one market sets only its error; the other keeps '
        'its prices, changes and updates', () async {
      const offline = MarketDataException.network('offline');
      bybit.pricesError = offline;
      multi.setSymbols({'BTCUSDT', 'ETHUSDT', bybitBtc});
      await pumpEventQueue();
      expect(multi.errorOf(Market.bybitPerpetual), offline);
      expect(multi.errorOf(Market.binanceSpot), isNull);
      expect(multi.errorOf(Market.hyperliquidPerpetual), isNull,
          reason: 'not in use');
      expect(multi.error, offline);
      expect(multi.prices.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      expect(multi.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));

      // SC-003: each update of the working market is visible after one pump,
      // as without the failure.
      for (final price in [51000.0, 51001.0, 51002.0]) {
        binance.pushPrice('BTCUSDT', price);
        await pumpEventQueue();
        expect(multi.prices['BTCUSDT'], price);
      }

      bybit.pricesError = null;
      await multi.refresh();
      expect(multi.errorOf(Market.bybitPerpetual), isNull);
      expect(multi.error, isNull);
      expect(multi.prices[bybitBtc], 50100);
    });

    test(
        'a reconnecting market sets only its status; the other keeps '
        'updating', () async {
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      binance.pushPriceStatus(LiveStatus.live);
      bybit.pushPriceStatus(LiveStatus.reconnecting);
      await pumpEventQueue();
      expect(multi.statusOf(Market.bybitPerpetual), LiveStatus.reconnecting);
      expect(multi.statusOf(Market.binanceSpot), LiveStatus.live);
      expect(multi.statusOf(Market.hyperliquidPerpetual), isNull);

      for (final price in [51000.0, 51001.0]) {
        binance.pushPrice('BTCUSDT', price);
        await pumpEventQueue();
        expect(multi.prices['BTCUSDT'], price);
      }
      expect(multi.prices[bybitBtc], 50100, reason: 'its last price is kept');

      bybit.pushPriceStatus(LiveStatus.live);
      await pumpEventQueue();
      expect(multi.statusOf(Market.bybitPerpetual), LiveStatus.live);
      multi.pause();
      expect(multi.statusOf(Market.binanceSpot), isNull);
    });

    test('one rejected symbol leaves the rest of its market priced', () async {
      // The source answers without ETHUSDT (unknown there).
      bybit.prices = {'BTCUSDT': 50100};
      multi.setSymbols({'BTCUSDT', bybitBtc, bybitEth});
      await pumpEventQueue();
      expect(multi.errorOf(Market.bybitPerpetual), isNull);
      expect(multi.prices[bybitBtc], 50100);
      expect(multi.prices, isNot(contains(bybitEth)));
      expect(multi.changes, contains(bybitBtc));
      bybit.pushPrice('BTCUSDT', 50200);
      await pumpEventQueue();
      expect(multi.prices[bybitBtc], 50200);
    });

    test(
        'refreshMarket() fetches only that market and clears its error; a '
        'market not in use does nothing', () async {
      bybit.pricesError = const MarketDataException.network('offline');
      multi.setSymbols({'BTCUSDT', bybitBtc});
      await pumpEventQueue();
      expect(multi.errorOf(Market.bybitPerpetual), isNotNull);

      bybit.pricesError = null;
      await multi.refreshMarket(Market.bybitPerpetual);
      expect(bybit.priceFetches, 2);
      expect(binance.priceFetches, 1);
      expect(multi.errorOf(Market.bybitPerpetual), isNull);
      expect(multi.prices[bybitBtc], 50100);
      expect(binance.priceWatchArgs, hasLength(1),
          reason: 'the subscriptions are kept');
      expect(bybit.priceWatchArgs, hasLength(1));

      await multi.refreshMarket(Market.hyperliquidPerpetual);
      expect(hyperliquid.calls, isEmpty);
    });
  });

  // Timers (retries, midnight) run on the fake clock of testWidgets; the
  // feed's clock is moved in step with it.
  group('day opens', () {
    final nov24 = DateTime.utc(2026, 11, 24);
    final nov25 = DateTime.utc(2026, 11, 25);
    late DateTime clock;
    late FakeRepository fake;
    late PriceFeed dayFeed;

    int dayOpenFetches() =>
        fake.calls.where((c) => c == 'fetchDayOpens').length;

    /// Moves both clocks by [d] and runs the timers due meanwhile.
    Future<void> advance(WidgetTester tester, Duration d) async {
      clock = clock.add(d);
      await tester.pump(d);
    }

    Future<void> start(
      WidgetTester tester,
      Set<String> symbols, {
      int failures = 0,
    }) async {
      fake = FakeRepository()
        ..enableLive()
        ..dayOpensFailures = failures
        ..dayOpens = {
          'BTCUSDT': DayOpen(open: 40000, start: nov24),
          'ETHUSDT': DayOpen(open: 2000, start: nov24),
        };
      dayFeed = PriceFeed(hub: binanceHub(fake), now: () => clock);
      addTearDown(dayFeed.dispose);
      dayFeed.setSymbols(symbols);
      await tester.pump();
    }

    testWidgets('fetched after the prices, also when the prices failed',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT', 'ETHUSDT'});
      expect(
          fake.calls.take(3), ['watchPrices', 'fetchPrices', 'fetchDayOpens']);
      expect(fake.dayOpenFetchArgs.single, {'BTCUSDT', 'ETHUSDT'});
      expect(dayFeed.dayOpens['BTCUSDT']!.open, 40000);
      expect(dayFeed.changes['BTCUSDT'], closeTo(25, 1e-9));
      expect(dayFeed.changes['ETHUSDT'], closeTo(25, 1e-9));

      fake
        ..pricesError = const MarketDataException.network('offline')
        ..dayOpens = {
          ...fake.dayOpens!,
          'SOLUSDT': DayOpen(open: 100, start: nov24),
        };
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT', 'SOLUSDT'});
      await tester.pump();
      expect(dayOpenFetches(), 2);
      expect(dayFeed.dayOpens['SOLUSDT']!.open, 100);
      expect(dayFeed.error, isNotNull);
    });

    testWidgets('a live price changes the change', (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      fake.pushPrice('BTCUSDT', 44000);
      await tester.pump();
      expect(dayFeed.changes['BTCUSDT'], closeTo(10, 1e-9));
    });

    testWidgets(
        'today\'s opens are kept: a new set asks only for the new rows, a '
        'refresh for none', (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await tester.pump();
      expect(fake.dayOpenFetchArgs.last, {'ETHUSDT'});
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));

      await dayFeed.refresh();
      await tester.pump();
      expect(dayOpenFetches(), 2, reason: 'nothing missing');
    });

    testWidgets('a failure is retried after 2, 4 and 8 s, keeping the values',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      final before = dayFeed.changes['BTCUSDT'];
      fake.dayOpensFailures = 2;
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await tester.pump();
      expect(dayOpenFetches(), 2);
      expect(dayFeed.changes['BTCUSDT'], before, reason: 'kept while retrying');

      await advance(tester, const Duration(milliseconds: 1999));
      expect(dayOpenFetches(), 2);
      await advance(tester, const Duration(milliseconds: 1));
      expect(dayOpenFetches(), 3, reason: 'retry 1 after 2 s, fails');
      await advance(tester, const Duration(seconds: 4));
      expect(dayOpenFetches(), 4, reason: 'retry 2 after 4 s, succeeds');
      await advance(tester, const Duration(seconds: 8));
      expect(dayOpenFetches(), 4, reason: 'no retry after a success');
      expect(dayFeed.changes['BTCUSDT'], before);
      expect(dayFeed.changes, contains('ETHUSDT'));
      expect(dayFeed.error, isNull, reason: 'day opens never set error');
    });

    testWidgets(
        'rows missing after a successful answer are retried after 2, 4 and '
        '8 s, asking only for them', (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      fake.dayOpens = {'BTCUSDT': DayOpen(open: 40000, start: nov24)};
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await tester.pump();
      expect(fake.dayOpenFetchArgs.last, {'ETHUSDT'});
      expect(dayFeed.changes.keys, ['BTCUSDT']);

      await advance(tester, const Duration(seconds: 2));
      expect(dayOpenFetches(), 3);
      expect(fake.dayOpenFetchArgs.last, {'ETHUSDT'});
      fake.dayOpens = {
        ...fake.dayOpens!,
        'ETHUSDT': DayOpen(open: 2000, start: nov24),
      };
      await advance(tester, const Duration(seconds: 4));
      expect(dayOpenFetches(), 4);
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      await advance(tester, const Duration(seconds: 8));
      expect(dayOpenFetches(), 4, reason: 'nothing missing any more');
    });

    testWidgets('after three failed retries only today\'s opens stay',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 23, 59, 50);
      await start(tester, {'BTCUSDT', 'ETHUSDT'});
      // At midnight only ETHUSDT has the next day's open; BTCUSDT's row is
      // asked again and fails three times.
      fake.dayOpens = {'ETHUSDT': DayOpen(open: 2000, start: nov25)};

      // The midnight timer fires at 00:00:01 UTC and asks every row.
      await advance(tester, const Duration(seconds: 11));
      expect(dayOpenFetches(), 2);
      expect(fake.dayOpenFetchArgs.last, {'BTCUSDT', 'ETHUSDT'});
      fake.dayOpensFailures = 3;
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      await advance(tester, const Duration(seconds: 2));
      await advance(tester, const Duration(seconds: 4));
      expect(fake.dayOpenFetchArgs.last, {'BTCUSDT'});
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']),
          reason: 'still retrying');
      await advance(tester, const Duration(seconds: 8));
      expect(dayOpenFetches(), 5, reason: 'midnight and three retries');
      expect(dayFeed.changes.keys, ['ETHUSDT']);

      // Still armed: the next midnight asks every row again without a
      // refresh; the rows still without today's open are retried three
      // times.
      await advance(tester, const Duration(days: 1));
      expect(dayOpenFetches(), 9);
    });

    testWidgets('the midnight timer refetches at 00:00:01 UTC', (tester) async {
      clock = DateTime.utc(2026, 11, 24, 23, 59, 50);
      await start(tester, {'BTCUSDT'});
      fake.dayOpens = {'BTCUSDT': DayOpen(open: 50000, start: nov25)};
      await advance(tester, const Duration(seconds: 10));
      expect(dayOpenFetches(), 1);
      await advance(tester, const Duration(seconds: 1));
      expect(dayOpenFetches(), 2);
      expect(dayFeed.dayOpens['BTCUSDT']!.start, nov25);
      expect(dayFeed.changes['BTCUSDT'], closeTo(0, 1e-9));
    });

    testWidgets('pause() cancels the timers; resume() fetches again',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 23, 59, 50);
      await start(tester, {'BTCUSDT'}, failures: 1);
      expect(dayOpenFetches(), 1);
      dayFeed.pause();
      await advance(tester, const Duration(seconds: 30));
      expect(dayOpenFetches(), 1,
          reason: 'no retry and no midnight while paused');
      dayFeed.resume();
      await tester.pump();
      expect(dayOpenFetches(), 2);
    });

    testWidgets('a refresh during retries starts again with three retries',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      fake.dayOpensFailures = 100;
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await tester.pump();
      // t = 0: first failure; retries at t = 2 and t = 6; the old retry 3
      // would be due at t = 14.
      await advance(tester, const Duration(seconds: 2));
      await advance(tester, const Duration(seconds: 4));
      expect(dayOpenFetches(), 4);
      // t = 6: a refresh fails again; new retries at t = 8, 12 and 20.
      await dayFeed.refresh();
      await tester.pump();
      expect(dayOpenFetches(), 5);
      await advance(tester, const Duration(seconds: 7));
      expect(dayOpenFetches(), 7, reason: 'new retries 1 and 2 (t = 13)');
      await advance(tester, const Duration(seconds: 2));
      expect(dayOpenFetches(), 7, reason: 'the old retry 3 was cancelled');
      await advance(tester, const Duration(seconds: 5));
      expect(dayOpenFetches(), 8, reason: 'new retry 3 (t = 20)');
      await advance(tester, const Duration(seconds: 60));
      expect(dayOpenFetches(), 8);
      expect(dayFeed.changes.keys, ['BTCUSDT'],
          reason: "given up, but today's open is kept");
      fake.dayOpensFailures = 0;
    });
  });
}
