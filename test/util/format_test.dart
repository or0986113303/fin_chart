import 'package:fin_chart/util/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatRatio', () {
    test('the shortest form of every Fibonacci ratio', () {
      final ratios = [0.0, 0.236, 0.382, 0.5, 0.618, 0.786, 1.0, 1.618, 2.618];
      expect([
        for (final r in ratios) formatRatio(r)
      ], [
        '0',
        '0.236',
        '0.382',
        '0.5',
        '0.618',
        '0.786',
        '1',
        '1.618',
        '2.618',
      ]);
      expect(formatRatio(3.618), '3.618');
      expect(formatRatio(4.618), '4.618');
    });
  });

  group('formatPercent', () {
    test('two decimals with the sign', () {
      expect(formatPercent(2.346), '+2.35%');
      expect(formatPercent(-1.2), '-1.20%');
      expect(formatPercent(1250), '+1250.00%');
    });

    test('zero and values that round to zero are 0.00%', () {
      expect(formatPercent(0), '0.00%');
      expect(formatPercent(-0.004), '0.00%');
      expect(formatPercent(0.004), '0.00%');
    });
  });

  group('percentSign', () {
    test('sign of the rounded value', () {
      expect(percentSign(2.346), 1);
      expect(percentSign(-1.2), -1);
      expect(percentSign(0), 0);
      expect(percentSign(-0.004), 0);
      expect(percentSign(0.005), 1);
      expect(percentSign(1250), 1);
    });
  });

  group('formatVolume', () {
    test('small values keep up to two decimals', () {
      expect(formatVolume(0), '0');
      expect(formatVolume(12.346), '12.35');
      expect(formatVolume(0.5), '0.5');
      expect(formatVolume(999), '999');
    });

    test('uses K / M / B suffixes', () {
      expect(formatVolume(1500), '1.50K');
      expect(formatVolume(2345678), '2.35M');
      expect(formatVolume(7.2e9), '7.20B');
    });
  });

  group('formatSignedVolume', () {
    test('adds + to positive values only', () {
      expect(formatSignedVolume(1500), '+1.50K');
      expect(formatSignedVolume(0.5), '+0.5');
      expect(formatSignedVolume(-0.5), '-0.5');
      expect(formatSignedVolume(-2345678), '-2.35M');
      expect(formatSignedVolume(0), '0');
    });
  });

  group('snapPrice', () {
    test('2 decimals at 100 and above', () {
      expect(snapPrice(51000.123), 51000.12);
      expect(snapPrice(123.456), 123.46);
    });

    test('4 decimals from 1 to below 100', () {
      expect(snapPrice(1.234567), 1.2346);
      expect(snapPrice(99.99994), 99.9999);
    });

    test('6 decimals below 1', () {
      expect(snapPrice(0.000123456), 0.000123);
      expect(snapPrice(0.9999994), 0.999999);
    });

    test('agrees with formatPrice', () {
      for (final price in [51234.5678, 2.71828, 0.00012345, 150.0, 0.5]) {
        expect(formatPrice(snapPrice(price)), formatPrice(price));
        expect(snapPrice(price), double.parse(formatPrice(price)));
      }
    });
  });

  group('formatUtcDate', () {
    test('the UTC date, whatever the zone of the value', () {
      expect(formatUtcDate(DateTime.utc(2026, 11, 25)), '2026-11-25');
      expect(formatUtcDate(DateTime.utc(2026, 1, 2, 23, 30).toLocal()),
          '2026-01-02');
    });
  });

  group('formatUtcMoment (023)', () {
    test('yyyy-MM-dd HH:mm of the UTC moment, whatever its zone', () {
      expect(
        formatUtcMoment(DateTime.utc(2026, 12, 24, 1, 28)),
        '2026-12-24 01:28',
      );
      expect(
        formatUtcMoment(DateTime.utc(2026, 3, 5, 9, 7).toLocal()),
        '2026-03-05 09:07',
      );
    });

    test('rounded to the nearest minute, across an hour and a year', () {
      expect(
        formatUtcMoment(DateTime.utc(2026, 1, 1, 10, 5, 29, 999)),
        '2026-01-01 10:05',
      );
      expect(
        formatUtcMoment(DateTime.utc(2026, 1, 1, 10, 5, 30)),
        '2026-01-01 10:06',
      );
      expect(
        formatUtcMoment(DateTime.utc(2026, 1, 1, 10, 59, 45)),
        '2026-01-01 11:00',
      );
      expect(
        formatUtcMoment(DateTime.utc(2026, 12, 31, 23, 59, 40)),
        '2027-01-01 00:00',
      );
    });
  });
}
