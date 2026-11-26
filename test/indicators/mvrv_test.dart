import 'dart:math' as math;

import 'package:fin_chart/indicators/mvrv.dart';
import 'package:fin_chart/models/mvrv_day.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

final DateTime d0 = DateTime.utc(2024, 1, 1);

/// The Z-Score of the last of [days] computed in two passes (mean, then
/// variance), independently of [mvrvZScore].
double? twoPass(List<MvrvDay> days) {
  final values = [for (final d in days) d.marketValue];
  final mean = values.reduce((a, b) => a + b) / values.length;
  final variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          values.length;
  final sd = math.sqrt(variance);
  if (sd == 0) {
    return null;
  }
  final last = days.last;
  return (last.marketValue - last.realizedValue) / sd;
}

void main() {
  group('mvrvZScore', () {
    test('three hand-computed days; the first has no deviation', () {
      final days =
          mvrvDays(d0, 3, marketValue: (i) => 100.0 * (i + 1), mvrv: (_) => 2);
      final z = mvrvZScore(days);
      expect(z.containsKey(d0), isFalse);
      expect(z[d0.add(const Duration(days: 1))], closeTo(2, 1e-12));
      expect(
        z[d0.add(const Duration(days: 2))],
        closeTo(150 / math.sqrt(20000 / 3), 1e-12),
      );
    });

    test('a constant market value has no Z-Score', () {
      final days = mvrvDays(d0, 5, marketValue: (_) => 100, mvrv: (_) => 2);
      expect(mvrvZScore(days), isEmpty);
    });

    test('no days give no values', () {
      expect(mvrvZScore(const []), isEmpty);
    });

    test('6 000 days match a two-pass computation', () {
      // Market values of the size of Bitcoin's (1e9 .. 1e12), swinging.
      final days = mvrvDays(
        d0,
        6000,
        marketValue: (i) => 1e9 * (1 + i / 10) * (1.5 + math.sin(i / 300)),
        mvrv: (i) => 1 + 0.8 * math.sin(i / 400).abs(),
      );
      final z = mvrvZScore(days);
      expect(z, hasLength(5999));
      for (final i in [1, 2, 10, 500, 2999, 5999]) {
        final expected = twoPass(days.sublist(0, i + 1))!;
        expect(
          z[days[i].day]!,
          closeTo(expected, expected.abs() * 1e-9 + 1e-12),
          reason: 'day $i',
        );
      }
    });
  });
}
