import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/state/holders_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_holder_supply_repository.dart';

/// The app-wide holder feed (029 data-model.md "HoldersFeed"), memory only
/// (US1, T014).
void main() {
  const btcTime = (HolderCoin.btc, HolderForm.holdingTime);
  const btcAmount = (HolderCoin.btc, HolderForm.holdingAmount);
  const ethTime = (HolderCoin.eth, HolderForm.holdingTime);

  late DateTime now;
  late FakeHolderSupplyRepository repo;
  late HoldersFeed feed;

  setUp(() {
    now = DateTime.utc(2026, 12, 10, 9);
    final last = DateTime.utc(2026, 12, 9);
    repo = FakeHolderSupplyRepository(days: {
      btcTime: FakeHolderSupplyRepository.daysOf(HolderForm.holdingTime, last),
      btcAmount:
          FakeHolderSupplyRepository.daysOf(HolderForm.holdingAmount, last),
      ethTime: FakeHolderSupplyRepository.daysOf(
          HolderForm.holdingTime, DateTime.utc(2026, 12, 2)),
    });
    feed = HoldersFeed(repository: repo, now: () => now);
  });

  tearDown(() => feed.dispose());

  test('ensure loads a series once, shares a load in flight and notifies',
      () async {
    var notified = 0;
    feed.addListener(() => notified++);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
        isA<HoldersLoading>());
    await Future.wait([
      feed.ensure(HolderCoin.btc, HolderForm.holdingTime),
      feed.ensure(HolderCoin.btc, HolderForm.holdingTime),
    ]);
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    expect(repo.requestsOf(HolderCoin.btc, HolderForm.holdingTime), 1);
    expect(repo.requests.single.from, isNull);
    expect(notified, greaterThan(0));
    final ready =
        feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
    expect(ready.series.coin, HolderCoin.btc);
    expect(ready.series.form, HolderForm.holdingTime);
    expect(ready.series.days, hasLength(400));
    expect(ready.series.latest!.day, DateTime.utc(2026, 12, 9));
  });

  test('loading while the first load runs', () async {
    repo.gates[ethTime] = Completer<void>();
    final load = feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
    expect(feed.stateOf(HolderCoin.eth, HolderForm.holdingTime),
        isA<HoldersLoading>());
    repo.gates[ethTime]!.complete();
    await load;
    expect(feed.stateOf(HolderCoin.eth, HolderForm.holdingTime),
        isA<HoldersReady>());
  });

  test('each coin and form is a series of its own', () async {
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingAmount),
        isA<HoldersLoading>());
    expect(feed.stateOf(HolderCoin.eth, HolderForm.holdingTime),
        isA<HoldersLoading>());
    await feed.ensure(HolderCoin.btc, HolderForm.holdingAmount);
    final amount =
        feed.stateOf(HolderCoin.btc, HolderForm.holdingAmount) as HoldersReady;
    expect(amount.series.days.first.values, hasLength(5));
    expect(repo.requests.map((r) => (r.coin, r.form)), [btcTime, btcAmount]);
  });

  test('a form the coin lacks is never asked for', () async {
    await feed.ensure(HolderCoin.eth, HolderForm.holdingAmount);
    await feed.retry(HolderCoin.eth, HolderForm.holdingAmount);
    expect(repo.requests, isEmpty);
  });

  test('a failure is failed; ensure asks again only after an hour', () async {
    repo.errors[btcTime] = const MarketDataException.status(429, 'quota');
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    final failed =
        feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersFailed;
    expect((failed.error as MarketDataException).statusCode, 429);
    now = now.add(const Duration(minutes: 59));
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    expect(repo.requestsOf(HolderCoin.btc, HolderForm.holdingTime), 1);
    now = now.add(const Duration(minutes: 2));
    repo.errors.remove(btcTime);
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    expect(repo.requestsOf(HolderCoin.btc, HolderForm.holdingTime), 2);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
        isA<HoldersReady>());
  });

  test('retry loads at once and is loading while it runs', () async {
    repo.errors[btcTime] = const MarketDataException.network('offline');
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
        isA<HoldersFailed>());
    repo.errors.remove(btcTime);
    repo.gates[btcTime] = Completer<void>();
    final retry = feed.retry(HolderCoin.btc, HolderForm.holdingTime);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
        isA<HoldersLoading>());
    expect(feed.retry(HolderCoin.btc, HolderForm.holdingTime), same(retry));
    repo.gates[btcTime]!.complete();
    await retry;
    expect(repo.requestsOf(HolderCoin.btc, HolderForm.holdingTime), 2);
    expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
        isA<HoldersReady>());
  });

  test('a failed retry keeps a series already there', () async {
    await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    repo.errors[btcTime] = const MarketDataException.network('offline');
    await feed.retry(HolderCoin.btc, HolderForm.holdingTime);
    final ready =
        feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
    expect(ready.series.days, hasLength(400));
  });

  test('no repository: every series failed, nothing requested', () async {
    final none = HoldersFeed(now: () => now);
    addTearDown(none.dispose);
    await none.ensure(HolderCoin.btc, HolderForm.holdingTime);
    await none.retry(HolderCoin.btc, HolderForm.holdingTime);
    final state = none.stateOf(HolderCoin.btc, HolderForm.holdingTime);
    expect(state, isA<HoldersFailed>());
    expect((state as HoldersFailed).error, same(HoldersFeed.noSource));
  });

  test('a load ending after dispose does not notify', () async {
    repo.gates[btcTime] = Completer<void>();
    final load = feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
    feed.dispose();
    repo.gates[btcTime]!.complete();
    await load;
    // Disposed: a second dispose in tearDown would throw, so start afresh.
    feed = HoldersFeed(repository: repo, now: () => now);
  });
}
