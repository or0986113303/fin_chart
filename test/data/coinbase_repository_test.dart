import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/data/coinbase_repository.dart';
import 'package:fin_chart/data/coinbase_stream.dart';
import 'package:fin_chart/data/live_connection.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String fixture(String name) =>
    File('test/data/fixtures/$name').readAsStringSync();

List<String> lines(String name) => [
      for (final line in const LineSplitter().convert(fixture(name)))
        if (line.trim().isNotEmpty) line,
    ];

/// A socket the test feeds; records what the repository sends.
class _Socket implements LiveSocket {
  final controller = StreamController<String>();
  final sent = <String>[];

  @override
  Stream<String> get messages => controller.stream;

  @override
  void send(String message) => sent.add(message);

  @override
  Future<void> close() async {
    if (!controller.isClosed) {
      unawaited(controller.close());
    }
  }
}

int seconds(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

/// One row of the Exchange API's candles: `[time, low, high, open, close,
/// volume]`.
List<num> candleRow(Candle c) =>
    [seconds(c.time), c.low, c.high, c.open, c.close, c.volume];

Candle candle(DateTime t, double close, {double volume = 10}) => Candle(
      time: t,
      open: close,
      high: close,
      low: close,
      close: close,
      volume: volume,
    );

/// A fake Exchange API: products and stats from the fixtures, candles
/// answered from [series] by product and granularity within the asked range
/// (newest first, at most 300 per request as the service allows); records
/// every request. Mismatches are recorded, not asserted: `expect` throws
/// while `tester.pump()` runs this.
class _Exchange {
  final requests = <Uri>[];
  final problems = <String>[];

  /// The candles the service knows, per product and granularity (seconds).
  final series = <(String, int), List<Candle>>{};

  /// Products answered as unknown (404).
  final unknown = <String>{};

  /// Products whose candle requests fail as unreachable.
  final unreachable = <String>{};

  /// When set, candle requests wait for it.
  Completer<void>? gate;

  /// Whether candle answers wait for a zero timer, so that requests asked
  /// together overlap (concurrency tests). Off under the testWidgets clock,
  /// where a zero timer waits for an elapsing pump.
  bool overlap = true;

  int running = 0;
  int maxRunning = 0;

  late final client = MockClient((request) async {
    requests.add(request.url);
    const base = 'https://api.exchange.coinbase.com/';
    final url = request.url.toString();
    if (request.method != 'GET' || !url.startsWith(base)) {
      problems.add('${request.method} $url');
      return http.Response('bad request', 400);
    }
    final path = request.url.pathSegments;
    if (path.length == 1 && path[0] == 'products') {
      return http.Response(fixture('coinbase_products.json'), 200);
    }
    if (path.length == 2 && path[1] == 'stats') {
      return http.Response(fixture('coinbase_stats.json'), 200);
    }
    if (path.length == 3 && path[2] == 'candles') {
      final id = path[1];
      running++;
      if (running > maxRunning) {
        maxRunning = running;
      }
      final wait = gate?.future ??
          (overlap ? Future<void>.delayed(Duration.zero) : null);
      if (wait != null) {
        await wait;
      }
      running--;
      if (unreachable.contains(id)) {
        throw http.ClientException('unreachable');
      }
      if (unknown.contains(id)) {
        return http.Response(fixture('coinbase_error_unknown.json'), 404);
      }
      final q = request.url.queryParameters;
      final g = int.parse(q['granularity']!);
      final start = int.parse(q['start']!);
      final end = int.parse(q['end']!);
      if ((end - start) ~/ g > 300) {
        return http.Response(fixture('coinbase_error_range.json'), 400);
      }
      final known = series[(id, g)] ?? const <Candle>[];
      return http.Response(
        jsonEncode([
          for (final c in known.reversed)
            if (seconds(c.time) >= start && seconds(c.time) <= end)
              candleRow(c),
        ]),
        200,
      );
    }
    problems.add('unexpected $url');
    return http.Response('unexpected', 404);
  });

  List<Uri> candleRequests() => [
        for (final r in requests)
          if (r.pathSegments.last == 'candles') r
      ];
}

/// [count] candles of [step] ending with the one starting at [last].
List<Candle> run(DateTime last, Duration step, int count) => [
      for (var i = count - 1; i >= 0; i--)
        candle(last.subtract(step * i), 100.0 + count - i, volume: 1),
    ];

void main() {
  group('products parsing', () {
    test('online and tradable products with their last price', () {
      final prices = parseCoinbaseProducts(
        fixture('coinbase_products.json'),
        fixture('coinbase_stats.json'),
      );
      final products = (jsonDecode(fixture('coinbase_products.json')) as List)
          .cast<Map<String, dynamic>>();
      final kept = products.where(
          (p) => p['status'] == 'online' && p['trading_disabled'] == false);
      expect(prices, hasLength(kept.length));
      final stats = (jsonDecode(fixture('coinbase_stats.json'))
          as Map<String, dynamic>)['BTC-USD'] as Map<String, dynamic>;
      expect(prices['BTC-USD'],
          double.parse((stats['stats_24hour'] as Map)['last'] as String));
      final delisted = products.firstWhere((p) => p['status'] == 'delisted');
      expect(prices, isNot(contains(delisted['id'])));
    });

    test('an error body is a status error', () {
      expect(
        () => parseCoinbaseProducts(fixture('coinbase_error_unknown.json'),
            fixture('coinbase_stats.json')),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
            .having((e) => e.statusCode, 'statusCode', 200)),
      );
    });
  });

  group('candles parsing', () {
    test(
        'newest-first rows [time, low, high, open, close, volume] come '
        'back oldest first', () {
      final candles =
          parseCoinbaseCandles(fixture('coinbase_candles_btc_usd_3600.json'));
      final rows = jsonDecode(fixture('coinbase_candles_btc_usd_3600.json'))
          as List<dynamic>;
      expect(candles, hasLength(rows.length));
      final newest = (rows.first as List).cast<num>();
      expect(
          candles.last.time,
          DateTime.fromMillisecondsSinceEpoch(newest[0].toInt() * 1000,
              isUtc: true));
      expect(candles.last.low, newest[1]);
      expect(candles.last.high, newest[2]);
      expect(candles.last.open, newest[3]);
      expect(candles.last.close, newest[4]);
      expect(candles.last.volume, newest[5]);
      expect(candles.last.takerBuyVolume, isNull);
      for (var i = 1; i < candles.length; i++) {
        expect(candles[i].time.isAfter(candles[i - 1].time), isTrue);
      }
    });

    test('the range error is a status error', () {
      expect(
        () => parseCoinbaseCandles(fixture('coinbase_error_range.json')),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)),
      );
    });
  });

  group('aggregateCandles', () {
    test('hours into 4-hour candles: open, high, low, close and volume', () {
      final start = DateTime.utc(2026, 11, 28, 4);
      final hours = [
        for (var i = 0; i < 8; i++)
          Candle(
            time: start.add(Duration(hours: i)),
            open: 10.0 + i,
            high: 20.0 + i,
            low: 5.0 - i,
            close: 11.0 + i,
            volume: 1,
          ),
      ];
      final out = aggregateCandles(hours, const Duration(hours: 4));
      expect(out, hasLength(2));
      expect(out[0].time, start);
      expect(
          [out[0].open, out[0].high, out[0].low, out[0].close, out[0].volume],
          [10, 23, 2, 14, 4]);
      expect(out[1].time, start.add(const Duration(hours: 4)));
      expect(out[1].open, 14);
      expect(out[1].close, 18);
    });

    test('a period missing its first candles at the start is left out', () {
      final hours = run(DateTime.utc(2026, 11, 28, 7), const Duration(hours: 1),
          6); // 02:00 to 07:00
      final out = aggregateCandles(hours, const Duration(hours: 4));
      expect(out.map((c) => c.time), [DateTime.utc(2026, 11, 28, 4)]);
    });

    test('days into weeks starting on Monday 00:00 UTC', () {
      // November 16 to 29, 2026: two whole weeks, both starting on a Monday.
      final days = run(DateTime.utc(2026, 11, 29), const Duration(days: 1), 14);
      final out = aggregateCandles(days, const Duration(days: 7));
      expect(out.map((c) => c.time),
          [DateTime.utc(2026, 11, 16), DateTime.utc(2026, 11, 23)]);
      expect(out.map((c) => c.volume), [7, 7]);
    });
  });

  group('stream messages', () {
    test('ticker messages are prices; other channels are skipped', () {
      final all = lines('coinbase_ws.txt');
      final prices = [
        for (final line in all) ...parseCoinbaseTickerMessage(line),
      ];
      final tickers = all.where((l) => l.startsWith('{"channel":"ticker"'));
      expect(prices.length, greaterThanOrEqualTo(tickers.length));
      expect(prices.map((p) => p.symbol).toSet(), {'BTC-USD', 'ETH-USD'});
      expect(prices.first.symbol, 'BTC-USD');
      expect(prices.first.price, 59409.41);
      for (final line
          in all.where((l) => !l.startsWith('{"channel":"ticker"'))) {
        expect(parseCoinbaseTickerMessage(line), isEmpty, reason: line);
      }
      expect(parseCoinbaseTickerMessage('garbage'), isEmpty);
    });

    test('trade updates are trades; the snapshot and others are skipped', () {
      final all = lines('coinbase_ws.txt');
      final snapshot = all.firstWhere((l) =>
          l.startsWith('{"channel":"market_trades"') &&
          l.contains('"type":"snapshot"'));
      expect(parseCoinbaseTradeMessage(snapshot), isEmpty);
      final update = all.firstWhere((l) =>
          l.startsWith('{"channel":"market_trades"') &&
          l.contains('"type":"update"'));
      final trades = parseCoinbaseTradeMessage(update);
      expect(trades, hasLength(1));
      expect(trades.single.product, 'BTC-USD');
      expect(trades.single.trade.price, 59409.41);
      expect(trades.single.trade.size, 0.00000005);
      expect(trades.single.trade.time,
          DateTime.utc(2026, 11, 29, 6, 52, 14, 616, 666));
      for (final line
          in all.where((l) => !l.startsWith('{"channel":"market_trades"'))) {
        expect(parseCoinbaseTradeMessage(line), isEmpty, reason: line);
      }
    });

    test('subscription messages', () {
      expect(jsonDecode(coinbaseSubscribe('ticker', ['BTC-USD', 'ETH-USD'])), {
        'type': 'subscribe',
        'product_ids': ['BTC-USD', 'ETH-USD'],
        'channel': 'ticker',
      });
      expect(jsonDecode(coinbaseHeartbeats), {
        'type': 'subscribe',
        'channel': 'heartbeats',
      });
    });
  });

  group('CoinbaseRepository HTTP', () {
    final now = DateTime.utc(2026, 11, 29, 8, 30);

    test('prices come from the products and their stats', () async {
      final market = _Exchange();
      final repo = CoinbaseRepository(client: market.client);
      final prices = await repo.fetchPrices();
      expect(prices['BTC-USD'], greaterThan(0));
      expect(market.requests.map((r) => r.path).toSet(),
          {'/products', '/products/stats'});
      expect(market.problems, isEmpty);
    });

    test(
        '1 000 hourly candles: four windows of at most 300, aligned, at most '
        '5 at once, joined', () async {
      const step = Duration(hours: 1);
      final market = _Exchange()
        ..series[('BTC-USD', 3600)] =
            run(DateTime.utc(2026, 11, 29, 8), step, 1500);
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      final candles = await repo.fetchCandles('BTC-USD', '1h');
      expect(candles, hasLength(1000));
      expect(candles.last.time, DateTime.utc(2026, 11, 29, 8));
      for (var i = 1; i < candles.length; i++) {
        expect(candles[i].time.difference(candles[i - 1].time), step);
      }
      final reqs = market.candleRequests();
      expect(reqs, hasLength(4));
      expect(market.maxRunning, lessThanOrEqualTo(5));
      for (final r in reqs) {
        expect(r.path, '/products/BTC-USD/candles');
        expect(r.queryParameters['granularity'], '3600');
        final start = int.parse(r.queryParameters['start']!);
        final end = int.parse(r.queryParameters['end']!);
        expect((end - start) ~/ 3600, lessThanOrEqualTo(299));
        expect(start % 3600, 0, reason: 'aligned to candle starts');
      }
      expect(market.problems, isEmpty);
    });

    test('4-hour candles are built from hours, 4 hours apart', () async {
      final market = _Exchange()
        ..series[('BTC-USD', 3600)] =
            run(DateTime.utc(2026, 11, 29, 8), const Duration(hours: 1), 5000);
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      final candles = await repo.fetchCandles('BTC-USD', '4h');
      expect(candles, hasLength(1000));
      expect(candles.last.time, DateTime.utc(2026, 11, 29, 8));
      for (var i = 1; i < candles.length; i++) {
        expect(candles[i].time.difference(candles[i - 1].time),
            const Duration(hours: 4));
        expect(candles[i].time.hour % 4, 0);
      }
      expect(candles[candles.length - 2].volume, 4, reason: 'four hours');
      expect(
          market
              .candleRequests()
              .map((r) => r.queryParameters['granularity'])
              .toSet(),
          {'3600'});
      expect(market.maxRunning, lessThanOrEqualTo(5));
    });

    test('weekly candles from days; older windows stop at an empty one',
        () async {
      final market = _Exchange()
        ..series[('BTC-USD', 86400)] =
            run(DateTime.utc(2026, 11, 29), const Duration(days: 1), 400);
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      final candles = await repo.fetchCandles('BTC-USD', '1w');
      expect(candles, isNotEmpty);
      for (final c in candles) {
        expect(c.time.weekday, DateTime.monday);
        expect([c.time.hour, c.time.minute], [0, 0]);
      }
      expect(candles.length, inInclusiveRange(55, 58));
      final reqs = market.candleRequests();
      expect(
          reqs.map((r) => r.queryParameters['granularity']).toSet(), {'86400'});
      expect(reqs.length, lessThanOrEqualTo(10),
          reason: 'stops after the first batch with an empty window, '
              'not all 24 windows');
    });

    test('a small limit is one request; every interval has its granularity',
        () async {
      const granularities = {
        '15m': '900',
        '1h': '3600',
        '4h': '3600',
        '1d': '86400',
        '1w': '86400',
      };
      for (final MapEntry(key: interval, value: g) in granularities.entries) {
        final market = _Exchange();
        final repo = CoinbaseRepository(client: market.client, now: () => now);
        await repo.fetchCandles('BTC-USD', interval, limit: 10);
        expect(market.candleRequests(), hasLength(1), reason: interval);
        expect(market.candleRequests().single.queryParameters['granularity'], g,
            reason: interval);
      }
      expect(() => CoinbaseRepository().fetchCandles('BTC-USD', '3m'),
          throwsArgumentError);
    });

    test('errors: unknown product, range error, connection failure', () async {
      final market = _Exchange()..unknown.add('NOPE-USD');
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      await expectLater(
        repo.fetchCandles('NOPE-USD', '1d', limit: 10),
        throwsA(isA<MarketDataException>()
            .having((e) => e.statusCode, 'statusCode', 404)),
      );
      final rejected = CoinbaseRepository(
        client: MockClient((_) async =>
            http.Response(fixture('coinbase_error_range.json'), 400)),
      );
      await expectLater(
        rejected.fetchCandles('BTC-USD', '15m'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)),
      );
      final offline = CoinbaseRepository(
          client: MockClient((_) async => throw http.ClientException('down')));
      await expectLater(
        offline.fetchPrices(),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
    });

    test('day opens: today\'s daily candle, a rejected product left out',
        () async {
      final today = DateTime.utc(2026, 11, 29);
      final market = _Exchange()
        ..unknown.add('NOPE-USD')
        ..series[('BTC-USD', 86400)] = [
          candle(today.subtract(const Duration(days: 1)), 59000),
          candle(today, 59300),
        ];
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      final opens = await repo.fetchDayOpens({'BTC-USD', 'NOPE-USD'});
      expect(opens.keys, ['BTC-USD']);
      expect(opens['BTC-USD']!.open, 59300);
      expect(opens['BTC-USD']!.start, today);
      for (final r in market.candleRequests()) {
        expect(r.queryParameters['granularity'], '86400');
        expect(r.queryParameters['start'], '${seconds(today)}');
        expect(r.queryParameters['end'], '${seconds(now)}');
      }
    });

    test('day opens ask at most 4 products at once', () async {
      final market = _Exchange();
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      await repo.fetchDayOpens({for (var i = 0; i < 9; i++) 'C$i-USD'});
      expect(market.candleRequests(), hasLength(9));
      expect(market.maxRunning, 4);
    });

    test(
        'day opens: when every product fails, a network error wins over a '
        'rejection', () async {
      final market = _Exchange()
        ..unreachable.add('BTC-USD')
        ..unknown.add('NOPE-USD');
      final repo = CoinbaseRepository(client: market.client, now: () => now);
      for (final order in [
        ['BTC-USD', 'NOPE-USD'],
        ['NOPE-USD', 'BTC-USD'],
      ]) {
        await expectLater(
          repo.fetchDayOpens(order.toSet()),
          throwsA(isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
          reason: '$order',
        );
      }
    });
  });

  group('CoinbaseRepository WebSocket', () {
    testWidgets(
        'prices: ticker and heartbeats after every connect, '
        'only watched products', (tester) async {
      final uris = <Uri>[];
      final sockets = <_Socket>[];
      final repo = CoinbaseRepository(
        client: _Exchange().client,
        connect: (uri) async {
          uris.add(uri);
          final s = _Socket();
          sockets.add(s);
          return s;
        },
      );
      final events = <LiveEvent<PriceUpdate>>[];
      final sub = repo.watchPrices({'BTC-USD'}).listen(events.add);
      await tester.pump();
      expect(uris.single.toString(), 'wss://advanced-trade-ws.coinbase.com');
      final expected = [
        coinbaseSubscribe('ticker', ['BTC-USD']),
        coinbaseHeartbeats
      ];
      expect(sockets.single.sent, expected);

      for (final line in lines('coinbase_ws.txt')) {
        sockets.single.controller.add(line);
      }
      await tester.pump();
      final prices = [
        for (final e in events)
          if (e is LiveUpdate<PriceUpdate>) e.value,
      ];
      expect(prices, isNotEmpty);
      expect(prices.every((p) => p.symbol == 'BTC-USD'), isTrue);

      await sockets.single.controller.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(sockets, hasLength(2));
      expect(sockets.last.sent, expected);
      await sub.cancel();
    });

    test('an empty set of products opens nothing', () async {
      var connects = 0;
      final repo = CoinbaseRepository(connect: (_) async {
        connects++;
        return _Socket();
      });
      expect(await repo.watchPrices({}).toList(), isEmpty);
      expect(connects, 0);
    });

    group('candles from trades', () {
      const step = Duration(minutes: 15);
      final start = DateTime.utc(2026, 11, 29, 6, 45);

      String trade(DateTime t, double price, double size,
              {String product = 'BTC-USD', String type = 'update'}) =>
          jsonEncode({
            'channel': 'market_trades',
            'events': [
              {
                'type': type,
                'trades': [
                  {
                    'product_id': product,
                    'trade_id': '1',
                    'price': '$price',
                    'size': '$size',
                    'time': t.toIso8601String(),
                    'side': 'BUY',
                  },
                ],
              },
            ],
          });

      List<CandleUpdate> updates(List<LiveEvent<CandleUpdate>> events) => [
            for (final e in events)
              if (e is LiveUpdate<CandleUpdate>) e.value,
          ];

      testWidgets(
          'a REST seed after connect, buffered trades folded into it, '
          'the finished candle fetched once more and emitted closed',
          (tester) async {
        var now = DateTime.utc(2026, 11, 29, 6, 52, 14);
        final market = _Exchange()
          ..overlap = false
          ..gate = Completer<void>()
          ..series[('BTC-USD', 900)] = [
            candle(start.subtract(step), 95),
            Candle(
                time: start,
                open: 100,
                high: 110,
                low: 90,
                close: 105,
                volume: 10),
          ];
        final sockets = <_Socket>[];
        final repo = CoinbaseRepository(
          client: market.client,
          now: () => now,
          connect: (_) async {
            final s = _Socket();
            sockets.add(s);
            return s;
          },
        );
        final events = <LiveEvent<CandleUpdate>>[];
        final sub = repo.watchCandles('BTC-USD', '15m').listen(events.add);
        await tester.pump();
        expect(sockets.single.sent, [
          coinbaseSubscribe('market_trades', ['BTC-USD']),
          coinbaseHeartbeats
        ]);
        expect(market.candleRequests(), hasLength(1));

        // Trades before the seed wait for it; the snapshot and other
        // products never count.
        sockets.single.controller
          ..add(trade(DateTime.utc(2026, 11, 29, 6, 52, 13), 999, 9,
              type: 'snapshot'))
          ..add(trade(DateTime.utc(2026, 11, 29, 6, 52, 15), 120, 1))
          ..add(trade(DateTime.utc(2026, 11, 29, 6, 52, 15), 1, 1,
              product: 'ETH-USD'));
        await tester.pump();
        expect(updates(events), isEmpty);

        market.gate!.complete();
        market.gate = null;
        await tester.pump();
        var seen = updates(events);
        expect(seen, isNotEmpty);
        expect(seen.every((u) => u.symbol == 'BTC-USD' && u.interval == '15m'),
            isTrue);
        expect(seen.last.closed, isFalse);
        expect(seen.last.candle.time, start);
        expect(seen.last.candle.open, 100);
        expect(seen.last.candle.high, 120);
        expect(seen.last.candle.low, 90);
        expect(seen.last.candle.close, 120);
        expect(seen.last.candle.volume, 11);

        // A trade of the next period: the finished candle as the exchange
        // has it, closed, then the new one.
        market.series[('BTC-USD', 900)]!
          ..removeLast()
          ..add(Candle(
              time: start,
              open: 100,
              high: 121,
              low: 90,
              close: 119,
              volume: 50));
        final next = start.add(step);
        now = next.add(const Duration(seconds: 5));
        final before = seen.length;
        sockets.single.controller.add(trade(now, 130, 2));
        await tester.pump();
        await tester.pump();
        seen = updates(events).sublist(before);
        expect(seen, hasLength(2));
        expect(seen[0].closed, isTrue);
        expect(seen[0].candle.time, start);
        expect(seen[0].candle.volume, 50);
        expect(seen[0].candle.close, 119);
        expect(seen[1].closed, isFalse);
        expect(seen[1].candle.time, next);
        expect(seen[1].candle.open, 130);
        expect(seen[1].candle.volume, 2);

        // No trade until after the period: it is closed when it ends.
        market.series[('BTC-USD', 900)]!.add(Candle(
            time: next, open: 130, high: 131, low: 129, close: 131, volume: 7));
        final requestsBefore = market.candleRequests().length;
        // Heartbeats keep the connection from being replaced as silent
        // (which would fetch a new seed) while the period runs out.
        final heartbeat = lines('coinbase_ws.txt')
            .firstWhere((l) => l.startsWith('{"channel":"heartbeats"'));
        for (var i = 0; i < 31; i++) {
          now = now.add(const Duration(seconds: 30));
          sockets.single.controller.add(heartbeat);
          await tester.pump(const Duration(seconds: 30));
        }
        await tester.pump();
        expect(sockets, hasLength(1));
        expect(market.candleRequests().length, requestsBefore + 1);
        final last = updates(events).last;
        expect(last.closed, isTrue);
        expect(last.candle.time, next);
        expect(last.candle.volume, 7);
        await sub.cancel();
      });

      testWidgets('a 4-hour live candle is seeded from its hours',
          (tester) async {
        final now = DateTime.utc(2026, 11, 29, 6, 52, 14);
        final market = _Exchange()
          ..overlap = false
          ..series[('BTC-USD', 3600)] =
              run(DateTime.utc(2026, 11, 29, 6), const Duration(hours: 1), 8);
        final repo = CoinbaseRepository(
          client: market.client,
          now: () => now,
          connect: (_) async => _Socket(),
        );
        final events = <LiveEvent<CandleUpdate>>[];
        final sub = repo.watchCandles('BTC-USD', '4h').listen(events.add);
        await tester.pump();
        await tester.pump();
        final seed = updates(events).single;
        expect(seed.interval, '4h');
        expect(seed.candle.time, DateTime.utc(2026, 11, 29, 4));
        expect(seed.candle.volume, 3, reason: '04:00, 05:00 and 06:00');
        expect(market.candleRequests().single.queryParameters['granularity'],
            '3600');
        await sub.cancel();
      });

      testWidgets('a reconnect fetches a new seed', (tester) async {
        final now = DateTime.utc(2026, 11, 29, 6, 52, 14);
        final market = _Exchange()
          ..overlap = false
          ..series[('BTC-USD', 900)] = [candle(start, 105)];
        final sockets = <_Socket>[];
        final repo = CoinbaseRepository(
          client: market.client,
          now: () => now,
          connect: (_) async {
            final s = _Socket();
            sockets.add(s);
            return s;
          },
        );
        final events = <LiveEvent<CandleUpdate>>[];
        final sub = repo.watchCandles('BTC-USD', '15m').listen(events.add);
        await tester.pump();
        await tester.pump();
        expect(market.candleRequests(), hasLength(1));
        expect(updates(events).single.candle.close, 105);

        market.series[('BTC-USD', 900)] = [candle(start, 107)];
        await sockets.single.controller.close();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(sockets, hasLength(2));
        expect(sockets.last.sent, [
          coinbaseSubscribe('market_trades', ['BTC-USD']),
          coinbaseHeartbeats
        ]);
        expect(market.candleRequests(), hasLength(2));
        expect(events.whereType<LiveResumed<CandleUpdate>>(), hasLength(1));
        expect(updates(events).last.candle.close, 107);
        await sub.cancel();
      });

      testWidgets('a failed seed is asked again', (tester) async {
        final now = DateTime.utc(2026, 11, 29, 6, 52, 14);
        var fail = true;
        var asked = 0;
        final repo = CoinbaseRepository(
          client: MockClient((request) async {
            asked++;
            if (fail) {
              return http.Response('busy', 503);
            }
            return http.Response(
                jsonEncode([candleRow(candle(start, 105))]), 200);
          }),
          now: () => now,
          connect: (_) async => _Socket(),
        );
        final events = <LiveEvent<CandleUpdate>>[];
        final sub = repo.watchCandles('BTC-USD', '15m').listen(events.add);
        await tester.pump();
        await tester.pump();
        expect(asked, 1);
        expect(updates(events), isEmpty);
        fail = false;
        await tester.pump(CoinbaseRepository.seedRetry);
        await tester.pump();
        expect(asked, 2);
        expect(updates(events).single.candle.close, 105);
        await sub.cancel();
      });
    });
  });
}
