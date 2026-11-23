import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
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
}
