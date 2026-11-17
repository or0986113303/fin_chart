import 'package:fin_chart/data/binance_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _klinesBody = '''
[
  [1700000000000,"100.0","110.0","90.0","105.0","12.5",1700003599999,"0",1,"0","0","0"],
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
  test('parseKlines 解析 OHLCV 與時間', () {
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

  test('parsePrices 解析商品代碼與價格', () {
    expect(parsePrices(_pricesBody), {'BTCUSDT': 50000.10, 'ETHUSDT': 2500.5});
  });

  test('fetchCandles 帶入正確的查詢參數', () async {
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

  test('fetchPrices 取得所有報價', () async {
    final repo = BinanceRepository(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v3/ticker/price');
        return http.Response(_pricesBody, 200);
      }),
    );
    expect(await repo.fetchPrices(), containsPair('BTCUSDT', 50000.10));
  });

  test('非 200 回應拋出 MarketDataException', () async {
    final repo = BinanceRepository(
      client: MockClient(
        (request) async => http.Response('{"msg":"Invalid symbol."}', 400),
      ),
    );
    expect(
      repo.fetchCandles('NOPE', '1d'),
      throwsA(isA<MarketDataException>()),
    );
  });
}
