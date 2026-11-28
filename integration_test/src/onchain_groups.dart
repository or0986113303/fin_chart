// Group `onchain` (014 research.md D7): the real on-chain service through the
// app's CoinMetricsRepository and mvrvZScore(), with plausibility checks and a
// negative control proving the parser check can fail (SC-003).
import 'dart:convert';

import 'package:fin_chart/data/coin_metrics_repository.dart';
import 'package:fin_chart/indicators/mvrv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'integration_case.dart';
import 'service_checks.dart';

const Timeout _serviceTimeout = Timeout(Duration(minutes: 2));

void onchainGroups() {
  group('onchain', () {
    final repo = CoinMetricsRepository();

    integrationTest('the catalog has BTC and ETH', () async {
      final assets = await fromService(repo.fetchMvrvAssets);
      expect(assets, containsAll(<String>['btc', 'eth']));
    }, timeout: _serviceTimeout);

    integrationTest('the BTC history gives plausible recent Z-Scores',
        () async {
      final days = await fromService(() => repo.fetchMvrvDays('btc'));
      expect(days.length, greaterThanOrEqualTo(5000));
      for (var i = 1; i < days.length; i++) {
        expect(days[i].day.isAfter(days[i - 1].day), isTrue, reason: '$i');
      }
      final z = mvrvZScore(days);
      final recent = [
        for (final d in days.skip(days.length - 30)) z[d.day],
      ];
      expect(recent, everyElement(isNotNull));
      for (final value in recent) {
        expect(value, inInclusiveRange(-5.0, 15.0));
      }
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: a real history body without the ratio loses its days',
        () async {
      final res = await http
          .get(Uri.parse('${repo.baseUrl}/timeseries/asset-metrics?assets=btc'
              '&metrics=CapMrktCurUSD,CapMVRVCur&frequency=1d&page_size=10'));
      expect(res.statusCode, 200,
          reason: 'network: history answered ${res.statusCode}');
      expect(parseMvrvDays(res.body), hasLength(10));
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final rows = json['data'] as List<dynamic>;
      for (final row in rows) {
        (row as Map<String, dynamic>).remove('CapMVRVCur');
      }
      expect(parseMvrvDays(jsonEncode(json)), isEmpty);
    }, timeout: _serviceTimeout);
  });
}
