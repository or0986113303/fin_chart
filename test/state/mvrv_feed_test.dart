import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/state/mvrv_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

void main() {
  // 10:00 UTC on 2026-11-26: yesterday is 2026-11-25.
  late DateTime now;
  late FakeOnChainRepository repo;
  late MvrvFeed feed;

  /// Days of btc up to and including [last] (UTC midnight).
  void btcUpTo(DateTime last) {
    final first = last.subtract(const Duration(days: 9));
    repo.days['btc'] = mvrvDays(first, 10);
  }

  setUp(() {
    now = DateTime.utc(2026, 11, 26, 10);
    repo = FakeOnChainRepository();
    btcUpTo(DateTime.utc(2026, 11, 25));
    feed = MvrvFeed(repository: repo, now: () => now);
  });

  tearDown(() => feed.dispose());

  group('loading values', () {
    test('ensure loads once, shares a load in flight and notifies', () async {
      var notified = 0;
      feed.addListener(() => notified++);
      expect(feed.stateOf('btc'), isA<MvrvLoading>());
      final a = feed.ensure('btc');
      final b = feed.ensure('btc');
      await Future.wait([a, b]);
      expect(repo.dayRequests('btc'), 1);
      expect(notified, greaterThan(0));
      final state = feed.stateOf('btc') as MvrvReady;
      // Ten days, the first has no deviation.
      expect(state.z, hasLength(9));
      expect(state.z.keys.last, DateTime.utc(2026, 11, 25));
    });

    test('a series with yesterday is not loaded again that day', () async {
      await feed.ensure('btc');
      now = now.add(const Duration(hours: 5));
      await feed.ensure('btc');
      expect(repo.dayRequests('btc'), 1);
    });

    test('while yesterday is missing it is loaded again at most hourly',
        () async {
      btcUpTo(DateTime.utc(2026, 11, 24));
      await feed.ensure('btc');
      now = now.add(const Duration(minutes: 30));
      await feed.ensure('btc');
      expect(repo.dayRequests('btc'), 1);
      now = now.add(const Duration(minutes: 31));
      btcUpTo(DateTime.utc(2026, 11, 25));
      await feed.ensure('btc');
      expect(repo.dayRequests('btc'), 2);
      expect((feed.stateOf('btc') as MvrvReady).z.keys.last,
          DateTime.utc(2026, 11, 25));
    });

    test('retry loads at once', () async {
      await feed.ensure('btc');
      await feed.retry('btc');
      expect(repo.dayRequests('btc'), 2);
    });

    test('a failure without a series is failed; with one keeps it', () async {
      repo.daysError = const MarketDataException.network('down');
      await feed.ensure('btc');
      expect(feed.stateOf('btc'), isA<MvrvFailed>());
      expect((feed.stateOf('btc') as MvrvFailed).error,
          isA<MarketDataException>());

      repo.daysError = null;
      btcUpTo(DateTime.utc(2026, 11, 24));
      await feed.retry('btc');
      final before = (feed.stateOf('btc') as MvrvReady).z;

      repo.daysError = const MarketDataException.network('down');
      await feed.retry('btc');
      expect((feed.stateOf('btc') as MvrvReady).z, before);
    });

    test('while a retry runs a failed asset shows loading', () async {
      repo.daysError = const MarketDataException.network('down');
      await feed.ensure('btc');
      repo
        ..daysError = null
        ..daysGate = Completer<void>();
      final retry = feed.retry('btc');
      expect(feed.stateOf('btc'), isA<MvrvLoading>());
      repo.daysGate!.complete();
      await retry;
      expect(feed.stateOf('btc'), isA<MvrvReady>());
    });

    test('results after dispose are dropped', () async {
      final other = MvrvFeed(repository: repo, now: () => now);
      repo.daysGate = Completer<void>();
      final load = other.ensure('btc');
      other.dispose();
      repo.daysGate!.complete();
      await load;
      expect(repo.dayRequests('btc'), 1);
    });
  });

  group('support', () {
    test('unknown until the catalog is loaded, then by base asset', () async {
      expect(feed.support('BTCUSDT'), MvrvSupport.unknown);
      await feed.ensureCatalog();
      await feed.ensureCatalog();
      expect(repo.assetRequests, 1);
      expect(feed.support('BTCUSDT'), MvrvSupport.supported);
      expect(feed.support('ETHBTC'), MvrvSupport.supported);
      expect(feed.support('SOLUSDT'), MvrvSupport.unsupported);
      expect(feed.support('USDT'), MvrvSupport.unsupported);
    });

    test('follows the base coin of a listing of any market (018)', () async {
      expect(mvrvAssetOf('BTCUSDT'), 'btc');
      expect(mvrvAssetOf('bybit-perpetual:BTCUSDT'), 'btc');
      expect(mvrvAssetOf('coinbase-spot:BTC-USD'), 'btc');
      expect(mvrvAssetOf('hyperliquid-perpetual:BTC'), 'btc');
      expect(mvrvAssetOf('hyperliquid-spot:HYPE/USDC'), 'hype');
      expect(mvrvAssetOf('bybit-spot:ETHUSDT'), 'eth');
      expect(mvrvAssetOf('USDT'), isNull);
      expect(mvrvAssetOf('nope:BTC'), isNull);

      await feed.ensureCatalog();
      expect(feed.support('bybit-perpetual:BTCUSDT'), MvrvSupport.supported);
      expect(feed.support('coinbase-spot:ETH-USD'), MvrvSupport.supported);
      expect(
          feed.support('hyperliquid-perpetual:kPEPE'), MvrvSupport.unsupported);

      // The same coin on three markets shares one load.
      await Future.wait([
        feed.ensure(mvrvAssetOf('BTCUSDT')!),
        feed.ensure(mvrvAssetOf('bybit-perpetual:BTCUSDT')!),
        feed.ensure(mvrvAssetOf('coinbase-spot:BTC-USD')!),
      ]);
      expect(repo.dayRequests('btc'), 1);
    });

    test('nothing is supported without a repository', () async {
      final none = MvrvFeed(now: () => now);
      addTearDown(none.dispose);
      await none.ensureCatalog();
      await none.ensure('btc');
      expect(none.support('BTCUSDT'), MvrvSupport.unsupported);
    });

    test('a failed catalog stays unknown and is tried again after an hour',
        () async {
      repo.assetsError = const MarketDataException.network('down');
      await feed.ensureCatalog();
      expect(feed.support('BTCUSDT'), MvrvSupport.unknown);
      now = now.add(const Duration(minutes: 59));
      await feed.ensureCatalog();
      expect(repo.assetRequests, 1);
      now = now.add(const Duration(minutes: 2));
      repo.assetsError = null;
      await feed.ensureCatalog();
      expect(repo.assetRequests, 2);
      expect(feed.support('BTCUSDT'), MvrvSupport.supported);
    });

    test('a retry also retries a failed catalog at once', () async {
      repo.assetsError = const MarketDataException.network('down');
      await feed.ensureCatalog();
      repo.assetsError = null;
      await feed.retry('btc');
      expect(repo.assetRequests, 2);
      expect(feed.support('BTCUSDT'), MvrvSupport.supported);
    });
  });
}
