// Group `market` (014 research.md D7): the real market service through the
// app's BinanceRepository and LiveConnection, with plausibility checks (never
// exact values) and negative controls proving the checks can fail (SC-003).
import 'dart:convert';

import 'package:fin_chart/data/binance_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'integration_case.dart';
import 'service_checks.dart';

const Timeout _serviceTimeout = Timeout(Duration(minutes: 2));
const Duration _liveWait = Duration(seconds: 60);

void marketGroups() {
  group('market', () {
    final repo = BinanceRepository();

    integrationTest('candles of BTCUSDT 1d are plausible', () async {
      final candles =
          await fromService(() => repo.fetchCandles('BTCUSDT', '1d'));
      expect(candles.length, greaterThanOrEqualTo(100));
      for (var i = 0; i < candles.length; i++) {
        final c = candles[i];
        if (i > 0) {
          expect(c.time.isAfter(candles[i - 1].time), isTrue, reason: '$i');
        }
        expect(c.low, lessThanOrEqualTo(c.open < c.close ? c.open : c.close));
        expect(
            c.high, greaterThanOrEqualTo(c.open > c.close ? c.open : c.close));
        expect(c.volume, greaterThan(0));
        expect(c.takerBuyVolume, isNotNull);
      }
    }, timeout: _serviceTimeout);

    // Delisted pairs stay in the list at price 0 (608 of 3 759 on 2026-11-27),
    // so only the traded pairs are required to be positive.
    integrationTest(
        'prices include BTCUSDT and ETHUSDT, positive, none negative',
        () async {
      final prices = await fromService(repo.fetchPrices);
      expect(prices.length, greaterThanOrEqualTo(1000));
      expect(prices['BTCUSDT'], greaterThan(0));
      expect(prices['ETHUSDT'], greaterThan(0));
      expect(prices.values.where((p) => p < 0), isEmpty);
      expect(prices.values.where((p) => p > 0).length,
          greaterThan(prices.length ~/ 2));
    }, timeout: _serviceTimeout);

    integrationTest('day opens skip an unknown symbol and start at 00:00 UTC',
        () async {
      final opens = await fromService(
        () => repo.fetchDayOpens({'BTCUSDT', 'ETHUSDT', 'NOSUCHUSDT'}),
      );
      expect(opens.keys.toSet(), {'BTCUSDT', 'ETHUSDT'});
      final now = DateTime.now().toUtc();
      for (final open in opens.values) {
        expect(open.open, greaterThan(0));
        final start = open.start.toUtc();
        expect([start.hour, start.minute, start.second], [0, 0, 0]);
        expect(now.difference(start).inHours, inInclusiveRange(0, 24));
      }
    }, timeout: _serviceTimeout);

    integrationTest('a live candle arrives within a minute', () async {
      expect(
          await receivesUpdate(repo.watchCandles('BTCUSDT', '1m'), _liveWait),
          isTrue);
    }, timeout: _serviceTimeout);

    integrationTest('a live price arrives within a minute', () async {
      expect(await receivesUpdate(repo.watchPrices({'BTCUSDT'}), _liveWait),
          isTrue);
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: no live update for a pair that does not exist',
        () async {
      expect(
        await receivesUpdate(
          repo.watchCandles('NOSUCHPAIR', '1m'),
          const Duration(seconds: 15),
        ),
        isFalse,
      );
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: an unreachable service is reported as network',
        () async {
      final unreachable = BinanceRepository(baseUrl: 'http://127.0.0.1:9');
      Object? error;
      try {
        await unreachable.fetchPrices();
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<MarketDataException>());
      expect(failureReason(error!), startsWith('network:'));
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: a real klines body with fields removed fails',
        () async {
      final res = await http.get(Uri.parse(
          'https://data-api.binance.vision/api/v3/klines?symbol=BTCUSDT&interval=1d&limit=5'));
      expect(res.statusCode, 200,
          reason: 'network: klines answered ${res.statusCode}');
      expect(parseKlines(res.body), hasLength(5));
      final rows = jsonDecode(res.body) as List<dynamic>;
      final broken = [
        for (final row in rows) (row as List<dynamic>).take(3).toList(),
      ];
      expect(() => parseKlines(jsonEncode(broken)), throwsA(anything));
    }, timeout: _serviceTimeout);
  });
}
