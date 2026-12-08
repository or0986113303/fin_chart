import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/stablecoin.dart';
import 'package:fin_chart/state/stablecoin_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

/// The app-wide stablecoin feed (024 contract F1-F5, research D4).
void main() {
  // 10:00 UTC on 2026-12-07: yesterday is 2026-12-06.
  late DateTime now;
  late FakeOnChainRepository repo;
  late StablecoinFeed feed;

  /// Ten days of both coins up to and including [last].
  StablecoinSeries upTo(DateTime last) =>
      stablecoinSeriesOf(last.subtract(const Duration(days: 9)), 10);

  setUp(() {
    now = DateTime.utc(2026, 12, 7, 10);
    repo = FakeOnChainRepository(
      stablecoinSeries: upTo(DateTime.utc(2026, 12, 6)),
    );
    feed = StablecoinFeed(repository: repo, now: () => now);
  });

  tearDown(() => feed.dispose());

  test('F1: ensure loads once, shares a load in flight and notifies', () async {
    var notified = 0;
    feed.addListener(() => notified++);
    expect(feed.state, isA<StablecoinLoading>());
    await Future.wait([feed.ensure(), feed.ensure()]);
    expect(repo.stablecoinRequests, 1);
    expect(notified, greaterThan(0));
    final ready = feed.state as StablecoinReady;
    expect(ready.series[Stablecoin.usdt], hasLength(10));
    expect(ready.series[Stablecoin.usdc]!.keys.last, DateTime.utc(2026, 12, 6));
  });

  test('F1: loading while the first load runs', () async {
    repo.stablecoinGate = Completer<void>();
    final load = feed.ensure();
    expect(feed.state, isA<StablecoinLoading>());
    repo.stablecoinGate!.complete();
    await load;
    expect(feed.state, isA<StablecoinReady>());
  });

  test('F2: no request while every coin has yesterday', () async {
    await feed.ensure();
    now = now.add(const Duration(hours: 13));
    await feed.ensure();
    expect(repo.stablecoinRequests, 1);
  });

  test('F3: a coin without yesterday is asked again only hourly', () async {
    repo.stablecoinSeries = {
      ...upTo(DateTime.utc(2026, 12, 6)),
      Stablecoin.usdc: upTo(DateTime.utc(2026, 12, 5))[Stablecoin.usdc]!,
    };
    await feed.ensure();
    expect(repo.stablecoinRequests, 1);
    now = now.add(const Duration(minutes: 59));
    await feed.ensure();
    expect(repo.stablecoinRequests, 1);
    now = now.add(const Duration(minutes: 2));
    await feed.ensure();
    expect(repo.stablecoinRequests, 2);
  });

  test('F3: a coin without any day counts as missing yesterday', () async {
    repo.stablecoinSeries = {
      Stablecoin.usdt: upTo(DateTime.utc(2026, 12, 6))[Stablecoin.usdt]!,
      Stablecoin.usdc: const {},
    };
    await feed.ensure();
    now = now.add(const Duration(hours: 2));
    await feed.ensure();
    expect(repo.stablecoinRequests, 2);
  });

  test('F4: a failure without a series is failed; with one it stays ready',
      () async {
    repo.stablecoinError = MarketDataException.network('down');
    await feed.ensure();
    expect(feed.state, isA<StablecoinFailed>());
    expect((feed.state as StablecoinFailed).error, isA<MarketDataException>());

    repo.stablecoinError = null;
    await feed.retry();
    expect(feed.state, isA<StablecoinReady>());

    repo.stablecoinError = MarketDataException.network('down again');
    await feed.retry();
    expect(feed.state, isA<StablecoinReady>());
  });

  test('F4: a reload after a failure shows loading, not the old failure',
      () async {
    repo.stablecoinError = MarketDataException.network('down');
    await feed.ensure();
    repo
      ..stablecoinError = null
      ..stablecoinGate = Completer<void>();
    final load = feed.retry();
    expect(feed.state, isA<StablecoinLoading>());
    repo.stablecoinGate!.complete();
    await load;
    expect(feed.state, isA<StablecoinReady>());
  });

  test('F5: retry loads at once and shares a load in flight', () async {
    await feed.ensure();
    repo.stablecoinGate = Completer<void>();
    final a = feed.retry();
    final b = feed.retry();
    final c = feed.ensure();
    repo.stablecoinGate!.complete();
    await Future.wait([a, b, c]);
    expect(repo.stablecoinRequests, 2);
  });

  test('F5: without a repository nothing is requested and it stays loading',
      () async {
    final empty = StablecoinFeed(now: () => now);
    await empty.ensure();
    await empty.retry();
    expect(empty.state, isA<StablecoinLoading>());
    empty.dispose();
  });

  test('no notification after dispose', () async {
    repo.stablecoinGate = Completer<void>();
    final other = StablecoinFeed(repository: repo, now: () => now);
    var notified = 0;
    other.addListener(() => notified++);
    final load = other.ensure();
    final before = notified;
    other.dispose();
    repo.stablecoinGate!.complete();
    await load;
    expect(notified, before);
  });
}
