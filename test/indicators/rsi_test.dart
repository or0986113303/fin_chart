import 'package:fin_chart/indicators/rsi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rsi', () {
    test('matches hand-computed Wilder values for a small series', () {
      // Changes: +1 -1 +2 -1 +2. First average gain 1, loss 1/3 -> RS 3.
      final out = rsi([1, 2, 1, 3, 2, 4], period: 3);
      expect(out.take(3), everyElement(isNull));
      expect(out[3], closeTo(75, 1e-9));
      // gain (2 * 1 + 0) / 3 = 2/3, loss (2 * 1/3 + 1) / 3 = 5/9 -> RS 1.2.
      expect(out[4], closeTo(100 - 100 / 2.2, 1e-9));
      // gain (2 * 2/3 + 2) / 3 = 10/9, loss (2 * 5/9) / 3 = 10/27 -> RS 3.
      expect(out[5], closeTo(75, 1e-9));
    });

    test('first value appears at index period', () {
      final values = [for (var i = 0; i < 30; i++) (i % 4).toDouble()];
      final out = rsi(values);
      expect(out.take(14), everyElement(isNull));
      expect(out[14], isNotNull);
    });

    test('only gains gives 100, only losses gives 0', () {
      final up = [for (var i = 0; i < 20; i++) i.toDouble()];
      final down = up.reversed.toList();
      expect(rsi(up, period: 5).skip(5), everyElement(100));
      expect(rsi(down, period: 5).skip(5), everyElement(0));
    });

    test('flat series gives neutral 50', () {
      final out = rsi(List.filled(10, 3.0), period: 4);
      expect(out.skip(4), everyElement(50));
    });

    test('values stay within 0 to 100', () {
      final values = [
        for (var i = 0; i < 200; i++) 100 + (i * 37 % 23) - (i * 11 % 17),
      ].map((v) => v.toDouble()).toList();
      for (final v in rsi(values).whereType<double>()) {
        expect(v, inInclusiveRange(0, 100));
      }
    });

    test('output has the same length as the input', () {
      expect(rsi([1, 2, 3], period: 2), hasLength(3));
      expect(rsi(<double>[]), isEmpty);
    });

    test('too few values yields all nulls', () {
      // period changes need period + 1 values.
      expect(rsi([1, 2, 3], period: 3), everyElement(isNull));
    });

    test('rejects non-positive period', () {
      expect(() => rsi([1, 2, 3], period: 0), throwsArgumentError);
    });
  });
}
