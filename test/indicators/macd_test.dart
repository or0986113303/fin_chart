import 'package:fin_chart/indicators/macd.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('macd', () {
    test('matches hand-computed values for a small series', () {
      // fast=2, slow=3, signal=2 on [1, 2, 4, 8, 16]; see derivation:
      // EMA2 = [-, 1.5, 3.1667, 6.3889, 12.7963]
      // EMA3 = [-, -, 2.3333, 5.1667, 10.5833]
      // MACD = [-, -, 0.8333, 1.2222, 2.2130]
      // Signal (EMA2 of MACD) = [-, -, -, 1.0278, 1.8179]
      final r = macd([1, 2, 4, 8, 16], fast: 2, slow: 3, signal: 2);

      expect(r.macd.take(2), [null, null]);
      expect(r.macd[2], closeTo(0.83333, 1e-4));
      expect(r.macd[3], closeTo(1.22222, 1e-4));
      expect(r.macd[4], closeTo(2.21296, 1e-4));

      expect(r.signal.take(3), [null, null, null]);
      expect(r.signal[3], closeTo(1.02778, 1e-4));
      expect(r.signal[4], closeTo(1.81790, 1e-4));

      expect(r.histogram.take(3), [null, null, null]);
      expect(r.histogram[3], closeTo(0.19444, 1e-4));
      expect(r.histogram[4], closeTo(0.39506, 1e-4));
    });

    test('linear series gives constant MACD of (slow - fast) / 2', () {
      final values = [for (var i = 0; i < 100; i++) i.toDouble()];
      final r = macd(values);

      // MACD needs slow - 1 bars; signal needs signal - 1 more.
      expect(r.macd[24], isNull);
      expect(r.macd[25], closeTo(7, 1e-9));
      expect(r.signal[32], isNull);
      expect(r.signal[33], closeTo(7, 1e-9));
      expect(r.histogram[99], closeTo(0, 1e-9));
    });

    test('constant series gives zero for all lines', () {
      final r = macd(List.filled(60, 42.0));
      expect(r.macd.last, closeTo(0, 1e-9));
      expect(r.signal.last, closeTo(0, 1e-9));
      expect(r.histogram.last, closeTo(0, 1e-9));
    });

    test('outputs have the same length as the input', () {
      final r = macd(List.filled(40, 1.0));
      expect(r.macd, hasLength(40));
      expect(r.signal, hasLength(40));
      expect(r.histogram, hasLength(40));
    });

    test('too few values yields all nulls', () {
      final r = macd([1, 2, 3]);
      expect(r.macd, [null, null, null]);
      expect(r.signal, [null, null, null]);
      expect(r.histogram, [null, null, null]);
    });

    test('empty input yields empty outputs', () {
      final r = macd([]);
      expect(r.macd, isEmpty);
      expect(r.signal, isEmpty);
      expect(r.histogram, isEmpty);
    });

    test('rejects invalid periods', () {
      expect(() => macd([1, 2, 3], fast: 0), throwsArgumentError);
      expect(() => macd([1, 2, 3], signal: 0), throwsArgumentError);
      expect(() => macd([1, 2, 3], fast: 26, slow: 26), throwsArgumentError);
      expect(() => macd([1, 2, 3], fast: 30, slow: 26), throwsArgumentError);
    });
  });
}
