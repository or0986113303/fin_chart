import 'dart:math' as math;

import 'package:fin_chart/indicators/bollinger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('bollinger', () {
    test('matches hand-computed values (population standard deviation)', () {
      final r = bollinger([1, 2, 3, 4, 5], period: 3, multiplier: 2);
      // Window [1, 2, 3]: mean 2, variance (1 + 0 + 1) / 3 = 2/3.
      final sd = math.sqrt(2 / 3);
      expect(r.middle.take(2), everyElement(isNull));
      expect(r.middle[2], closeTo(2, 1e-9));
      expect(r.upper[2], closeTo(2 + 2 * sd, 1e-9));
      expect(r.lower[2], closeTo(2 - 2 * sd, 1e-9));
      // Window [3, 4, 5]: same spread around 4.
      expect(r.middle[4], closeTo(4, 1e-9));
      expect(r.upper[4], closeTo(4 + 2 * sd, 1e-9));
      expect(r.lower[4], closeTo(4 - 2 * sd, 1e-9));
    });

    test('multiplier scales the band width', () {
      final narrow = bollinger([1, 5, 2, 8, 3], period: 4, multiplier: 1);
      final wide = bollinger([1, 5, 2, 8, 3], period: 4, multiplier: 2.5);
      final narrowWidth = narrow.upper[4]! - narrow.middle[4]!;
      final wideWidth = wide.upper[4]! - wide.middle[4]!;
      expect(wideWidth, closeTo(narrowWidth * 2.5, 1e-9));
    });

    test('flat series collapses all bands onto the mean', () {
      final r = bollinger(List.filled(6, 7.0), period: 3);
      for (var i = 2; i < 6; i++) {
        expect(r.upper[i], 7);
        expect(r.middle[i], 7);
        expect(r.lower[i], 7);
      }
    });

    test('upper >= middle >= lower everywhere', () {
      final values = [
        for (var i = 0; i < 100; i++) 50 + 10 * math.sin(i / 7) + (i % 5),
      ];
      final r = bollinger(values);
      for (var i = 0; i < values.length; i++) {
        final m = r.middle[i];
        if (m == null) {
          continue;
        }
        expect(r.upper[i]!, greaterThanOrEqualTo(m));
        expect(r.lower[i]!, lessThanOrEqualTo(m));
      }
    });

    test('outputs have the same length as the input', () {
      final r = bollinger([1, 2, 3], period: 5);
      expect(r.middle, hasLength(3));
      expect(r.upper, everyElement(isNull));
      expect(r.lower, everyElement(isNull));
      expect(bollinger(<double>[]).middle, isEmpty);
    });

    test('rejects invalid period or multiplier', () {
      expect(() => bollinger([1, 2, 3], period: 0), throwsArgumentError);
      expect(() => bollinger([1, 2, 3], multiplier: 0), throwsArgumentError);
    });
  });
}
