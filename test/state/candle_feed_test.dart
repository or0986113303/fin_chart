import 'dart:async';

import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/state/candle_feed.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_repository.dart';

void main() {
  late FakeRepository repo;
  late CandleFeed feed;
  late int notifications;

  setUp(() {
    repo = FakeRepository(candleCount: 100)..enableLive();
    feed = CandleFeed(repository: repo, symbol: 'BTCUSDT', interval: '1d');
    notifications = 0;
    feed.addListener(() => notifications++);
  });

  tearDown(() => feed.dispose());

  group('CandleFeed loading and live updates', () {
    test('start() subscribes before it fetches, then loads', () async {
      feed.start();
      await pumpEventQueue();
      expect(repo.calls.take(2), ['watchCandles', 'fetchCandles']);
      expect(repo.candleWatchArgs.single, ('BTCUSDT', '1d'));
      expect(feed.candles, hasLength(100));
      expect(feed.loading, isFalse);
      expect(feed.error, isNull);
      expect(feed.viewResetCount, 1);
    });

    test('updates during a pending fetch are buffered and merged after it',
        () async {
      final gate = repo.candlesGate = Completer<void>();
      feed.start();
      await pumpEventQueue();
      expect(feed.loading, isTrue);
      expect(feed.candles, isNull);

      repo
        ..pushCandle(FakeRepository.candleAt(99, close: 500))
        ..pushCandle(FakeRepository.candleAt(100, close: 600));
      await pumpEventQueue();
      expect(feed.candles, isNull, reason: 'nothing shown before the load');

      gate.complete();
      await pumpEventQueue();
      final candles = feed.candles!;
      expect(candles, hasLength(101), reason: 'no gap after the fetch');
      expect(candles[99].close, 500);
      expect(candles.last.close, 600);
      expect(feed.viewResetCount, 1);
    });

    test('a live update replaces or appends and notifies', () async {
      feed.start();
      await pumpEventQueue();
      final before = notifications;

      repo.pushCandle(FakeRepository.candleAt(99, close: 321));
      await pumpEventQueue();
      expect(feed.candles, hasLength(100));
      expect(feed.candles!.last.close, 321);
      expect(notifications, greaterThan(before));

      repo.pushCandle(FakeRepository.candleAt(100, close: 322));
      await pumpEventQueue();
      expect(feed.candles, hasLength(101));
      expect(feed.candles!.last.close, 322);
      expect(feed.viewResetCount, 1, reason: 'live updates keep the view');
    });

    test('an older update changes nothing', () async {
      feed.start();
      await pumpEventQueue();
      final candles = feed.candles;
      repo.pushCandle(FakeRepository.candleAt(50, close: 1));
      await pumpEventQueue();
      expect(identical(feed.candles, candles), isTrue);
    });

    test('updates for another symbol or interval are dropped', () async {
      feed.start();
      await pumpEventQueue();
      final candles = feed.candles;
      repo
        ..pushCandle(FakeRepository.candleAt(100), symbol: 'ETHUSDT')
        ..pushCandle(FakeRepository.candleAt(100), interval: '1h');
      await pumpEventQueue();
      expect(identical(feed.candles, candles), isTrue);
    });

    test('select() cancels the old subscription and discards a slow old fetch',
        () async {
      repo.candleCount = 50;
      final oldGate = repo.candlesGate = Completer<void>();
      feed.start();
      await pumpEventQueue();

      repo.candleCount = 80;
      final newGate = repo.candlesGate = Completer<void>();
      feed.select('1h');
      await pumpEventQueue();
      expect(feed.interval, '1h');
      expect(repo.candleCancelled.first, isTrue);
      expect(repo.candleWatchArgs.last, ('BTCUSDT', '1h'));
      expect(repo.candleFetchArgs.last, ('BTCUSDT', '1h'));

      newGate.complete();
      await pumpEventQueue();
      expect(feed.candles, hasLength(80));

      oldGate.complete();
      await pumpEventQueue();
      expect(feed.candles, hasLength(80), reason: 'stale result discarded');
      expect(feed.viewResetCount, 1);

      // An update of the old interval on the new stream is dropped too.
      repo.pushCandle(FakeRepository.candleAt(80), interval: '1d');
      await pumpEventQueue();
      expect(feed.candles, hasLength(80));
      repo.pushCandle(FakeRepository.candleAt(80), interval: '1h');
      await pumpEventQueue();
      expect(feed.candles, hasLength(81));
    });

    test('a load failure shows the error and no live data until reload()',
        () async {
      repo.candlesError = Exception('offline');
      feed.start();
      await pumpEventQueue();
      expect(feed.error, isNotNull);
      expect(feed.candles, isNull);
      expect(feed.loading, isFalse);

      repo.pushCandle(FakeRepository.candleAt(150, close: 9));
      await pumpEventQueue();
      expect(feed.candles, isNull);

      repo.candlesError = null;
      await feed.reload();
      await pumpEventQueue();
      expect(feed.error, isNull);
      expect(
        feed.candles,
        hasLength(100),
        reason: 'the update that arrived while no fetch ran was dropped',
      );
      expect(feed.viewResetCount, 1);
    });

    test('reload() keeps the subscription and resets the view', () async {
      feed.start();
      await pumpEventQueue();
      await feed.reload();
      await pumpEventQueue();
      expect(repo.candleWatchArgs, hasLength(1));
      expect(repo.candleCancelled.single, isFalse);
      expect(feed.viewResetCount, 2);
    });

    test('status follows the stream', () async {
      feed.start();
      await pumpEventQueue();
      expect(feed.status, isNull);
      repo.pushCandleStatus(LiveStatus.live);
      await pumpEventQueue();
      expect(feed.status, LiveStatus.live);
    });

    test('dispose() cancels the subscription', () async {
      final other =
          CandleFeed(repository: repo, symbol: 'BTCUSDT', interval: '1d')
            ..start();
      await pumpEventQueue();
      other.dispose();
      await pumpEventQueue();
      expect(repo.candleCancelled.last, isTrue);
    });
  });

  group('CandleFeed catching up and pausing', () {
    test('LiveResumed catches up without a view reset or progress', () async {
      feed.start();
      await pumpEventQueue();
      repo.candleCount = 103;
      final gate = repo.candlesGate = Completer<void>();

      // A quiet replacement: no status event before LiveResumed.
      repo.pushCandleResumed();
      await pumpEventQueue();
      expect(repo.candleFetches, 2);
      expect(feed.loading, isFalse);

      repo.pushCandle(FakeRepository.candleAt(103, close: 7));
      gate.complete();
      await pumpEventQueue();
      expect(feed.candles, hasLength(104), reason: 'missed candles filled');
      expect(feed.candles!.last.close, 7, reason: 'buffered update kept');
      expect(feed.viewResetCount, 1);
      expect(feed.error, isNull);
    });

    test('LiveStatusChanged(live) alone starts no fetch', () async {
      feed.start();
      await pumpEventQueue();
      repo
        ..pushCandleStatus(LiveStatus.reconnecting)
        ..pushCandleStatus(LiveStatus.live);
      await pumpEventQueue();
      expect(repo.candleFetches, 1);
    });

    test('a failed catch-up keeps the candles and shows no error', () async {
      feed.start();
      await pumpEventQueue();
      repo.candlesError = Exception('offline');
      repo.pushCandleResumed();
      await pumpEventQueue();
      expect(feed.error, isNull);
      expect(feed.candles, hasLength(100));
    });

    test('LiveResumed during a load restarts the load', () async {
      final gate = repo.candlesGate = Completer<void>();
      feed.start();
      await pumpEventQueue();
      repo.pushCandleResumed();
      await pumpEventQueue();
      expect(repo.candleFetches, 2);
      expect(feed.loading, isTrue);
      gate.complete();
      await pumpEventQueue();
      expect(feed.loading, isFalse);
      expect(feed.candles, hasLength(100));
      expect(feed.viewResetCount, 1);
    });

    test('pause() cancels the subscription and discards a running fetch',
        () async {
      feed.start();
      await pumpEventQueue();
      final gate = repo.candlesGate = Completer<void>();
      repo.candleCount = 120;
      repo.pushCandleResumed();
      await pumpEventQueue();

      feed.pause();
      await pumpEventQueue();
      expect(repo.candleCancelled.single, isTrue);
      gate.complete();
      await pumpEventQueue();
      expect(feed.candles, hasLength(100), reason: 'stale result discarded');
      expect(feed.status, isNull);
    });

    test('resume() resubscribes and catches up', () async {
      feed.start();
      await pumpEventQueue();
      feed.pause();
      await pumpEventQueue();
      repo.candleCount = 102;
      feed.resume();
      await pumpEventQueue();
      expect(repo.candleWatchArgs, hasLength(2));
      expect(repo.candleCancelled.last, isFalse);
      expect(feed.candles, hasLength(102));
      expect(feed.viewResetCount, 1, reason: 'a catch-up keeps the view');
    });

    test('resume() before any successful load loads', () async {
      repo.candlesError = Exception('offline');
      feed.start();
      await pumpEventQueue();
      feed.pause();
      repo.candlesError = null;
      feed.resume();
      await pumpEventQueue();
      expect(feed.candles, hasLength(100));
      expect(feed.viewResetCount, 1);
    });

    test('a source without live data keeps status null', () async {
      final plain = FakeRepository();
      final other =
          CandleFeed(repository: plain, symbol: 'BTCUSDT', interval: '1d')
            ..start();
      await pumpEventQueue();
      expect(other.status, isNull);
      expect(other.candles, hasLength(300));
      other.dispose();
    });
  });
}
