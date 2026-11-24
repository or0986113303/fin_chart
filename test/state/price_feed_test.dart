import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/day_open.dart';
import 'package:fin_chart/state/price_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repository.dart';

void main() {
  late FakeRepository repo;
  late PriceFeed feed;
  late int notifications;

  setUp(() {
    repo = FakeRepository()..enableLive();
    feed = PriceFeed(repository: repo);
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

    test('an empty set subscribes to nothing but still fetches', () async {
      feed.setSymbols({});
      await pumpEventQueue();
      expect(repo.priceWatchArgs, isEmpty);
      expect(repo.priceFetches, 1);
      expect(feed.prices, isNotEmpty);
      expect(feed.status, isNull);
    });

    test('a price of a symbol outside the set is ignored', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      repo.pushPrice('ETHUSDT', 1);
      await pumpEventQueue();
      expect(feed.prices['ETHUSDT'], 2500);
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

    test('prices keep the symbols outside the watchlist', () async {
      feed.setSymbols({'BTCUSDT'});
      await pumpEventQueue();
      expect(feed.prices.keys, containsAll(['BTCUSDT', 'ETHUSDT', 'SOLUSDT']));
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

    Future<void> start(WidgetTester tester, Set<String> symbols) async {
      fake = FakeRepository()
        ..enableLive()
        ..dayOpens = {
          'BTCUSDT': DayOpen(open: 40000, start: nov24),
          'ETHUSDT': DayOpen(open: 2000, start: nov24),
        };
      dayFeed = PriceFeed(repository: fake, now: () => clock);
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

      fake.pricesError = const MarketDataException.network('offline');
      await dayFeed.refresh();
      await tester.pump();
      expect(dayOpenFetches(), 2);
      expect(dayFeed.error, isNotNull);
    });

    testWidgets('a live price changes the change', (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      fake.pushPrice('BTCUSDT', 44000);
      await tester.pump();
      expect(dayFeed.changes['BTCUSDT'], closeTo(10, 1e-9));
    });

    testWidgets('a new symbol set fetches the day opens of the new set',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      dayFeed.setSymbols({'BTCUSDT', 'ETHUSDT'});
      await tester.pump();
      expect(fake.dayOpenFetchArgs.last, {'BTCUSDT', 'ETHUSDT'});
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
    });

    testWidgets('a failure is retried after 2, 4 and 8 s, keeping the values',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      final before = dayFeed.changes['BTCUSDT'];
      fake.dayOpensFailures = 2;
      await dayFeed.refresh();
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
      expect(dayFeed.error, isNull, reason: 'day opens never set error');
    });

    testWidgets('after three failed retries only today\'s opens stay',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 23, 59, 50);
      await start(tester, {'BTCUSDT', 'ETHUSDT'});
      // ETHUSDT's open is already the next day's (as if fetched just now).
      fake.dayOpens = {
        'BTCUSDT': DayOpen(open: 40000, start: nov24),
        'ETHUSDT': DayOpen(open: 2000, start: nov25),
      };
      await dayFeed.refresh();
      await tester.pump();
      fake.dayOpensFailures = 4;

      // The midnight timer fires at 00:00:01 UTC and fails.
      await advance(tester, const Duration(seconds: 11));
      expect(dayOpenFetches(), 3);
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      await advance(tester, const Duration(seconds: 2));
      await advance(tester, const Duration(seconds: 4));
      expect(dayFeed.changes.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']),
          reason: 'still retrying');
      await advance(tester, const Duration(seconds: 8));
      expect(dayOpenFetches(), 6, reason: 'first try and three retries');
      expect(dayFeed.changes.keys, ['ETHUSDT']);

      // Still armed: the next midnight fetches again without a refresh.
      await advance(tester, const Duration(days: 1));
      expect(dayOpenFetches(), 7);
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
      await start(tester, {'BTCUSDT'});
      fake.dayOpensFailures = 1;
      await dayFeed.refresh();
      await tester.pump();
      expect(dayOpenFetches(), 2);
      dayFeed.pause();
      await advance(tester, const Duration(seconds: 30));
      expect(dayOpenFetches(), 2,
          reason: 'no retry and no midnight while paused');
      dayFeed.resume();
      await tester.pump();
      expect(dayOpenFetches(), 3);
    });

    testWidgets('a refresh during retries starts again with three retries',
        (tester) async {
      clock = DateTime.utc(2026, 11, 24, 12);
      await start(tester, {'BTCUSDT'});
      fake.dayOpensFailures = 100;
      await dayFeed.refresh();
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
