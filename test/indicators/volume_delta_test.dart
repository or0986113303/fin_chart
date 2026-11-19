import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('volumeDelta', () {
    test('is taker buy minus taker sell volume', () {
      // Sell volume = volume - taker buy volume.
      final out = volumeDelta([10, 8, 5], [7, 2, 2.5]);
      expect(out, [4, -4, 0]);
    });

    test('missing taker buy volume gives null', () {
      expect(volumeDelta([10, 8], [null, 3]), [null, -2]);
    });

    test('rejects lists of different lengths', () {
      expect(() => volumeDelta([1, 2], [1]), throwsArgumentError);
    });
  });

  group('cumulativeDelta', () {
    test('accumulates from the first candle without reset', () {
      expect(cumulativeDelta([4, -4, 1, 2]), [4, 0, 1, 3]);
    });

    test('null delta leaves a gap and keeps the running total', () {
      expect(cumulativeDelta([1, null, 2]), [1, null, 3]);
    });

    test('daily reset starts again at each UTC date', () {
      final times = [
        DateTime.utc(2024, 1, 1, 20),
        DateTime.utc(2024, 1, 1, 22),
        DateTime.utc(2024, 1, 2),
        DateTime.utc(2024, 1, 2, 4),
      ];
      final out = cumulativeDelta(
        [1, 2, 5, -1],
        times: times,
        reset: CvdReset.daily,
      );
      expect(out, [1, 3, 5, 4]);
    });

    test('weekly reset starts again each Monday (UTC)', () {
      final times = [
        DateTime.utc(2024, 1, 6), // Saturday
        DateTime.utc(2024, 1, 7), // Sunday
        DateTime.utc(2024, 1, 8), // Monday
        DateTime.utc(2024, 1, 9),
      ];
      final out = cumulativeDelta(
        [1, 1, 2, 2],
        times: times,
        reset: CvdReset.weekly,
      );
      expect(out, [1, 2, 2, 4]);
    });

    test('reset after a gap still starts from zero', () {
      final times = [
        DateTime.utc(2024, 1, 1),
        DateTime.utc(2024, 1, 2),
        DateTime.utc(2024, 1, 3),
      ];
      final out = cumulativeDelta(
        [3, null, 2],
        times: times,
        reset: CvdReset.daily,
      );
      expect(out, [3, null, 2]);
    });

    test('reset requires matching times', () {
      expect(
        () => cumulativeDelta([1, 2], reset: CvdReset.daily),
        throwsArgumentError,
      );
      expect(
        () => cumulativeDelta(
          [1, 2],
          times: [DateTime.utc(2024)],
          reset: CvdReset.daily,
        ),
        throwsArgumentError,
      );
    });

    test('empty input gives empty output', () {
      expect(cumulativeDelta([]), isEmpty);
    });
  });
}
