import 'dart:async';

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
