import 'dart:async';
import 'dart:convert';

import 'package:fin_chart/data/binance_repository.dart';
import 'package:fin_chart/data/live_connection.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _klinesBody = '''
[
  [1700000000000,"100.0","110.0","90.0","105.0","12.5",1700003599999,"0",1,"7.5","0","0"],
  [1700003600000,"105.0","108.0","99.5","101.25","8.0",1700007199999,"0",1,"0","0","0"]
]
''';

const _pricesBody = '''
[
  {"symbol":"BTCUSDT","price":"50000.10"},
  {"symbol":"ETHUSDT","price":"2500.5"}
]
''';

/// A `ticker/tradingDay?type=MINI` answer for two symbols (shape observed on
/// data-api.binance.vision on 2026-11-24).
const _tradingDayBody = '''
[
  {"symbol":"BTCUSDT","openPrice":"61270.92000000","highPrice":"61682.01000000","lowPrice":"59455.31000000","lastPrice":"60615.90000000","volume":"6080.60182000","quoteVolume":"368021363.18264480","openTime":1795478400000,"closeTime":1795564799999,"firstId":6903425930,"lastId":6904940475,"count":1514546},
  {"symbol":"ETHUSDT","openPrice":"1710.61000000","highPrice":"1721.88000000","lowPrice":"1669.00000000","lastPrice":"1707.34000000","volume":"82053.71440000","quoteVolume":"139425892.23203200","openTime":1795478400000,"closeTime":1795564799999,"firstId":4536497419,"lastId":4537203509,"count":706091}
]
''';

/// The answer for a single `symbol=` request: one object, not an array.
const _tradingDayObject =
    '{"symbol":"BTCUSDT","openPrice":"61270.92000000","openTime":1795478400000}';

void main() {
  test('parseKlines parses OHLCV and time', () {
    final candles = parseKlines(_klinesBody);
    expect(candles, hasLength(2));
    expect(candles[0].time.millisecondsSinceEpoch, 1700000000000);
    expect(candles[0].open, 100.0);
    expect(candles[0].high, 110.0);
    expect(candles[0].low, 90.0);
    expect(candles[0].close, 105.0);
    expect(candles[0].volume, 12.5);
    expect(candles[0].isBull, isTrue);
    expect(candles[1].isBull, isFalse);
  });

  test('parseKlines parses the taker buy volume (column 10)', () {
    final candles = parseKlines(_klinesBody);
    expect(candles[0].takerBuyVolume, 7.5);
    expect(candles[1].takerBuyVolume, 0);
  });

  test('taker buy volume is null when the row has too few columns', () {
    final candles = parseKlines(
      '[[1700000000000,"1","2","0.5","1.5","3",1700003599999]]',
    );
    expect(candles.single.volume, 3);
    expect(candles.single.takerBuyVolume, isNull);
  });

  test('parsePrices parses symbols and prices', () {
    expect(parsePrices(_pricesBody), {'BTCUSDT': 50000.10, 'ETHUSDT': 2500.5});
  });

  test('fetchCandles sends the expected query parameters', () async {
    late Uri requested;
    final repo = BinanceRepository(
      client: MockClient((request) async {
        requested = request.url;
        return http.Response(_klinesBody, 200);
      }),
    );

    final candles = await repo.fetchCandles('BTCUSDT', '1d', limit: 500);

    expect(candles, hasLength(2));
    expect(requested.host, 'data-api.binance.vision');
    expect(requested.path, '/api/v3/klines');
    expect(requested.queryParameters, {
      'symbol': 'BTCUSDT',
      'interval': '1d',
      'limit': '500',
    });
  });

  test('fetchPrices fetches all prices', () async {
    final repo = BinanceRepository(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v3/ticker/price');
        return http.Response(_pricesBody, 200);
      }),
    );
    expect(await repo.fetchPrices(), containsPair('BTCUSDT', 50000.10));
  });

  test('a non-200 response throws MarketDataException', () async {
    final repo = BinanceRepository(
      client: MockClient(
        (request) async => http.Response('{"msg":"Invalid symbol."}', 400),
      ),
    );
    await expectLater(
      repo.fetchCandles('NOPE', '1d'),
      throwsA(
        isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.detail, 'detail', '{"msg":"Invalid symbol."}'),
      ),
    );
  });

  test('a connection failure throws a network MarketDataException', () async {
    final repo = BinanceRepository(
      client: MockClient(
        (request) async => throw http.ClientException('Connection refused'),
      ),
    );
    await expectLater(
      repo.fetchPrices(),
      throwsA(
        isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)
            .having((e) => e.statusCode, 'statusCode', isNull)
            .having((e) => e.detail, 'detail', 'Connection refused'),
      ),
    );
  });

  group('parseDayOpens', () {
    test('parses an array and a single object', () {
      final opens = parseDayOpens(_tradingDayBody);
      expect(opens.keys, ['BTCUSDT', 'ETHUSDT']);
      expect(opens['BTCUSDT']!.open, 61270.92);
      expect(opens['BTCUSDT']!.start, DateTime.utc(2026, 11, 24));
      expect(opens['BTCUSDT']!.start.isUtc, isTrue);
      expect(
        parseDayOpens(_tradingDayObject).keys,
        ['BTCUSDT'],
      );
    });

    test('symbols come out in upper case', () {
      final body = _tradingDayObject.replaceFirst('BTCUSDT', 'btcusdt');
      expect(parseDayOpens(body).keys, ['BTCUSDT']);
    });

    test('skips entries without a valid symbol, open or open time', () {
      const body = '['
          '{"openPrice":"1.0","openTime":1795478400000},'
          '{"symbol":"A","openPrice":"0","openTime":1795478400000},'
          '{"symbol":"B","openPrice":"-1","openTime":1795478400000},'
          '{"symbol":"C","openPrice":"x","openTime":1795478400000},'
          '{"symbol":"D","openPrice":2.0,"openTime":1795478400000},'
          '{"symbol":"E","openPrice":"2.0","openTime":"1795478400000"},'
          '{"symbol":"F","openPrice":"2.0"},'
          '{"symbol":"G","openPrice":"2.0","openTime":1795478400000}'
          ']';
      expect(parseDayOpens(body).keys, ['G']);
    });
  });

  group('fetchDayOpens', () {
    late List<Uri> requests;

    /// Answers every request for one symbol with [_tradingDayObject] for
    /// that symbol, and batches with one entry per requested symbol.
    http.Response answer(http.Request request, {Set<String> bad = const {}}) {
      requests.add(request.url);
      final query = request.url.queryParameters;
      final single = query['symbol'];
      final symbols = single != null
          ? [single]
          : (jsonDecode(query['symbols']!) as List<dynamic>).cast<String>();
      if (symbols.any(bad.contains)) {
        return http.Response('{"code":-1121,"msg":"Invalid symbol."}', 400);
      }
      final items = [
        for (final s in symbols)
          '{"symbol":"$s","openPrice":"10.5","openTime":1795478400000}',
      ];
      return http.Response(
          single != null ? items.single : '[${items.join(',')}]', 200);
    }

    setUp(() => requests = []);

    test('asks for the trading day of all symbols in one request', () async {
      final repo = BinanceRepository(
        client: MockClient((request) async => answer(request)),
      );
      final opens = await repo.fetchDayOpens({'BTCUSDT', 'ETHUSDT'});
      expect(opens.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      final uri = requests.single;
      expect(uri.host, 'data-api.binance.vision');
      expect(uri.path, '/api/v3/ticker/tradingDay');
      expect(uri.queryParameters['type'], 'MINI');
      expect(
        jsonDecode(uri.queryParameters['symbols']!),
        unorderedEquals(['BTCUSDT', 'ETHUSDT']),
      );
    });

    test('150 symbols are asked in chunks of 100 and 50', () async {
      final repo = BinanceRepository(
        client: MockClient((request) async => answer(request)),
      );
      final symbols = {for (var i = 0; i < 150; i++) 'S${i}USDT'};
      final opens = await repo.fetchDayOpens(symbols);
      expect(opens, hasLength(150));
      expect(
        [
          for (final uri in requests)
            (jsonDecode(uri.queryParameters['symbols']!) as List).length,
        ],
        [100, 50],
      );
    });

    test('a rejected chunk is asked symbol by symbol, bad ones left out',
        () async {
      final repo = BinanceRepository(
        client: MockClient(
          (request) async => answer(request, bad: {'GONEUSDT'}),
        ),
      );
      final opens =
          await repo.fetchDayOpens({'BTCUSDT', 'GONEUSDT', 'ETHUSDT'});
      expect(opens.keys, unorderedEquals(['BTCUSDT', 'ETHUSDT']));
      expect(requests, hasLength(4));
      expect(
        [for (final uri in requests.skip(1)) uri.queryParameters['symbol']],
        unorderedEquals(['BTCUSDT', 'GONEUSDT', 'ETHUSDT']),
      );
    });

    test('every symbol rejected throws the status error', () async {
      final repo = BinanceRepository(
        client: MockClient(
          (request) async => answer(request, bad: {'AUSDT', 'BUSDT'}),
        ),
      );
      await expectLater(
        repo.fetchDayOpens({'AUSDT', 'BUSDT'}),
        throwsA(
          isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.status),
        ),
      );
    });

    test('a network error throws without retrying', () async {
      final repo = BinanceRepository(
        client: MockClient((request) async {
          requests.add(request.url);
          throw http.ClientException('Connection refused');
        }),
      );
      await expectLater(
        repo.fetchDayOpens({'BTCUSDT', 'ETHUSDT'}),
        throwsA(
          isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network),
        ),
      );
      expect(requests, hasLength(1));
    });

    test('an empty set sends no request', () async {
      final repo = BinanceRepository(
        client: MockClient((request) async => answer(request)),
      );
      expect(await repo.fetchDayOpens({}), isEmpty);
      expect(requests, isEmpty);
    });
  });

  group('live streams', () {
    late List<Uri> uris;
    late StreamController<String> messages;
    late BinanceRepository repo;

    setUp(() {
      uris = [];
      messages = StreamController<String>();
      repo = BinanceRepository(
        client: MockClient((request) async => http.Response('[]', 200)),
        connect: (uri) async {
          uris.add(uri);
          return _TestSocket(messages.stream);
        },
      );
    });

    test('watchCandles connects to the kline stream and parses messages',
        () async {
      final events = <LiveEvent<CandleUpdate>>[];
      final sub = repo.watchCandles('BTCUSDT', '1h').listen(events.add);
      await pumpEventQueue();
      expect(
        uris.single.toString(),
        'wss://data-stream.binance.vision/stream?streams=btcusdt@kline_1h',
      );
      messages.add(_klineMessage);
      await pumpEventQueue();
      final update = events.whereType<LiveUpdate<CandleUpdate>>().single.value;
      expect(update.symbol, 'BTCUSDT');
      expect(update.interval, '1h');
      expect(update.candle.close, 105.5);
      await sub.cancel();
    });

    test('watchPrices connects to one miniTicker stream per symbol', () async {
      final events = <LiveEvent<PriceUpdate>>[];
      final sub = repo.watchPrices({'BTCUSDT', 'ETHUSDT'}).listen(events.add);
      await pumpEventQueue();
      expect(
        uris.single.toString(),
        'wss://data-stream.binance.vision/stream'
        '?streams=btcusdt@miniTicker/ethusdt@miniTicker',
      );
      messages.add(_miniTickerMessage);
      await pumpEventQueue();
      final update = events.whereType<LiveUpdate<PriceUpdate>>().single.value;
      expect(update.symbol, 'ETHUSDT');
      expect(update.price, 2500.5);
      await sub.cancel();
    });

    test('a watchlist of 50 symbols uses one connection (SC-005)', () async {
      final symbols = {for (var i = 0; i < 50; i++) 'SYM${i}USDT'};
      final sub = repo.watchPrices(symbols).listen((_) {});
      await pumpEventQueue();
      final streams = uris.single.queryParameters['streams']!.split('/');
      expect(streams, hasLength(50));
      expect(streams, contains('sym49usdt@miniTicker'));
      await sub.cancel();
    });

    test('watchPrices with no symbols opens no connection', () async {
      final events = await repo.watchPrices({}).toList();
      expect(events, isEmpty);
      expect(uris, isEmpty);
    });
  });
}

const _miniTickerMessage = '{"stream":"ethusdt@miniTicker","data":'
    '{"e":"24hrMiniTicker","E":1700000123456,"s":"ETHUSDT","c":"2500.50"}}';

const _klineMessage = '{"stream":"btcusdt@kline_1h","data":{"e":"kline",'
    '"E":1700000123456,"s":"BTCUSDT","k":{"t":1700000000000,'
    '"T":1700003599999,"s":"BTCUSDT","i":"1h","o":"100.00","c":"105.50",'
    '"h":"110.00","l":"90.25","v":"12.5","x":false,"V":"7.5"}}}';

class _TestSocket implements LiveSocket {
  _TestSocket(this.messages);

  @override
  final Stream<String> messages;

  @override
  Future<void> close() async {}
}
