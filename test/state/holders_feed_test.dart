import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/state/holders_feed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_holder_supply_repository.dart';

/// The app-wide holder feed (029 data-model.md "HoldersFeed"): loads (US1,
/// T014), stored days, the refresh rule and the request budget (US4, T033).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const btcTime = (HolderCoin.btc, HolderForm.holdingTime);
  const btcAmount = (HolderCoin.btc, HolderForm.holdingAmount);
  const ethTime = (HolderCoin.eth, HolderForm.holdingTime);

  late DateTime now;
  late FakeHolderSupplyRepository repo;
  late SettingsStore store;
  late HoldersFeed feed;

  HoldersFeed newFeed() =>
      HoldersFeed(repository: repo, store: store, now: () => now);

  HolderSeries seriesOf(HolderCoin coin, HolderForm form, DateTime last,
          {int count = 30}) =>
      HolderSeries(
        coin: coin,
        form: form,
        days: FakeHolderSupplyRepository.daysOf(form, last, count: count),
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = SettingsStore();
    now = DateTime.utc(2026, 12, 10, 9);
    final last = DateTime.utc(2026, 12, 9);
    repo = FakeHolderSupplyRepository(days: {
      btcTime: FakeHolderSupplyRepository.daysOf(HolderForm.holdingTime, last),
      btcAmount:
          FakeHolderSupplyRepository.daysOf(HolderForm.holdingAmount, last),
      ethTime: FakeHolderSupplyRepository.daysOf(
          HolderForm.holdingTime, DateTime.utc(2026, 12, 2)),
    });
    feed = newFeed();
  });

  tearDown(() => feed.dispose());

  group('loads', () {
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
      final amount = feed.stateOf(HolderCoin.btc, HolderForm.holdingAmount)
          as HoldersReady;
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
      final none = HoldersFeed(store: store, now: () => now);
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
      feed = newFeed();
    });
  });

  group('stored days (L3)', () {
    test('a load is stored; a restart shows it without a request', () async {
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      final loaded =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(
        await store.loadHolderSeries(HolderCoin.btc, HolderForm.holdingTime),
        loaded.series,
      );
      feed.dispose();
      feed = newFeed();
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      final restored =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(restored.series, loaded.series);
      expect(repo.requests, hasLength(1));
    });

    test('a stored BTC series up to yesterday asks for nothing', () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 9)));
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
          isA<HoldersReady>());
      expect(repo.requests, isEmpty);
    });

    test(
        'an older BTC series is shown, then refreshed from its newest day '
        'minus 7 and stored', () async {
      final stored = seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 5));
      await store.saveHolderSeries(stored);
      repo.gates[btcTime] = Completer<void>();
      final load = feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      await pumpEventQueue();
      final shown =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(shown.series, stored);
      expect(repo.requests.single.from, DateTime.utc(2026, 11, 28));
      repo.gates[btcTime]!.complete();
      await load;
      final ready =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(ready.series.days.first.day, stored.days.first.day);
      expect(ready.series.latest!.day, DateTime.utc(2026, 12, 9));
      expect(ready.series.days, hasLength(30 + 4));
      expect(
        await store.loadHolderSeries(HolderCoin.btc, HolderForm.holdingTime),
        ready.series,
      );
    });

    test('ETH is expected eight days back', () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.eth, HolderForm.holdingTime, DateTime.utc(2026, 12, 2)));
      await feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
      expect(repo.requests, isEmpty);
      now = DateTime.utc(2026, 12, 11, 0, 30);
      feed.dispose();
      feed = newFeed();
      await feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
      expect(repo.requests.single.from, DateTime.utc(2026, 11, 25));
    });

    test('a refresh that brings nothing new is tried again after an hour',
        () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 9)));
      now = DateTime.utc(2026, 12, 11, 2);
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      now = now.add(const Duration(minutes: 59));
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      now = now.add(const Duration(minutes: 1));
      repo.days[btcTime] = FakeHolderSupplyRepository.daysOf(
          HolderForm.holdingTime, DateTime.utc(2026, 12, 10));
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(2));
      final ready =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(ready.series.latest!.day, DateTime.utc(2026, 12, 10));
    });

    test('a failed refresh keeps the stored series (L2)', () async {
      final stored = seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 5));
      await store.saveHolderSeries(stored);
      repo.errors[btcTime] = const MarketDataException.network('offline');
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      final ready =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(ready.series, stored);
      expect(repo.requests, hasLength(1));
    });

    test('retry of a stored series asks from its newest day minus 7', () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 9)));
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      await feed.retry(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests.single.from, DateTime.utc(2026, 12, 2));
    });
  });

  group('the last try across restarts (SC-005, L3; T046)', () {
    test('a restart within the hour of the last try asks for nothing',
        () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 9)));
      now = DateTime.utc(2026, 12, 11, 2);
      final tried = now;
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1), reason: 'yesterday is missing');
      expect((await store.loadHolderAttempts())[btcTime], tried);

      feed.dispose();
      now = tried.add(const Duration(minutes: 30));
      feed = newFeed();
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
          isA<HoldersReady>());

      feed.dispose();
      now = tried.add(const Duration(hours: 1));
      feed = newFeed();
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(2));
      expect((await store.loadHolderAttempts())[btcTime], now);
    });

    test('each series keeps its own last try', () async {
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      now = now.add(const Duration(minutes: 5));
      await feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
      expect(await store.loadHolderAttempts(), {
        btcTime: DateTime.utc(2026, 12, 10, 9),
        ethTime: DateTime.utc(2026, 12, 10, 9, 5),
      });
    });

    test('a budget refusal counts as a try', () async {
      await store.saveHolderSeries(seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 5)));
      await store.saveHolderRequests([
        for (var i = 0; i < 6; i++) now.subtract(Duration(minutes: 50 + i)),
      ]);
      final tried = now;
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, isEmpty);
      expect((await store.loadHolderAttempts())[btcTime], tried);

      // The budget has room again after ten minutes, but the hour since
      // the refused try has not passed.
      feed.dispose();
      now = tried.add(const Duration(minutes: 20));
      feed = newFeed();
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, isEmpty);
      expect((await store.loadHolderAttempts())[btcTime], tried);
    });

    test(
        'without stored days, a recent try is unavailable with a retry; '
        'the retry asks at once', () async {
      await store.saveHolderAttempts(
          {btcTime: now.subtract(const Duration(minutes: 10))});
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, isEmpty);
      final failed =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersFailed;
      expect(failed.error, same(HoldersFeed.triedRecently));
      await feed.retry(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
          isA<HoldersReady>());
    });
  });

  group('budget (L4)', () {
    setUp(() {
      repo.costs[btcTime] = 1;
      repo.costs[btcAmount] = 6;
      repo.costs[ethTime] = 2;
    });

    test('at most 6 requests an hour; the next hour has room again', () async {
      await feed.ensure(HolderCoin.btc, HolderForm.holdingAmount);
      expect(repo.requests, hasLength(1));
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      final failed =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersFailed;
      expect(failed.error, same(HoldersFeed.budgetUsed));
      await feed.retry(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      now = now.add(const Duration(hours: 1));
      await feed.retry(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(2));
      expect(feed.stateOf(HolderCoin.btc, HolderForm.holdingTime),
          isA<HoldersReady>());
    });

    test('at most 12 a day, counted across a restart', () async {
      await store.saveHolderRequests([
        for (var i = 0; i < 11; i++) now.subtract(Duration(hours: 2 + i)),
        // Older than a day: no longer counted.
        now.subtract(const Duration(hours: 24, minutes: 1)),
      ]);
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      expect(await store.loadHolderRequests(), hasLength(12));
      feed.dispose();
      feed = newFeed();
      await feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
      expect(repo.requests, hasLength(1));
      final failed =
          feed.stateOf(HolderCoin.eth, HolderForm.holdingTime) as HoldersFailed;
      expect(failed.error, same(HoldersFeed.budgetUsed));
    });

    test('a load that needs more than what is left asks for nothing', () async {
      await store.saveHolderRequests([
        for (var i = 0; i < 2; i++) now.subtract(Duration(minutes: 10 + i)),
      ]);
      await feed.ensure(HolderCoin.btc, HolderForm.holdingAmount);
      expect(repo.requests, isEmpty);
      await feed.ensure(HolderCoin.eth, HolderForm.holdingTime);
      expect(repo.requests.single.coin, HolderCoin.eth);
      expect(await store.loadHolderRequests(), hasLength(4));
    });

    test('a refused request (429) counts and fails', () async {
      repo.errors[btcTime] = const MarketDataException.status(429, 'quota');
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      final failed =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersFailed;
      expect((failed.error as MarketDataException).statusCode, 429);
      expect(await store.loadHolderRequests(), [now]);
    });

    test('a budget refusal keeps a stored series', () async {
      final stored = seriesOf(
          HolderCoin.btc, HolderForm.holdingTime, DateTime.utc(2026, 12, 5));
      await store.saveHolderSeries(stored);
      await store.saveHolderRequests([
        for (var i = 0; i < 6; i++) now.subtract(Duration(minutes: i)),
      ]);
      await feed.ensure(HolderCoin.btc, HolderForm.holdingTime);
      expect(repo.requests, isEmpty);
      final ready =
          feed.stateOf(HolderCoin.btc, HolderForm.holdingTime) as HoldersReady;
      expect(ready.series, stored);
    });
  });
}
