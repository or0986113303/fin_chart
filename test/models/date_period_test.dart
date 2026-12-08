import 'package:fin_chart/models/date_period.dart';
import 'package:flutter_test/flutter_test.dart';

final _from = DateTime.utc(2009);
final _to = DateTime.utc(2041);

const _leapYears = {2012, 2016, 2020, 2024, 2028, 2032, 2036, 2040};

void _expectMidnights(List<DateTime> starts) {
  for (final t in starts) {
    expect(t.isUtc, isTrue, reason: '$t');
    expect(
      [t.hour, t.minute, t.second, t.millisecond, t.microsecond],
      [0, 0, 0, 0, 0],
      reason: '$t',
    );
  }
}

void main() {
  group('datePeriodFor (D1)', () {
    test('the chart intervals', () {
      expect(datePeriodFor(const Duration(minutes: 15)), DatePeriod.day);
      expect(datePeriodFor(const Duration(hours: 1)), DatePeriod.day);
      expect(datePeriodFor(const Duration(hours: 4)), DatePeriod.week);
      expect(datePeriodFor(const Duration(days: 1)), DatePeriod.month);
      expect(datePeriodFor(const Duration(days: 7)), DatePeriod.year);
    });

    test('the band edges', () {
      expect(
        datePeriodFor(const Duration(hours: 1, milliseconds: 1)),
        DatePeriod.week,
      );
      expect(
        datePeriodFor(
            const Duration(days: 1) - const Duration(milliseconds: 1)),
        DatePeriod.week,
      );
      expect(
        datePeriodFor(
            const Duration(days: 7) - const Duration(milliseconds: 1)),
        DatePeriod.month,
      );
      expect(datePeriodFor(const Duration(days: 30)), DatePeriod.year);
    });
  });

  group('periodStarts over 2009-2040 (D2)', () {
    test('days start at 00:00 UTC, 24 h apart', () {
      final starts = periodStarts(_from, _to, DatePeriod.day);
      expect(starts.first, DateTime.utc(2009));
      expect(starts.last, DateTime.utc(2040, 12, 31));
      _expectMidnights(starts);
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i].difference(starts[i - 1]), const Duration(days: 1));
      }
      // 32 years, eight of them leap years.
      expect(starts, hasLength(32 * 365 + 8));
    });

    test('weeks start on Mondays at 00:00 UTC, 7 days apart', () {
      final starts = periodStarts(_from, _to, DatePeriod.week);
      // 2009-01-01 is a Thursday; the first Monday is the 5th.
      expect(starts.first, DateTime.utc(2009, 1, 5));
      _expectMidnights(starts);
      for (final t in starts) {
        expect(t.weekday, DateTime.monday, reason: '$t');
      }
      for (var i = 1; i < starts.length; i++) {
        expect(starts[i].difference(starts[i - 1]), const Duration(days: 7));
      }
    });

    test('months start on the 1st, 28-31 days apart', () {
      final starts = periodStarts(_from, _to, DatePeriod.month);
      expect(starts, hasLength(32 * 12));
      _expectMidnights(starts);
      for (var i = 0; i < starts.length; i++) {
        final t = starts[i];
        expect(t.day, 1, reason: '$t');
        expect(t.year, 2009 + i ~/ 12, reason: '$t');
        expect(t.month, i % 12 + 1, reason: '$t');
        if (i > 0) {
          final days = t.difference(starts[i - 1]).inDays;
          expect(days, inInclusiveRange(28, 31), reason: '$t');
          expect(t.difference(starts[i - 1]), Duration(days: days));
        }
      }
    });

    test('years start on January 1st, 365 or 366 days apart', () {
      final starts = periodStarts(_from, _to, DatePeriod.year);
      expect(starts, [for (var y = 2009; y <= 2040; y++) DateTime.utc(y)]);
      for (var i = 1; i < starts.length; i++) {
        final previous = starts[i - 1].year;
        expect(
          starts[i].difference(starts[i - 1]),
          Duration(days: _leapYears.contains(previous) ? 366 : 365),
          reason: '$previous',
        );
      }
    });
  });

  group('periodStarts bounds (D3)', () {
    for (final period in DatePeriod.values) {
      test('${period.name}: from included, to excluded', () {
        final all = periodStarts(_from, _to, period);
        final a = all[3];
        final b = all[7];
        final inner = periodStarts(a, b, period);
        expect(inner.first, a);
        expect(inner.last, all[6]);
        expect(inner, hasLength(4));
      });

      test('${period.name}: to not after from gives none', () {
        final t = DateTime.utc(2024, 3, 15, 12);
        expect(periodStarts(t, t, period), isEmpty);
        expect(
          periodStarts(t, t.subtract(const Duration(days: 400)), period),
          isEmpty,
        );
      });

      test('${period.name}: adjacent spans add up', () {
        final a = DateTime.utc(2019, 7, 9, 13, 5);
        final b = DateTime.utc(2023, 2, 20, 0, 0, 0, 1);
        final c = DateTime.utc(2031, 11, 3, 22);
        expect(
          [...periodStarts(a, b, period), ...periodStarts(b, c, period)],
          periodStarts(a, c, period),
        );
      });
    }

    test('a span inside one period gives none', () {
      expect(
        periodStarts(
          DateTime.utc(2024, 3, 15, 0, 0, 0, 1),
          DateTime.utc(2024, 3, 15, 23, 59),
          DatePeriod.day,
        ),
        isEmpty,
      );
      expect(
        periodStarts(
          DateTime.utc(2024, 3, 12),
          DateTime.utc(2024, 3, 18),
          DatePeriod.week,
        ),
        isEmpty,
      );
      expect(
        periodStarts(
          DateTime.utc(2024, 3, 2),
          DateTime.utc(2024, 4),
          DatePeriod.month,
        ),
        isEmpty,
      );
      expect(
        periodStarts(
          DateTime.utc(2024, 1, 1, 0, 0, 1),
          DateTime.utc(2025),
          DatePeriod.year,
        ),
        isEmpty,
      );
    });

    test('a start just after from is the first', () {
      expect(
        periodStarts(
          DateTime.utc(2024, 12, 31, 23, 59, 59, 999),
          DateTime.utc(2025, 1, 1, 0, 0, 0, 1),
          DatePeriod.year,
        ),
        [DateTime.utc(2025)],
      );
    });
  });

  group('periodStarts time zones (D4)', () {
    test('local arguments give the starts of their UTC moments', () {
      final fromUtc = DateTime.utc(2020, 2, 27, 18, 30);
      final toUtc = DateTime.utc(2021, 3, 2, 5);
      for (final period in DatePeriod.values) {
        final local = periodStarts(fromUtc.toLocal(), toUtc.toLocal(), period);
        expect(local, periodStarts(fromUtc, toUtc, period));
        for (final t in local) {
          expect(t.isUtc, isTrue);
        }
      }
    });
  });

  group('periodStarts purity (D5)', () {
    test('equal arguments give equal lists', () {
      for (final period in DatePeriod.values) {
        expect(
          periodStarts(_from, _to, period),
          periodStarts(_from, _to, period),
        );
      }
    });
  });
}
