import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/data/bybit_repository.dart';
import 'package:fin_chart/data/bybit_stream.dart';
import 'package:fin_chart/data/live_connection.dart';
import 'package:fin_chart/data/market_repository.dart';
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

String klineBody(List<List<Object>> rows, {int retCode = 0}) => jsonEncode({
      'retCode': retCode,
      'retMsg': retCode == 0 ? 'OK' : 'Not supported symbols',
      'result': {
        'list': [
          for (final r in rows) [for (final v in r) '$v'],
        ],
      },
    });

void main() {
  group('parseBybitTickers', () {
    test('every spot pair with its last price', () {
      final prices = parseBybitTickers(fixture('bybit_spot_tickers.json'));
      final list = ((jsonDecode(fixture('bybit_spot_tickers.json'))
              as Map<String, dynamic>)['result']
          as Map<String, dynamic>)['list'] as List;
      expect(prices, hasLength(list.length));
      expect(prices['KASUSDT'], greaterThan(0));
      expect(prices['BTCUSDT'], greaterThan(1000));
    });

    test('linear perpetuals only: dated futures (with "-") are left out', () {
      final prices = parseBybitTickers(fixture('bybit_linear_tickers.json'));
      expect(prices.keys.where((s) => s.contains('-')), isEmpty);
      expect(prices, contains('BTCUSDT'));
      expect(prices, contains('AAVEPERP'));
      expect(fixture('bybit_linear_tickers.json'), contains('BTCUSDT-04DEC26'));
    });

    test('a rejected answer (retCode other than 0) is a status error', () {
      expect(
        () => parseBybitTickers('{"retCode":10001,"retMsg":"bad","result":{}}'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
            .having((e) => e.statusCode, 'statusCode', 200)),
      );
    });
  });

  group('parseBybitKlines', () {
    test('newest-first rows come back oldest first', () {
      final candles =
          parseBybitKlines(fixture('bybit_linear_kline_btcusdt_240.json'));
      expect(candles, hasLength(1000));
      for (var i = 1; i < candles.length; i++) {
        expect(candles[i].time.isAfter(candles[i - 1].time), isTrue);
      }
      final last = candles.last;
      expect(last.time,
          DateTime.fromMillisecondsSinceEpoch(1795924800000, isUtc: true));
      expect(last.open, 59265.1);
      expect(last.high, 59603.5);
      expect(last.low, 59229.8);
      expect(last.close, 59486.4);
      expect(last.volume, 2948.631);
      expect(last.takerBuyVolume, isNull);
    });

    test('a spot daily answer', () {
      final candles =
          parseBybitKlines(fixture('bybit_spot_kline_kasusdt_d.json'));
      expect(candles, hasLength(3));
      expect(candles.last.open, 0.02597);
    });
  });

  group('stream messages', () {
    test('a spot ticker snapshot is a price', () {
      final update =
          parseBybitTickerMessage(lines('bybit_ws_spot.txt').firstWhere(
        (l) => l.contains('"topic":"tickers.KASUSDT"'),
      ))!;
      expect(update.symbol, 'KASUSDT');
      expect(update.price, 0.02585);
    });

    test('a delta without lastPrice is skipped, one with it is a price', () {
      final deltas = lines('bybit_ws_linear.txt')
          .where((l) => l.contains('"type":"delta"'))
          .toList();
      expect(deltas, isNotEmpty);
      for (final d in deltas) {
        expect(parseBybitTickerMessage(d), isNull);
      }
      final withPrice = parseBybitTickerMessage(
        '{"topic":"tickers.BTCUSDT","type":"delta",'
        '"data":{"symbol":"BTCUSDT","lastPrice":"59500.5"}}',
      )!;
      expect(withPrice.symbol, 'BTCUSDT');
      expect(withPrice.price, 59500.5);
    });

    test('acknowledgements, pongs, klines and garbage are skipped', () {
      for (final m in [
        lines('bybit_ws_spot.txt').first,
        '{"success":false,"ret_msg":"error:handler not found,topic:tickers.NOPEUSDT","op":"subscribe"}',
        '{"success":true,"ret_msg":"pong","op":"ping"}',
        lines('bybit_ws_spot.txt').firstWhere((l) => l.contains('kline.')),
        'not json',
        '[]',
      ]) {
        expect(parseBybitTickerMessage(m), isNull, reason: m);
      }
    });

    test('a kline message is the newest candle of its interval', () {
      final update = parseBybitKlineMessage(
        lines('bybit_ws_spot.txt').firstWhere((l) => l.contains('kline.60.')),
      )!;
      expect(update.symbol, 'KASUSDT');
      expect(update.interval, '1h');
      expect(update.candle.time,
          DateTime.fromMillisecondsSinceEpoch(1795932000000, isUtc: true));
      expect(update.candle.close, 0.02585);
      expect(update.candle.volume, 148213.53);
      expect(update.closed, isFalse);
    });

    test('confirm marks a finished candle; every interval maps back', () {
      for (final (code, interval) in [
        ('15', '15m'),
        ('60', '1h'),
        ('240', '4h'),
        ('D', '1d'),
        ('W', '1w'),
      ]) {
        final update = parseBybitKlineMessage(
          '{"topic":"kline.$code.BTCUSDT","type":"snapshot","data":[{"start":1795932000000,'
          '"open":"1","close":"2","high":"3","low":"0.5","volume":"9","confirm":true}]}',
        )!;
        expect(update.interval, interval);
        expect(update.closed, isTrue);
      }
      expect(
        parseBybitKlineMessage(
            '{"topic":"kline.5.BTCUSDT","data":[{"start":1,"open":"1","close":"1","high":"1","low":"1","volume":"1","confirm":false}]}'),
        isNull,
        reason: 'an interval the app does not offer',
      );
      expect(parseBybitKlineMessage(lines('bybit_ws_spot.txt')[2]), isNull);
    });
  });

  group('BybitRepository HTTP', () {
    test('prices come from tickers of its category', () async {
      Uri? asked;
      final repo = BybitRepository(
        'linear',
        client: MockClient((req) async {
          asked = req.url;
          return http.Response(fixture('bybit_linear_tickers.json'), 200);
        }),
      );
      final prices = await repo.fetchPrices();
      expect(asked.toString(),
          'https://api.bybit.com/v5/market/tickers?category=linear');
      expect(prices['BTCUSDT'], greaterThan(1000));
    });

    test('candles ask for the interval code and the limit', () async {
      final asked = <Uri>[];
      final repo = BybitRepository(
        'spot',
        client: MockClient((req) async {
          asked.add(req.url);
          return http.Response(fixture('bybit_spot_kline_kasusdt_d.json'), 200);
        }),
      );
      for (final iv in ['15m', '1h', '4h', '1d', '1w']) {
        await repo.fetchCandles('KASUSDT', iv, limit: 3);
      }
      expect([for (final u in asked) u.queryParameters['interval']],
          ['15', '60', '240', 'D', 'W']);
      expect(asked.first.path, '/v5/market/kline');
      expect(asked.first.queryParameters, containsPair('category', 'spot'));
      expect(asked.first.queryParameters, containsPair('symbol', 'KASUSDT'));
      expect(asked.first.queryParameters, containsPair('limit', '3'));
      expect(
        () => repo.fetchCandles('KASUSDT', '2h'),
        throwsArgumentError,
      );
    });

    test('errors: HTTP status, connection failure, rejected body', () async {
      Future<Object?> failure(http.Response Function() answer) async {
        final repo =
            BybitRepository('spot', client: MockClient((_) async => answer()));
        try {
          await repo.fetchPrices();
        } on MarketDataException catch (e) {
          return e;
        }
        return null;
      }

      final forbidden = await failure(() => http.Response('blocked', 403));
      expect(
          forbidden,
          isA<MarketDataException>()
              .having((e) => e.statusCode, 'statusCode', 403));
      final rejected = await failure(
          () => http.Response('{"retCode":10001,"retMsg":"bad"}', 200));
      expect(
          rejected,
          isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.status));

      final offline = BybitRepository('spot',
          client: MockClient((_) => throw http.ClientException('offline')));
      await expectLater(
        offline.fetchPrices(),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
    });

    test('day opens: the daily candle of each symbol, a rejected one left out',
        () async {
      final asked = <String>[];
      final repo = BybitRepository(
        'spot',
        client: MockClient((req) async {
          final symbol = req.url.queryParameters['symbol']!;
          asked.add(symbol);
          expect(req.url.queryParameters['interval'], 'D');
          expect(req.url.queryParameters['limit'], '1');
          if (symbol == 'NOPEUSDT') {
            return http.Response(klineBody([], retCode: 10001), 200);
          }
          return http.Response(
              klineBody([
                [1795910400000, 0.02597, 0.026, 0.0258, 0.0259, 100, 2]
              ]),
              200);
        }),
      );
      final opens = await repo.fetchDayOpens({'KASUSDT', 'NOPEUSDT'});
      expect(asked.toSet(), {'KASUSDT', 'NOPEUSDT'});
      expect(opens.keys, ['KASUSDT']);
      expect(opens['KASUSDT']!.open, 0.02597);
      expect(opens['KASUSDT']!.start,
          DateTime.fromMillisecondsSinceEpoch(1795910400000, isUtc: true));
      expect(await repo.fetchDayOpens({}), isEmpty);
    });

    test('day opens ask at most 4 symbols at once', () async {
      var running = 0;
      var most = 0;
      final repo = BybitRepository(
        'spot',
        client: MockClient((req) async {
          running++;
          most = running > most ? running : most;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          running--;
          return http.Response(
              klineBody([
                [1795910400000, 1, 1, 1, 1, 1, 1]
              ]),
              200);
        }),
      );
      final opens =
          await repo.fetchDayOpens({for (var i = 0; i < 10; i++) 'S${i}USDT'});
      expect(opens, hasLength(10));
      expect(most, 4);
    });

    test(
        'day opens: when every symbol fails, a network error wins over a '
        'rejection', () async {
      final repo = BybitRepository('linear', client: MockClient((r) async {
        if (r.url.queryParameters['symbol'] == 'BTCUSDT') {
          throw http.ClientException('unreachable');
        }
        return http.Response(klineBody(const [], retCode: 10001), 200);
      }));
      for (final order in [
        ['BTCUSDT', 'NOSUCHUSDT'],
        ['NOSUCHUSDT', 'BTCUSDT'],
      ]) {
        await expectLater(
          repo.fetchDayOpens(order.toSet()),
          throwsA(isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
          reason: '$order',
        );
      }
    });

    test('day opens throw when no symbol could be reached', () async {
      final repo = BybitRepository('spot',
          client: MockClient((_) => throw http.ClientException('offline')));
      await expectLater(
        repo.fetchDayOpens({'KASUSDT', 'BTCUSDT'}),
        throwsA(isA<MarketDataException>()),
      );
    });
  });

  group('BybitRepository WebSocket', () {
    testWidgets('prices: one subscribe message per topic and a ping every 20 s',
        (tester) async {
      final uris = <Uri>[];
      final sockets = <_Socket>[];
      final repo = BybitRepository('spot', connect: (uri) async {
        uris.add(uri);
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final events = <LiveEvent<PriceUpdate>>[];
      final sub = repo.watchPrices({'KASUSDT', 'BTCUSDT'}).listen(events.add);
      await tester.pump();
      expect(uris.single.toString(), 'wss://stream.bybit.com/v5/public/spot');
      final sent = [for (final m in sockets.single.sent) jsonDecode(m)];
      expect(
          sent,
          unorderedEquals([
            {
              'op': 'subscribe',
              'args': ['tickers.KASUSDT']
            },
            {
              'op': 'subscribe',
              'args': ['tickers.BTCUSDT']
            },
          ]));

      for (final line in lines('bybit_ws_spot.txt')) {
        sockets.single.controller.add(line);
      }
      await tester.pump();
      final prices = [
        for (final e in events)
          if (e is LiveUpdate<PriceUpdate>) e.value.symbol,
      ];
      expect(prices.toSet(), {'KASUSDT', 'BTCUSDT'});

      await tester.pump(const Duration(seconds: 20));
      expect(sockets.single.sent.last, '{"op":"ping"}');

      // A reconnect subscribes every topic again.
      await sockets.single.controller.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(sockets, hasLength(2));
      expect(
          [for (final m in sockets.last.sent) jsonDecode(m)],
          unorderedEquals([
            {
              'op': 'subscribe',
              'args': ['tickers.KASUSDT']
            },
            {
              'op': 'subscribe',
              'args': ['tickers.BTCUSDT']
            },
          ]));
      await sub.cancel();
    });

    testWidgets('candles subscribe to the kline topic of the interval',
        (tester) async {
      final uris = <Uri>[];
      final sockets = <_Socket>[];
      final repo = BybitRepository('linear', connect: (uri) async {
        uris.add(uri);
        final s = _Socket();
        sockets.add(s);
        return s;
      });
      final events = <LiveEvent<CandleUpdate>>[];
      final sub = repo.watchCandles('BTCUSDT', '15m').listen(events.add);
      await tester.pump();
      expect(uris.single.toString(), 'wss://stream.bybit.com/v5/public/linear');
      expect(sockets.single.sent,
          ['{"op":"subscribe","args":["kline.15.BTCUSDT"]}']);
      sockets.single.controller.add(lines('bybit_ws_linear.txt')
          .firstWhere((l) => l.contains('kline.15.')));
      await tester.pump();
      final update = events.whereType<LiveUpdate<CandleUpdate>>().single.value;
      expect(update.symbol, 'BTCUSDT');
      expect(update.interval, '15m');
      await sub.cancel();
    });

    test('an empty set of symbols opens nothing', () async {
      var connects = 0;
      final repo = BybitRepository('spot', connect: (_) async {
        connects++;
        return _Socket();
      });
      expect(await repo.watchPrices({}).toList(), isEmpty);
      expect(connects, 0);
    });
  });
}
