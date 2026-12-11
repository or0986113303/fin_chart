// Group `holders` (029 research D9): the real holder source through the app's
// BGeometricsRepository, web only, with ONE request per run (the source allows
// 15 a day per address): the last week of `hodl-waves-supply`. Its raw body is
// kept for the negative control, which proves the band check can fail. A 429
// fails with the source's "quota exhausted" detail (remaining counts and reset
// times), never a skip or a pass.
import 'dart:convert';

import 'package:fin_chart/data/bgeometrics_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'integration_case.dart';
import 'service_checks.dart';

const Timeout _serviceTimeout = Timeout(Duration(minutes: 2));

/// An HTTP client that keeps the body of every answer.
class _RecordingClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  final List<String> bodies = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await _inner.send(request);
    final bytes = await res.stream.toBytes();
    bodies.add(utf8.decode(bytes));
    return http.StreamedResponse(
      Stream.value(bytes),
      res.statusCode,
      contentLength: bytes.length,
      request: res.request,
      headers: res.headers,
      reasonPhrase: res.reasonPhrase,
    );
  }
}

void holderGroups() {
  group('holders', () {
    final client = _RecordingClient();
    final repo = BGeometricsRepository(client: client);
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final weekAgo = today.subtract(const Duration(days: 7));

    /// The one request of the run, shared by the cases. It never throws: an
    /// error is kept and each case fails with it in its own zone, so a
    /// failure is never reported against the case that started the request
    /// after that case has ended.
    Future<({List<HolderDay>? days, Object? error})>? load;
    Future<List<HolderDay>> lastWeek() async {
      final result = await (load ??= () async {
        try {
          final days = await repo
              .fetchDays(HolderCoin.btc, HolderForm.holdingTime, from: weekAgo);
          return (days: days, error: null);
        } on Object catch (e) {
          return (days: null, error: e);
        }
      }());
      if (result.error case final error?) {
        fail('${failureReason(error)}'
            '${error is MarketDataException && error.statusCode == 429 ? ' '
                '(a browser cannot read the X-RateLimit headers: the source '
                'does not expose them; run again after the hourly or daily '
                'reset)' : ''}');
      }
      return result.days!;
    }

    integrationTest('the last week of BTC by holding time is plausible',
        () async {
      final days = await lastWeek();
      expect(days, isNotEmpty, reason: 'every row lacked a band');
      expect(days.last.day.isBefore(weekAgo), isFalse,
          reason: 'latest day ${days.last.day}');
      for (final day in days) {
        final [old, young] = day.values;
        // About 20 M BTC exist; each group holds a large part of them.
        expect(old + young, inInclusiveRange(19e6, 21e6), reason: '${day.day}');
        expect(old, inInclusiveRange(5e6, 18e6), reason: '${day.day}');
        expect(young, inInclusiveRange(1e6, 15e6), reason: '${day.day}');
      }
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: the real body with a band removed loses its rows',
        () async {
      await lastWeek();
      expect(client.bodies, hasLength(1), reason: 'one request per run');
      final body = client.bodies.single;
      expect(parseHodlWaves(body), isNotEmpty);
      final rows = jsonDecode(body) as List<dynamic>;
      for (final row in rows) {
        (row as Map<String, dynamic>).remove(hodlOldBands.last);
      }
      expect(parseHodlWaves(jsonEncode(rows)), isEmpty);
    }, timeout: _serviceTimeout);
  });
}
