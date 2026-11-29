import 'dart:async';
import 'dart:convert';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/state/coin_icon_feed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_coin_icon_repository.dart';

/// A store that counts icon writes and can refuse them (a full storage).
class _CountingStore extends SettingsStore {
  bool refuse = false;
  int iconWrites = 0;
  int missWrites = 0;

  @override
  Future<bool> saveCoinIcon(String coin, String svg) async {
    iconWrites++;
    return refuse ? false : super.saveCoinIcon(coin, svg);
  }

  @override
  Future<bool> saveCoinIconMisses(Map<String, DateTime> misses) async {
    missWrites++;
    return refuse ? false : super.saveCoinIconMisses(misses);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late FakeCoinIconRepository repo;
  late _CountingStore store;
  late List<String> rendered;
  late bool renderable;
  late CoinIconFeed feed;

  CoinIconFeed newFeed() => CoinIconFeed(
        repository: repo,
        store: store,
        now: () => now,
        canRender: (svg) async {
          rendered.add(svg);
          return renderable;
        },
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 11, 29, 10);
    repo = FakeCoinIconRepository(
      icons: {'BTC': testSvg(), 'ETH': testSvg('#627EEA')},
    );
    store = _CountingStore();
    rendered = [];
    renderable = true;
    feed = newFeed();
  });

  tearDown(() => feed.dispose());

  group('downloads', () {
    test('loading before ensure; ready after one request, stored', () async {
      var notified = 0;
      feed.addListener(() => notified++);
      expect(feed.stateOf('BTC'), isA<CoinIconLoading>());
      feed.ensure('BTC');
      await pumpEventQueue();
      expect(feed.stateOf('BTC'), isA<CoinIconReady>());
      expect((feed.stateOf('BTC') as CoinIconReady).svg, testSvg());
      expect(repo.requests, ['BTC']);
      expect(notified, 1);
      expect(await SettingsStore().loadCoinIcon('BTC'), testSvg());
    });

    test('a stored icon is ready without a request', () async {
      await SettingsStore().saveCoinIcon('BTC', testSvg('#000000'));
      feed.ensure('BTC');
      await pumpEventQueue();
      expect((feed.stateOf('BTC') as CoinIconReady).svg, testSvg('#000000'));
      expect(repo.requests, isEmpty);
      expect(rendered, isEmpty);
    });

    test('each coin is requested once however often it is ensured', () async {
      repo.gate = Completer<void>();
      for (var i = 0; i < 50; i++) {
        feed.ensure('BTC');
        feed.ensure('ETH');
      }
      await pumpEventQueue();
      repo.gate!.complete();
      await pumpEventQueue();
      for (var i = 0; i < 50; i++) {
        feed.ensure('BTC');
      }
      await pumpEventQueue();
      expect(repo.requestsFor('BTC'), 1);
      expect(repo.requestsFor('ETH'), 1);
    });

    test('at most four downloads run at once', () async {
      repo.gate = Completer<void>();
      final coins = [for (var i = 0; i < 10; i++) 'C$i'];
      for (final coin in coins) {
        repo.icons[coin] = testSvg();
        feed.ensure(coin);
      }
      await pumpEventQueue();
      expect(repo.running, CoinIconFeed.maxParallel);
      repo.gate!.complete();
      await pumpEventQueue();
      expect(repo.maxRunning, CoinIconFeed.maxParallel);
      expect(repo.requests.toSet(), coins.toSet());
      for (final coin in coins) {
        expect(feed.stateOf(coin), isA<CoinIconReady>(), reason: coin);
      }
    });
  });

  group('misses', () {
    Future<void> expectMiss(String coin) async {
      feed.ensure(coin);
      await pumpEventQueue();
      expect(feed.stateOf(coin), isA<CoinIconMissing>(), reason: coin);
      expect(
          await SettingsStore().loadCoinIconMisses(), containsPair(coin, now),
          reason: coin);
      expect(await SettingsStore().loadCoinIcon(coin), isNull, reason: coin);
    }

    test('no icon at the service', () => expectMiss('NOSUCH'));

    test('a download error', () {
      repo.errors['BTC'] = const MarketDataException.network('offline');
      return expectMiss('BTC');
    });

    test('a download that is not SVG', () {
      repo.icons['BTC'] = '<html></html>';
      return expectMiss('BTC');
    });

    test('an SVG larger than 32 KB', () async {
      final big = testSvg().replaceFirst(
        '<circle',
        '<!--${'x' * CoinIconFeed.maxBytes}--><circle',
      );
      expect(utf8.encode(big).length, greaterThan(CoinIconFeed.maxBytes));
      repo.icons['BTC'] = big;
      await expectMiss('BTC');
      expect(rendered, isEmpty);
    });

    test('an SVG that does not render is not stored (research D11)', () async {
      renderable = false;
      await expectMiss('BTC');
      expect(rendered, [testSvg()]);
    });

    test('a stored miss younger than 24 h makes no request', () async {
      await SettingsStore().saveCoinIconMisses({
        'BTC': now.subtract(const Duration(hours: 23)),
      });
      feed.ensure('BTC');
      await pumpEventQueue();
      expect(feed.stateOf('BTC'), isA<CoinIconMissing>());
      expect(repo.requests, isEmpty);
    });

    test('a stored miss older than 24 h is asked again; success clears it',
        () async {
      await SettingsStore().saveCoinIconMisses({
        'BTC': now.subtract(const Duration(hours: 25)),
        'KAS': now,
      });
      feed.ensure('BTC');
      await pumpEventQueue();
      expect(feed.stateOf('BTC'), isA<CoinIconReady>());
      expect(repo.requests, ['BTC']);
      expect(await SettingsStore().loadCoinIconMisses(), {'KAS': now});
    });

    test('a miss of this run is asked again only after 24 h', () async {
      var notified = 0;
      feed.addListener(() => notified++);
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      expect(notified, 1);
      now = now.add(const Duration(hours: 23, minutes: 59));
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      expect(repo.requestsFor('NOSUCH'), 1);
      now = now.add(const Duration(minutes: 2));
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      expect(repo.requestsFor('NOSUCH'), 2);
      expect(feed.stateOf('NOSUCH'), isA<CoinIconMissing>());
      // Missing -> loading -> missing.
      expect(notified, 3);
    });

    test('a new run reads the stored miss and waits too', () async {
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      final second = newFeed();
      addTearDown(second.dispose);
      now = now.add(const Duration(hours: 1));
      second.ensure('NOSUCH');
      await pumpEventQueue();
      expect(second.stateOf('NOSUCH'), isA<CoinIconMissing>());
      expect(repo.requestsFor('NOSUCH'), 1);
    });
  });

  group('a failing storage (research D12)', () {
    test('the icon stays ready for the run; the write is not retried',
        () async {
      store.refuse = true;
      feed.ensure('BTC');
      await pumpEventQueue();
      expect(feed.stateOf('BTC'), isA<CoinIconReady>());
      for (var i = 0; i < 5; i++) {
        feed.ensure('BTC');
      }
      await pumpEventQueue();
      expect(store.iconWrites, 1);
      expect(repo.requestsFor('BTC'), 1);
      expect(await SettingsStore().loadCoinIcon('BTC'), isNull);
    });

    test('a miss stays missing for the run', () async {
      store.refuse = true;
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      feed.ensure('NOSUCH');
      await pumpEventQueue();
      expect(feed.stateOf('NOSUCH'), isA<CoinIconMissing>());
      expect(repo.requestsFor('NOSUCH'), 1);
      expect(store.missWrites, 1);
    });

    test('a storage that throws on every call changes nothing', () async {
      final broken = CoinIconFeed(
        repository: repo,
        store: SettingsStore(preferences: () async => throw StateError('full')),
        now: () => now,
        canRender: (_) async => true,
      );
      addTearDown(broken.dispose);
      broken
        ..ensure('BTC')
        ..ensure('NOSUCH');
      await pumpEventQueue();
      expect(broken.stateOf('BTC'), isA<CoinIconReady>());
      expect(broken.stateOf('NOSUCH'), isA<CoinIconMissing>());
    });
  });

  group('lifecycle', () {
    test('without a repository nothing is asked and the state stays loading',
        () async {
      final none = CoinIconFeed(store: store, now: () => now);
      addTearDown(none.dispose);
      none.ensure('BTC');
      await pumpEventQueue();
      expect(none.stateOf('BTC'), isA<CoinIconLoading>());
      expect(repo.requests, isEmpty);
    });

    test('dispose while a download runs: no notification afterwards', () async {
      final local = newFeed();
      var notified = 0;
      local.addListener(() => notified++);
      repo.gate = Completer<void>();
      local.ensure('BTC');
      await pumpEventQueue();
      local.dispose();
      repo.gate!.complete();
      await pumpEventQueue();
      expect(notified, 0);
      local.ensure('ETH');
      await pumpEventQueue();
      expect(repo.requestsFor('ETH'), 0);
    });
  });

  group('the default canRender (research D10, D11)', () {
    test('a valid SVG renders', () async {
      expect(await CoinIconFeed.renders(testSvg()), isTrue);
    });

    test('a malformed SVG and an unsupported root do not', () async {
      expect(await CoinIconFeed.renders('<svg><path d="M0 0"'), isFalse);
      expect(await CoinIconFeed.renders('<html><body/></html>'), isFalse);
    });
  });
}
