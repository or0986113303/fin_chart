import 'package:fin_chart/data/coin_metrics_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/mvrv_day.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A catalog answer (shape observed on community-api.coinmetrics.io on
/// 2026-11-26, shortened): btc and eth have daily MVRV, xyz only hourly,
/// abc another metric.
const _catalogBody = '''
{"data":[
  {"asset":"btc","metrics":[{"metric":"CapMVRVCur","frequencies":[{"frequency":"1d","min_time":"2010-07-18T00:00:00.000000000Z","community":true}]}]},
  {"asset":"eth","metrics":[{"metric":"CapMVRVCur","frequencies":[{"frequency":"1d","community":true}]}]},
  {"asset":"xyz","metrics":[{"metric":"CapMVRVCur","frequencies":[{"frequency":"1h"}]}]},
  {"asset":"abc","metrics":[{"metric":"PriceUSD","frequencies":[{"frequency":"1d"}]}]},
  {"metrics":[]}
]}
''';

/// A values answer (shape observed on 2026-11-26): out of order, one row
/// without MVRV, one with a zero market value, one unreadable time.
const _daysBody = '''
{"data":[
  {"asset":"btc","time":"2026-11-25T00:00:00.000000000Z","CapMVRVCur":"1.13609703850095444","CapMrktCurUSD":"1212426296365.847871016205473812"},
  {"asset":"btc","time":"2026-11-23T00:00:00.000000000Z","CapMVRVCur":"1.152413076962093537","CapMrktCurUSD":"1232196002070.019222335749597584"},
  {"asset":"btc","time":"2026-11-24T00:00:00.000000000Z","CapMrktCurUSD":"1202801023351.966130850436770874"},
  {"asset":"btc","time":"2026-11-22T00:00:00.000000000Z","CapMVRVCur":"1.1","CapMrktCurUSD":"0"},
  {"asset":"btc","time":"yesterday","CapMVRVCur":"1.1","CapMrktCurUSD":"5"}
]}
''';

const _forbiddenBody = '{"error":{"type":"forbidden","message":"Requested '
    'metric \'CapRealUSD\' with frequency \'1d\' for asset \'btc\' is not '
    'available with supplied credentials."}}';

const _base = 'https://onchain.test/v4';

String _row(String day) => '{"asset":"btc","time":"${day}T00:00:00.000000000Z",'
    '"CapMVRVCur":"1.5","CapMrktCurUSD":"100"}';

void main() {
  group('parseMvrvAssets', () {
    test('keeps the assets with daily CapMVRVCur', () {
      expect(parseMvrvAssets(_catalogBody), {'btc', 'eth'});
    });

    test('a malformed body throws a FormatException', () {
      expect(() => parseMvrvAssets('not json'), throwsFormatException);
      expect(() => parseMvrvAssets('{"data":5}'), throwsFormatException);
    });
  });

  group('parseMvrvDays', () {
    test('reads decimal strings, sorts by day and skips unreadable rows', () {
      final days = parseMvrvDays(_daysBody);
      expect(days.map((d) => d.day), [
        DateTime.utc(2026, 11, 23),
        DateTime.utc(2026, 11, 25),
      ]);
      expect(days.first.marketValue, closeTo(1232196002070.019, 1e-3));
      expect(days.first.mvrv, closeTo(1.152413076962093537, 1e-15));
      expect(days.last.day.isUtc, isTrue);
    });

    test('a malformed body throws a FormatException', () {
      expect(() => parseMvrvDays('not json'), throwsFormatException);
      expect(() => parseMvrvDays('{"data":"x"}'), throwsFormatException);
      expect(() => parseMvrvDays('[]'), throwsFormatException);
    });

    test('an empty data list gives no days', () {
      expect(parseMvrvDays('{"data":[]}'), isEmpty);
    });
  });

  group('CoinMetricsRepository', () {
    test('asks the catalog for daily MVRV', () async {
      final asked = <Uri>[];
      final repo = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((request) async {
          asked.add(request.url);
          return http.Response(_catalogBody, 200);
        }),
      );
      expect(await repo.fetchMvrvAssets(), {'btc', 'eth'});
      expect(asked.single.toString(), startsWith('$_base/catalog-v2/'));
      expect(asked.single.path, '/v4/catalog-v2/asset-metrics');
      expect(asked.single.queryParameters, {
        'metrics': 'CapMVRVCur',
        'page_size': '1000',
      });
    });

    test('asks for the whole daily history of one asset', () async {
      final asked = <Uri>[];
      final repo = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((request) async {
          asked.add(request.url);
          return http.Response(_daysBody, 200);
        }),
      );
      final days = await repo.fetchMvrvDays('btc');
      expect(days, hasLength(2));
      expect(asked.single.path, '/v4/timeseries/asset-metrics');
      expect(asked.single.queryParameters, {
        'assets': 'btc',
        'metrics': 'CapMrktCurUSD,CapMVRVCur',
        'frequency': '1d',
        'page_size': '10000',
        'start_time': '2009-01-01',
      });
    });

    test('follows next_page_url on the same service', () async {
      var calls = 0;
      final repo = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((request) async {
          calls++;
          if (calls == 1) {
            return http.Response(
              '{"data":[${_row('2024-01-02')}],'
              '"next_page_url":"$_base/timeseries/asset-metrics?page=2"}',
              200,
            );
          }
          expect(
              request.url.toString(), '$_base/timeseries/asset-metrics?page=2');
          return http.Response('{"data":[${_row('2024-01-01')}]}', 200);
        }),
      );
      final days = await repo.fetchMvrvDays('btc');
      expect(calls, 2);
      expect(days.map((d) => d.day),
          [DateTime.utc(2024), DateTime.utc(2024, 1, 2)]);
    });

    test('stops after 10 pages and never follows another host', () async {
      var calls = 0;
      final endless = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((request) async {
          calls++;
          return http.Response(
            '{"data":[${_row('2024-01-${(calls).toString().padLeft(2, '0')}')}],'
            '"next_page_url":"$_base/timeseries/asset-metrics?page=${calls + 1}"}',
            200,
          );
        }),
      );
      expect(await endless.fetchMvrvDays('btc'), hasLength(10));
      expect(calls, 10);

      var foreign = 0;
      final elsewhere = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((request) async {
          foreign++;
          return http.Response(
            '{"data":[${_row('2024-01-01')}],'
            '"next_page_url":"https://other.test/v4/x"}',
            200,
          );
        }),
      );
      expect(await elsewhere.fetchMvrvDays('btc'), hasLength(1));
      expect(foreign, 1);
    });

    test('an error status becomes a status error', () async {
      final repo = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((_) async => http.Response(_forbiddenBody, 403)),
      );
      await expectLater(
        repo.fetchMvrvDays('btc'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.status)
            .having((e) => e.statusCode, 'statusCode', 403)),
      );
    });

    test('a transport error or a malformed body is a network error', () async {
      final down = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((_) async => throw http.ClientException('down')),
      );
      await expectLater(
        down.fetchMvrvAssets(),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
      final garbled = CoinMetricsRepository(
        baseUrl: _base,
        client: MockClient((_) async => http.Response('<html>', 200)),
      );
      await expectLater(
        garbled.fetchMvrvDays('btc'),
        throwsA(isA<MarketDataException>()
            .having((e) => e.kind, 'kind', MarketDataErrorKind.network)),
      );
    });

    test('the default service is the Coin Metrics Community API', () {
      expect(CoinMetricsRepository().baseUrl,
          'https://community-api.coinmetrics.io/v4');
      expect(MvrvDay.isValidValue(1), isTrue);
    });
  });
}
