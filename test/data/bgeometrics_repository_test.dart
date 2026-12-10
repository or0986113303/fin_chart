import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/data/bgeometrics_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Answers recorded from api.bitcoin-data.com on 2026-12-10 with
/// `?startday=2026-10-11` (029 T001).
String _fixture(String name) =>
    File('test/data/fixtures/bgeometrics_$name.json').readAsStringSync();

/// The fixture names of the balance series, in `balancePaths` order.
const _balanceFixtures = [
  'coins_addr_1',
  'coins_addr_10-1',
  'coins_addr_100-10',
  'coins_addr_1K-100',
  'coins_addr_10K-1K',
  'coins_addr_10K',
];

/// The raw rows of a fixture.
List<Map<String, dynamic>> _raw(String name) => [
      for (final row in jsonDecode(_fixture(name)) as List<dynamic>)
        row as Map<String, dynamic>,
    ];

/// A raw decimal string or number as a double.
double _num(Object? value) =>
    value is num ? value.toDouble() : double.parse(value as String);

DateTime _day(String d) => DateTime.parse('${d}T00:00:00Z');

const _base = 'https://holders.test/v1';

/// The parsed values of a raw row's one value field.
double _valueOf(Map<String, dynamic> row) => _num(
    row.entries.firstWhere((e) => e.key != 'd' && e.key != 'unixTs').value);

void main() {
  group('parseHodlWaves', () {
    test('every recorded day equals the band sums as published (V1, SC-001)',
        () {
      final raw = _raw('hodl_waves');
      final days = parseHodlWaves(_fixture('hodl_waves'));
      expect(days, hasLength(raw.length));
      expect(days.first.day, DateTime.utc(2026, 10, 11));
      expect(days.last.day, DateTime.utc(2026, 12, 8));
      for (var i = 0; i < raw.length; i++) {
        var old = 0.0;
        for (final band in [
          'age_1y_2y',
          'age_2y_3y',
          'age_3y_4y',
          'age_4y_5y',
          'age_5y_7y',
          'age_7y_10y',
          'age_10y',
        ]) {
          old += _num(raw[i][band]);
        }
        var young = 0.0;
        for (final band in [
          'age_0d_1d',
          'age_1d_1w',
          'age_1w_1m',
          'age_1m_3m',
          'age_3m_6m',
          'age_6m_1y',
        ]) {
          young += _num(raw[i][band]);
        }
        expect(days[i].day, _day(raw[i]['d'] as String));
        expect(days[i].values, [old, young], reason: raw[i]['d'] as String);
      }
    });

    test('the groups split the supply at one year', () {
      final day = parseHodlWaves(_fixture('hodl_waves')).last;
      // 2026-12-08: about 13.2 M BTC held a year or more, 6.9 M less
      // (sums of the recorded bands worked out by hand).
      expect(day.values[0], closeTo(13180395.8, 1));
      expect(day.values[1], closeTo(6942345.9, 1));
    });

    test('rows with a missing or unreadable band or day are left out', () {
      final full = _raw('hodl_waves').first;
      final missing = Map.of(full)..remove('age_10y');
      final unreadable = Map.of(full)
        ..['d'] = '2026-10-12'
        ..['age_1d_1w'] = 'n/a';
      final negative = Map.of(full)
        ..['d'] = '2026-10-13'
        ..['age_1y_2y'] = '-1';
      final badDay = Map.of(full)..['d'] = '2026-02-30';
      final body = jsonEncode([missing, unreadable, negative, badDay, full]);
      expect(parseHodlWaves(body).map((d) => d.day), [_day('2026-10-11')]);
    });

    test('days come out ascending', () {
      final raw = _raw('hodl_waves').take(3).toList().reversed.toList();
      final days = parseHodlWaves(jsonEncode(raw));
      expect(days.map((d) => d.day), [
        _day('2026-10-11'),
        _day('2026-10-12'),
        _day('2026-10-13'),
      ]);
    });

    test('a body that is not a JSON list is a MarketDataException', () {
      for (final body in ['not json', '{"error":"x"}', '5']) {
        expect(() => parseHodlWaves(body), throwsA(isA<MarketDataException>()),
            reason: body);
      }
    });
  });

  group('parseSingleSeries', () {
    test('reads decimal strings (coins-addr) on every recorded day', () {
      final raw = _raw('coins_addr_1');
      final series = parseSingleSeries(_fixture('coins_addr_1'));
      expect(series, hasLength(raw.length));
      for (final row in raw) {
        expect(series[_day(row['d'] as String)], _num(row['coinsAddr1btc']));
      }
    });

    test('reads numbers (eth-supply) on every recorded day', () {
      final raw = _raw('eth_supply');
      final series = parseSingleSeries(_fixture('eth_supply'));
      expect(series, hasLength(raw.length));
      expect(series[_day('2026-12-02')], 122063617.8159594);
    });

    test('delayed and message are ignored', () {
      const body = '[{"d":"2026-12-09","unixTs":1796774400,"ethSupply":5.5,'
          '"delayed":true,"message":"Real-time data requires a subscription"}]';
      expect(parseSingleSeries(body), {_day('2026-12-09'): 5.5});
    });

    test('rows with no value field, two, or a bad value are left out', () {
      const body = '['
          '{"d":"2026-12-01","unixTs":"1"},'
          '{"d":"2026-12-02","unixTs":"1","a":"1","b":"2"},'
          '{"d":"2026-12-03","unixTs":"1","a":"-3"},'
          '{"d":"2026-12-04","unixTs":"1","a":"x"},'
          '{"d":"2026-12-05","unixTs":"1","a":null},'
          '{"d":"bad","unixTs":"1","a":"1"},'
          '7,'
          '{"d":"2026-12-06","unixTs":"1","a":"0"}'
          ']';
      expect(parseSingleSeries(body), {_day('2026-12-06'): 0.0});
    });

    test('a body that is not a JSON list is a MarketDataException', () {
      expect(() => parseSingleSeries('{"x":1}'),
          throwsA(isA<MarketDataException>()));
    });
  });

  group('combineEthHoldingTime', () {
    test('every recorded day is share × supply and the rest (V3)', () {
      final active = parseSingleSeries(_fixture('eth_active_1y'));
      final supply = parseSingleSeries(_fixture('eth_supply'));
      final days = combineEthHoldingTime(active, supply);
      expect(days, hasLength(54));
      expect(days.last.day, _day('2026-12-03'));
      for (final day in days) {
        final old = active[day.day]! * supply[day.day]!;
        expect(day.values, [old, supply[day.day]! - old]);
      }
    });

    test('only days both series have, with a share within 0..1', () {
      final days = combineEthHoldingTime(
        {
          _day('2026-12-01'): 0.5,
          _day('2026-12-02'): 0.5,
          _day('2026-12-03'): 1.2
        },
        {
          _day('2026-12-02'): 100,
          _day('2026-12-03'): 100,
          _day('2026-12-04'): 100
        },
      );
      expect(days, [
        HolderDay(_day('2026-12-02'), const [50, 50])
      ]);
    });
  });

  group('combineBalanceBands', () {
    test(
        'every recorded day: four bands as published, the last two summed '
        '(V2)', () {
      final six = [
        for (final f in _balanceFixtures) parseSingleSeries(_fixture(f))
      ];
      final days = combineBalanceBands(six);
      expect(days, hasLength(59));
      final raw = [for (final f in _balanceFixtures) _raw(f)];
      for (var i = 0; i < days.length; i++) {
        final v = [for (final r in raw) _valueOf(r[i])];
        expect(days[i].day, _day(raw[0][i]['d'] as String));
        expect(days[i].values, [v[0], v[1], v[2], v[3], v[4] + v[5]]);
      }
    });

    test('only days all six series have, ascending', () {
      Map<DateTime, double> s(List<String> ds) =>
          {for (final d in ds) _day(d): 1};
      final days = combineBalanceBands([
        s(['2026-12-03', '2026-12-01', '2026-12-02']),
        s(['2026-12-01', '2026-12-02', '2026-12-03']),
        s(['2026-12-01', '2026-12-03']),
        s(['2026-12-01', '2026-12-02', '2026-12-03']),
        s(['2026-12-01', '2026-12-02', '2026-12-03']),
        s(['2026-12-03', '2026-12-01']),
      ]);
      expect(days, [
        HolderDay(_day('2026-12-01'), const [1, 1, 1, 1, 2]),
        HolderDay(_day('2026-12-03'), const [1, 1, 1, 1, 2]),
      ]);
    });

    test('another number of series is an ArgumentError', () {
      expect(() => combineBalanceBands([{}, {}]), throwsArgumentError);
    });
  });

  group('rateLimitDetail', () {
    test('names the exhausted quota, the remaining counts and resets', () {
      final detail = rateLimitDetail({
        'x-ratelimit-remaining-hour': '0',
        'x-ratelimit-reset-hour': '1796869241',
        'x-ratelimit-remaining-day': '4',
        'x-ratelimit-reset-day': '1796952041',
      }, '{"error":"Too many requests"}');
      expect(detail, startsWith('quota exhausted'));
      expect(detail, contains('remaining 0 this hour (reset 1796869241)'));
      expect(detail, contains('4 today (reset 1796952041)'));
      expect(detail, endsWith('{"error":"Too many requests"}'));
    });

    test('missing headers read as ?', () {
      expect(rateLimitDetail({}, ''), contains('remaining ? this hour'));
    });
  });

  group('BGeometricsRepository', () {
    /// A repository answering from the fixtures; [requests] records every
    /// request.
    BGeometricsRepository repo(List<http.Request> requests,
            {http.Response Function(http.Request)? answer}) =>
        BGeometricsRepository(
          baseUrl: _base,
          client: MockClient((request) async {
            requests.add(request);
            if (answer != null) {
              return answer(request);
            }
            final path = request.url.pathSegments.last;
            final name = path == BGeometricsRepository.hodlWavesPath
                ? 'hodl_waves'
                : path.startsWith('coins-addr-')
                    ? _balanceFixtures[
                        BGeometricsRepository.balancePaths.indexOf(path)]
                    : path.replaceAll('-', '_');
            return http.Response(_fixture(name), 200);
          }),
        );

    test('BTC by holding time: one request, the whole history without from',
        () async {
      final requests = <http.Request>[];
      final days = await repo(requests)
          .fetchDays(HolderCoin.btc, HolderForm.holdingTime);
      expect(days, parseHodlWaves(_fixture('hodl_waves')));
      expect(
          requests.map((r) => r.url.toString()), ['$_base/hodl-waves-supply']);
    });

    test('from is sent as startday of its UTC day, without a token', () async {
      final requests = <http.Request>[];
      await repo(requests).fetchDays(HolderCoin.btc, HolderForm.holdingTime,
          from: DateTime.utc(2026, 12, 1));
      final url = requests.single.url;
      expect(url.queryParameters, {'startday': '2026-12-01'});
      expect(requests.single.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')));
    });

    test('ETH by holding time: the two series combined', () async {
      final requests = <http.Request>[];
      final days = await repo(requests)
          .fetchDays(HolderCoin.eth, HolderForm.holdingTime);
      expect(requests.map((r) => r.url.path),
          ['/v1/eth-active-1y', '/v1/eth-supply']);
      expect(
          days,
          combineEthHoldingTime(parseSingleSeries(_fixture('eth_active_1y')),
              parseSingleSeries(_fixture('eth_supply'))));
    });

    test('BTC by balance: the six series in order, combined', () async {
      final requests = <http.Request>[];
      final days = await repo(requests)
          .fetchDays(HolderCoin.btc, HolderForm.holdingAmount);
      expect(requests.map((r) => r.url.pathSegments.last),
          BGeometricsRepository.balancePaths);
      expect(days, hasLength(59));
      expect(
          BGeometricsRepository.requestsOf(
              HolderCoin.btc, HolderForm.holdingAmount),
          requests.length);
    });

    test('request counts per load', () {
      expect(
          BGeometricsRepository.requestsOf(
              HolderCoin.btc, HolderForm.holdingTime),
          1);
      expect(
          BGeometricsRepository.requestsOf(
              HolderCoin.eth, HolderForm.holdingTime),
          2);
    });

    test('ETH by balance is not asked for', () async {
      final requests = <http.Request>[];
      await expectLater(
          repo(requests).fetchDays(HolderCoin.eth, HolderForm.holdingAmount),
          throwsArgumentError);
      expect(requests, isEmpty);
    });

    test('a network failure is a network MarketDataException', () async {
      final r = repo([], answer: (_) => throw http.ClientException('offline'));
      await expectLater(
          r.fetchDays(HolderCoin.btc, HolderForm.holdingTime),
          throwsA(isA<MarketDataException>()
              .having((e) => e.kind, 'kind', MarketDataErrorKind.network)
              .having((e) => e.detail, 'detail', 'offline')));
    });

    test('a 4xx or 5xx is a status MarketDataException', () async {
      for (final code in [404, 500]) {
        final r = repo([], answer: (_) => http.Response('nope', code));
        await expectLater(
            r.fetchDays(HolderCoin.btc, HolderForm.holdingTime),
            throwsA(isA<MarketDataException>()
                .having((e) => e.statusCode, 'statusCode', code)
                .having((e) => e.detail, 'detail', 'nope')));
      }
    });

    test('a 429 is status 429 naming the exhausted quota', () async {
      final r = repo([],
          answer: (_) => http.Response('slow down', 429, headers: {
                'x-ratelimit-remaining-hour': '0',
                'x-ratelimit-remaining-day': '3',
              }));
      await expectLater(
          r.fetchDays(HolderCoin.btc, HolderForm.holdingTime),
          throwsA(isA<MarketDataException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.detail, 'detail',
                  allOf(startsWith('quota exhausted'), contains('3 today')))));
    });

    test('a 200 whose body is not a list is a MarketDataException', () async {
      final r = repo([], answer: (_) => http.Response('{"error":"x"}', 200));
      await expectLater(r.fetchDays(HolderCoin.btc, HolderForm.holdingTime),
          throwsA(isA<MarketDataException>()));
    });

    test('a failure on the second ETH series fails the load', () async {
      final requests = <http.Request>[];
      final r = repo(requests,
          answer: (req) => req.url.path.endsWith('eth-supply')
              ? http.Response('down', 503)
              : http.Response(_fixture('eth_active_1y'), 200));
      await expectLater(
          r.fetchDays(HolderCoin.eth, HolderForm.holdingTime),
          throwsA(isA<MarketDataException>()
              .having((e) => e.statusCode, 'statusCode', 503)));
      expect(requests, hasLength(2));
    });
  });
}
