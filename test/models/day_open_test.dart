import 'package:fin_chart/models/day_open.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime.utc(2026, 11, 24);
  final open = DayOpen(open: 50000, start: day);

  group('dayChangePercent', () {
    test('up, down and unchanged', () {
      expect(dayChangePercent(51172.5, open), closeTo(2.345, 1e-9));
      expect(dayChangePercent(49400, open), closeTo(-1.2, 1e-9));
      expect(dayChangePercent(50000, open), 0);
    });

    test('null without a price or an open', () {
      expect(dayChangePercent(null, open), isNull);
      expect(dayChangePercent(50000, null), isNull);
    });

    test('null for an open that is not positive', () {
      expect(dayChangePercent(1, DayOpen(open: 0, start: day)), isNull);
      expect(dayChangePercent(1, DayOpen(open: -1, start: day)), isNull);
    });
  });

  group('DayOpen.isFor', () {
    test('true during the same UTC day', () {
      expect(open.isFor(day), isTrue);
      expect(open.isFor(DateTime.utc(2026, 11, 24, 23, 59, 59)), isTrue);
    });

    test('false on the previous and the next UTC day', () {
      expect(open.isFor(DateTime.utc(2026, 11, 23, 23, 59, 59)), isFalse);
      expect(open.isFor(DateTime.utc(2026, 11, 25)), isFalse);
    });

    test('compares in UTC whatever the time zone of now', () {
      // 2026-11-25 07:30 at UTC+8 is 2026-11-24 23:30 UTC.
      final local = DateTime.utc(2026, 11, 24, 23, 30).toLocal();
      expect(open.isFor(local), isTrue);
    });
  });

  test('equality compares open and start', () {
    expect(DayOpen(open: 50000, start: day), open);
    expect(DayOpen(open: 50001, start: day), isNot(open));
    expect(DayOpen(open: 50000, start: day).hashCode, open.hashCode);
  });
}
