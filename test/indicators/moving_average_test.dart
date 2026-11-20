import 'package:fin_chart/indicators/moving_average.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sma', () {
    test('is null where data is insufficient, otherwise the window mean', () {
      expect(sma([1, 2, 3, 4, 5], 3), [null, null, 2.0, 3.0, 4.0]);
    });

    test('equals the input when the period is 1', () {
      expect(sma([3, 5, 7], 1), [3.0, 5.0, 7.0]);
    });

    test('is all null when there are fewer values than the period', () {
      expect(sma([1, 2], 200), [null, null]);
    });

    test('returns an empty list for empty input', () {
      expect(sma([], 100), isEmpty);
    });

    test('throws ArgumentError for an invalid period', () {
      expect(() => sma([1, 2, 3], 0), throwsArgumentError);
    });

    test('MA200 has values from the 200th value on', () {
      final values = [for (var i = 1; i <= 250; i++) i.toDouble()];
      final result = sma(values, 200);
      expect(result[198], isNull);
      // Mean of 1..200.
      expect(result[199], closeTo(100.5, 1e-9));
      // Mean of 51..250.
      expect(result[249], closeTo(150.5, 1e-9));
    });
  });

  group('ema', () {
    test('is seeded with the SMA and applies the smoothing factor', () {
      final result = ema([10, 11, 12, 13, 20], 3);
      expect(result[0], isNull);
      expect(result[1], isNull);
      expect(result[2], closeTo(11, 1e-9));
      expect(result[3], closeTo(12, 1e-9));
      expect(result[4], closeTo(16, 1e-9));
    });

    test('is all null when there are fewer values than the period', () {
      expect(ema([1, 2], 5), [null, null]);
    });

    test('throws ArgumentError for an invalid period', () {
      expect(() => ema([1, 2, 3], -1), throwsArgumentError);
    });
  });

  test('movingAverage selects the algorithm from the config', () {
    const values = <double>[10, 11, 12, 13, 20];
    const smaConfig =
        IndicatorConfig(type: MaType.sma, period: 3, colorValue: 0xFFFFFFFF);
    const emaConfig =
        IndicatorConfig(type: MaType.ema, period: 3, colorValue: 0xFFFFFFFF);
    expect(movingAverage(values, smaConfig).last, closeTo(15, 1e-9));
    expect(movingAverage(values, emaConfig).last, closeTo(16, 1e-9));
  });
}
