import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/data/hyperliquid_repository.dart';
import 'package:fin_chart/data/hyperliquid_stream.dart';
import 'package:fin_chart/data/live_connection.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/market_source.dart';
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

/// 2026-11-28 00:00 UTC, the start of the last daily candle of the fixture.
final DateTime dayStart =
    DateTime.fromMillisecondsSinceEpoch(1795910400000, isUtc: true);

/// A fake info endpoint answering from the fixtures; records every body.
class _Info {
  _Info({this.failCatalog = 0});

  final requests = <Map<String, dynamic>>[];
  int failCatalog;

  /// Coins answered as unknown (HTTP 500 with `null`).
  final unknown = <String>{};

  /// Requests running now and the most at once.
  int running = 0;
  int maxRunning = 0;

  /// Requests not sent as the info endpoint expects. Recorded instead of
  /// asserted: `expect` throws while `tester.pump()` runs this handler.
  final problems = <String>[];

  late final client = MockClient((request) async {
    if (request.method != 'POST' ||
        request.url.toString() != 'https://api.hyperliquid.xyz/info' ||
        !(request.headers['Content-Type'] ?? '')
            .startsWith('application/json')) {
      problems.add('${request.method} ${request.url} ${request.headers}');
      return http.Response('bad request', 400);
    }
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    requests.add(body);
    switch (body['type']) {
      case 'meta' || 'spotMeta':
        if (failCatalog > 0) {
          failCatalog--;
          return http.Response('busy', 503);
        }
        return http.Response(
          fixture(body['type'] == 'meta'
              ? 'hyperliquid_meta.json'
              : 'hyperliquid_spot_meta.json'),
          200,
        );
      case 'allMids':
        return http.Response(fixture('hyperliquid_all_mids.json'), 200);
      case 'candleSnapshot':
        final req = body['req'] as Map<String, dynamic>;
        running++;
        if (running > maxRunning) {
          maxRunning = running;
        }
        await Future<void>.delayed(Duration.zero);
        running--;
        if (unknown.contains(req['coin'])) {
          return http.Response(fixture('hyperliquid_unknown_coin.json'), 500);
        }
        return http.Response(
          fixture(req['interval'] == '1d'
              ? 'hyperliquid_candles_btc_1d.json'
              : 'hyperliquid_candles_btc_15m.json'),
          200,
        );
    }
    return http.Response('unexpected', 400);
  });

  List<Map<String, dynamic>> ofType(String type) => [
        for (final r in requests)
          if (r['type'] == type) r
      ];
}

void main() {
  group('catalog parsing', () {
    test('perpetuals: delisted names left out, mixed case kept', () {
      final catalog =
          parseHyperliquidPerpCatalog(fixture('hyperliquid_meta.json'));
      final universe = (jsonDecode(fixture('hyperliquid_meta.json'))
          as Map<String, dynamic>)['universe'] as List;
      final delisted = [
        for (final u in universe.cast<Map<String, dynamic>>())
          if (u['isDelisted'] == true) u['name'] as String,
      ];
      expect(delisted, contains('MATIC'));
      expect(catalog.symbols, hasLength(universe.length - delisted.length));
      expect(catalog.symbols, isNot(contains('MATIC')));
      expect(catalog.coinOf('kPEPE'), 'kPEPE');
      expect(catalog.symbolOf('BTC'), 'BTC');
      expect(catalog.coinOf('KPEPE'), isNull);
    });

    test('spot: BASE/QUOTE of token names mapped to the pair name', () {
      final catalog =
          parseHyperliquidSpotCatalog(fixture('hyperliquid_spot_meta.json'));
      final universe = (jsonDecode(fixture('hyperliquid_spot_meta.json'))
          as Map<String, dynamic>)['universe'] as List;
      expect(catalog.symbols, hasLength(universe.length));
      expect(catalog.coinOf('HYPE/USDC'), '@107');
      expect(catalog.symbolOf('@107'), 'HYPE/USDC');
      expect(catalog.coinOf('PURR/USDC'), 'PURR/USDC');
      for (final symbol in catalog.symbols) {
        expect(Listing.of(Market.hyperliquidSpot, symbol), isNotNull,
            reason: symbol);
      }
    });

    test('an unreadable catalog is a status error', () {
      expect(
        () => parseHyperliquidPerpCatalog('{"oops":1}'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)),
      );
    });
  });

  group('prices and candles parsing', () {
    test('allMids gives the mid price of every API coin', () {
      final mids = parseHyperliquidMids(fixture('hyperliquid_all_mids.json'));
      expect(mids['BTC'], 59461.5);
      expect(mids['@107'], 63.0795);
      expect(mids['kPEPE'], 0.003351);
    });

    test('candles come oldest first with their values', () {
      final candles =
          parseHyperliquidCandles(fixture('hyperliquid_candles_btc_15m.json'));
      expect(candles, hasLength(200));
      expect(candles.first.time.millisecondsSinceEpoch, 1795755600000);
      expect(candles.first.time.isUtc, isTrue);
      expect(candles.first.open, 61403.0);
      expect(candles.first.close, 61629.0);
      expect(candles.first.high, 61750.0);
      expect(candles.first.low, 61389.0);
      expect(candles.first.volume, 474.9898);
      expect(candles.first.takerBuyVolume, isNull);
      for (var i = 1; i < candles.length; i++) {
        expect(candles[i].time.isAfter(candles[i - 1].time), isTrue);
      }
    });

    test('the unknown-coin answer (null) has no candles', () {
      expect(parseHyperliquidCandles(fixture('hyperliquid_unknown_coin.json')),
          isEmpty);
    });
  });

  group('stream messages', () {
    test('an allMids message gives the mids; anything else is skipped', () {
      final all = lines('hyperliquid_ws.txt');
      final mids = parseHyperliquidMidsMessage(
          all.firstWhere((l) => l.startsWith('{"channel":"allMids"')));
      expect(mids!['BTC'], 59439.5);
      expect(mids['@107'], 63.0355);
      for (final line in all.where((l) => !l.contains('"channel":"allMids"'))) {
        expect(parseHyperliquidMidsMessage(line), isNull, reason: line);
      }
      expect(parseHyperliquidMidsMessage('{"channel":"pong"}'), isNull);
      expect(parseHyperliquidMidsMessage('garbage'), isNull);
    });

    test('a candle message names its coin and interval', () {
      final all = lines('hyperliquid_ws.txt');
      final message = parseHyperliquidCandleMessage(
          all.firstWhere((l) => l.startsWith('{"channel":"candle"')))!;
      expect(message.coin, 'BTC');
      expect(message.interval, '1d');
      expect(message.candle.time, dayStart);
      expect(message.candle.open, 59334.0);
      for (final line
          in all.where((l) => !l.startsWith('{"channel":"candle"'))) {
        expect(parseHyperliquidCandleMessage(line), isNull, reason: line);
      }
      expect(parseHyperliquidCandleMessage('{"channel":"pong"}'), isNull);
    });

    test('subscription and ping messages', () {
      expect(jsonDecode(hyperliquidAllMidsSubscription), {
        'method': 'subscribe',
        'subscription': {'type': 'allMids'},
      });
      expect(jsonDecode(hyperliquidCandleSubscription('@107', '4h')), {
        'method': 'subscribe',
        'subscription': {'type': 'candle', 'coin': '@107', 'interval': '4h'},
      });
      expect(jsonDecode(hyperliquidPing), {'method': 'ping'});
    });
  });

  group('HyperliquidRepository HTTP', () {
    test('perpetual prices: catalog symbols with their mid prices', () async {
      final info = _Info();
      final repo =
          HyperliquidRepository(MarketKind.perpetual, client: info.client);
      final prices = await repo.fetchPrices();
      expect(prices['BTC'], 59461.5);
      expect(prices['kPEPE'], 0.003351);
      expect(prices, isNot(contains('MATIC')));
      expect(prices.keys.where((s) => s.startsWith('@') || s.contains('/')),
          isEmpty);
      // Every request was a JSON POST to the info endpoint.
      expect(info.requests, isNotEmpty);
      expect(info.problems, isEmpty);
    });

    test('spot prices are named BASE/QUOTE; the catalog loads once', () async {
      final info = _Info();
      final repo = HyperliquidRepository(MarketKind.spot, client: info.client);
      final prices = await repo.fetchPrices();
      expect(prices['HYPE/USDC'], 63.0795);
      expect(prices['PURR/USDC'], 0.0760315);
      expect(prices.keys.where((s) => s.startsWith('@')), isEmpty);
      await repo.fetchPrices();
      expect(info.ofType('spotMeta'), hasLength(1));
      expect(info.ofType('meta'), isEmpty);
      expect(info.ofType('allMids'), hasLength(2));
    });

    test('a failed catalog load is asked again on the next call', () async {
      final info = _Info(failCatalog: 1);
      final repo =
          HyperliquidRepository(MarketKind.perpetual, client: info.client);
      await expectLater(
        repo.fetchPrices(),
        throwsA(isA<MarketDataException>()
            .having((e) => e.statusCode, 'statusCode', 503)),
      );
      expect((await repo.fetchPrices())['BTC'], 59461.5);
      expect(info.ofType('meta'), hasLength(2));
    });

    test('candles: the snapshot request of every interval', () async {
      final now = dayStart.add(const Duration(hours: 7));
      const steps = {
        '15m': Duration(minutes: 15),
        '1h': Duration(hours: 1),
        '4h': Duration(hours: 4),
        '1d': Duration(days: 1),
        '1w': Duration(days: 7),
      };
      for (final MapEntry(key: interval, value: step) in steps.entries) {
        final info = _Info();
        final repo = HyperliquidRepository(MarketKind.spot,
            client: info.client, now: () => now);
        await repo.fetchCandles('HYPE/USDC', interval, limit: 300);
        final req =
            info.ofType('candleSnapshot').single['req'] as Map<String, dynamic>;
        expect(req, {
          'coin': '@107',
          'interval': interval,
          'startTime': now.subtract(step * 300).millisecondsSinceEpoch,
          'endTime': now.millisecondsSinceEpoch,
        });
      }
    });

    test('candles keep at most the limit, the newest ones', () async {
      final info = _Info();
      final repo =
          HyperliquidRepository(MarketKind.perpetual, client: info.client);
      final candles = await repo.fetchCandles('BTC', '15m', limit: 50);
      expect(candles, hasLength(50));
      expect(candles.last.time.millisecondsSinceEpoch, 1795934700000);
    });

    test('errors: unknown coin (500 null), connection failure, bad interval',
        () async {
      final info = _Info()..unknown.add('NOPE');
      final repo =
          HyperliquidRepository(MarketKind.perpetual, client: info.client);
      await expectLater(
        repo.fetchCandles('NOPE', '1d'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
            .having((e) => e.statusCode, 'statusCode', 500)),
      );
      final offline = HyperliquidRepository(MarketKind.perpetual,
          client: MockClient((_) async => throw http.ClientException('down')));
      await expectLater(
        offline.fetchPrices(),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
      expect(() => repo.fetchCandles('BTC', '3m'), throwsArgumentError);
    });

    test('day opens: today\'s daily candle, unknown and rejected left out',
        () async {
      final now = dayStart.add(const Duration(hours: 7));
      final info = _Info()..unknown.add('ETH');
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: info.client, now: () => now);
      final opens = await repo.fetchDayOpens({'BTC', 'ETH', 'NOTACOIN'});
      expect(opens.keys, ['BTC']);
      expect(opens['BTC']!.open, 59334.0);
      expect(opens['BTC']!.start, dayStart);
      final reqs = [
        for (final r in info.ofType('candleSnapshot'))
          r['req'] as Map<String, dynamic>,
      ];
      expect(reqs.map((r) => r['coin']), unorderedEquals(['BTC', 'ETH']));
      for (final r in reqs) {
        expect(r['interval'], '1d');
        expect(r['startTime'], dayStart.millisecondsSinceEpoch);
        expect(r['endTime'], now.millisecondsSinceEpoch);
      }
    });

    test('day opens ask at most 2 coins at once', () async {
      final info = _Info();
      final repo =
          HyperliquidRepository(MarketKind.perpetual, client: info.client);
      await repo.fetchDayOpens({'BTC', 'ETH', 'SOL', 'kPEPE', 'DOGE'});
      expect(info.ofType('candleSnapshot'), hasLength(5));
      expect(info.maxRunning, 2);
    });

    test(
        'day opens: when every coin fails, a network error wins over a '
        'rejection', () async {
      final info = _Info()..unknown.add('ETH');
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final req = body['req'];
        if (req is Map && req['coin'] == 'BTC') {
          throw http.ClientException('unreachable');
        }
        // The fake info endpoint answers the rest (a finalized request
        // cannot be sent twice: a copy goes).
        final copy = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..body = request.body;
        return http.Response.fromStream(await info.client.send(copy));
      }));
      for (final order in [
        ['BTC', 'ETH'],
        ['ETH', 'BTC'],
      ]) {
        await expectLater(
          repo.fetchDayOpens(order.toSet()),
          throwsA(isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
          reason: '$order',
        );
      }
    });

    test('day opens throw when no coin could be reached', () async {
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: MockClient((_) async => throw http.ClientException('down')));
      await expectLater(
        repo.fetchDayOpens({'BTC'}),
        throwsA(isA<MarketDataException>()),
      );
    });
  });

  group('HyperliquidRepository WebSocket', () {
    testWidgets(
        'prices: the catalog before one allMids subscription, '
        'only watched symbols, a ping every 30 s', (tester) async {
      final info = _Info();
      final uris = <Uri>[];
      final sockets = <_Socket>[];
      final repo = HyperliquidRepository(MarketKind.spot, client: info.client,
          connect: (uri) async {
        uris.add(uri);
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final events = <LiveEvent<PriceUpdate>>[];
      final sub =
          repo.watchPrices({'HYPE/USDC', 'NOPE/USDC'}).listen(events.add);
      await tester.pump();
      await tester.pump();
      expect(uris.single.toString(), 'wss://api.hyperliquid.xyz/ws');
      expect(info.ofType('spotMeta'), hasLength(1));
      expect(sockets.single.sent, [hyperliquidAllMidsSubscription]);

      for (final line in lines('hyperliquid_ws.txt')) {
        sockets.single.controller.add(line);
      }
      await tester.pump();
      final prices = [
        for (final e in events)
          if (e is LiveUpdate<PriceUpdate>) e.value,
      ];
      expect(prices, hasLength(1));
      expect(prices.single.symbol, 'HYPE/USDC');
      expect(prices.single.price, 63.0355);

      // The same mid again is not repeated.
      sockets.single.controller.add(lines('hyperliquid_ws.txt')
          .firstWhere((l) => l.startsWith('{"channel":"allMids"')));
      await tester.pump();
      expect(events.whereType<LiveUpdate<PriceUpdate>>(), hasLength(1));

      await tester.pump(const Duration(seconds: 30));
      expect(sockets.single.sent.last, hyperliquidPing);
      await sub.cancel();
    });

    testWidgets('prices of unknown symbols only: nothing is subscribed',
        (tester) async {
      final info = _Info();
      final sockets = <_Socket>[];
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: info.client, connect: (_) async {
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final sub = repo.watchPrices({'NOPE'}).listen((_) {});
      await tester.pump();
      await tester.pump();
      expect(sockets.single.sent, isEmpty);
      await sub.cancel();
    });

    testWidgets(
        'candles: the API coin subscribed; a later start closes the '
        'previous candle once', (tester) async {
      final info = _Info();
      final sockets = <_Socket>[];
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: info.client, connect: (_) async {
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final events = <LiveEvent<CandleUpdate>>[];
      final sub = repo.watchCandles('BTC', '1d').listen(events.add);
      await tester.pump();
      await tester.pump();
      expect(sockets.single.sent, [hyperliquidCandleSubscription('BTC', '1d')]);

      final btc = [
        for (final l in lines('hyperliquid_ws.txt'))
          if (l.contains('"s":"BTC"')) l,
      ];
      for (final line in btc) {
        sockets.single.controller.add(line);
      }
      // Another coin's or interval's candle is not ours.
      sockets.single.controller.add(lines('hyperliquid_ws.txt')
          .firstWhere((l) => l.contains('"s":"@107"')));
      await tester.pump();
      var updates = events.whereType<LiveUpdate<CandleUpdate>>().toList();
      expect(updates, hasLength(btc.length));
      expect(updates.every((u) => !u.value.closed), isTrue);
      expect(updates.every((u) => u.value.symbol == 'BTC'), isTrue);
      expect(updates.every((u) => u.value.interval == '1d'), isTrue);
      final last = updates.last.value.candle;

      final next = dayStart.add(const Duration(days: 1));
      String candle(DateTime t, String close) => jsonEncode({
            'channel': 'candle',
            'data': {
              't': t.millisecondsSinceEpoch,
              'T': t.millisecondsSinceEpoch + 86399999,
              's': 'BTC',
              'i': '1d',
              'o': close,
              'c': close,
              'h': close,
              'l': close,
              'v': '1.5',
              'n': 3,
            },
          });
      sockets.single.controller
        ..add(candle(next, '60000.0'))
        ..add(candle(next, '60010.0'));
      await tester.pump();
      updates = events.whereType<LiveUpdate<CandleUpdate>>().toList();
      final tail = updates.skip(btc.length).map((u) => u.value).toList();
      expect(tail, hasLength(3));
      expect(tail[0].closed, isTrue);
      expect(tail[0].candle.time, last.time);
      expect(tail[0].candle.close, last.close);
      expect(tail[1].closed, isFalse);
      expect(tail[1].candle.time, next);
      expect(tail[2].closed, isFalse);
      expect(tail[2].candle.close, 60010.0);
      await sub.cancel();
    });

    testWidgets('candles of an unknown coin: nothing is ever sent',
        (tester) async {
      final info = _Info();
      final sockets = <_Socket>[];
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: info.client, connect: (_) async {
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final sub = repo.watchCandles('NOPE', '15m').listen((_) {});
      await tester.pump();
      await tester.pump();
      expect(sockets.single.sent, isEmpty);
      await sub.cancel();
    });

    testWidgets(
        'a failed catalog load reports reconnecting and retries with backoff',
        (tester) async {
      final info = _Info(failCatalog: 1);
      final sockets = <_Socket>[];
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: info.client, connect: (_) async {
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final events = <LiveEvent<PriceUpdate>>[];
      final sub = repo.watchPrices({'BTC'}).listen(events.add);
      await tester.pump();
      await tester.pump();
      expect(
        events.whereType<LiveStatusChanged<PriceUpdate>>().last.status,
        LiveStatus.reconnecting,
      );
      expect(sockets.single.sent, isEmpty);
      expect(sockets.single.controller.isClosed, isTrue);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(sockets, hasLength(2));
      expect(sockets.last.sent, [hyperliquidAllMidsSubscription]);
      expect(
        events.whereType<LiveStatusChanged<PriceUpdate>>().last.status,
        LiveStatus.live,
      );
      expect(info.ofType('meta'), hasLength(2));
      await sub.cancel();
    });

    test('an empty set of symbols opens nothing', () async {
      var connects = 0;
      final repo = HyperliquidRepository(MarketKind.perpetual,
          client: _Info().client, connect: (_) async {
        connects++;
        return _Socket();
      });
      expect(await repo.watchPrices({}).toList(), isEmpty);
      expect(connects, 0);
    });
  });
}
