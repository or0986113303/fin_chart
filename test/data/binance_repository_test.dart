import 'package:fin_chart/data/binance_repository.dart';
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
}
