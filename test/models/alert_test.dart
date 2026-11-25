import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime day = DateTime.utc(2024, 11, 24);

void main() {
  group('alertLevel', () {
    // Rises from 50 000 to 52 000 over one day.
    final trend = TrendLine(
      a: ChartPoint(day, 50000),
      b: ChartPoint(day.add(const Duration(days: 1)), 52000),
    );

    test('a horizontal line is its price at any time', () {
      const line = HorizontalLine(price: 51000);
      expect(alertLevel(line, day), 51000);
      expect(alertLevel(line, DateTime.utc(1999)), 51000);
    });

    test('along a trend line', () {
      expect(alertLevel(trend, day), 50000);
      expect(
        alertLevel(trend, day.add(const Duration(hours: 12))),
        closeTo(51000, 1e-9),
      );
      expect(
        alertLevel(trend, day.add(const Duration(days: 1))),
        closeTo(52000, 1e-9),
      );
    });

    test('after the later point it continues with the same slope', () {
      expect(
        alertLevel(trend, day.add(const Duration(days: 2))),
        closeTo(54000, 1e-9),
      );
    });

    test('before the earlier point there is no level', () {
      expect(
          alertLevel(trend, day.subtract(const Duration(minutes: 1))), isNull);
    });
  });

  group('evaluateAlert', () {
    final now = DateTime.utc(2024, 11, 24, 10);
    const once = Alert.on(AlertRepeat.once);
    const every = Alert.on(AlertRepeat.everyTime);

    test('the first price off the level decides the side', () {
      final below = evaluateAlert(once, 100, 99, now);
      expect(below.fired, isFalse);
      expect(below.next.watching, AlertSide.rising);
      final above = evaluateAlert(once, 100, 101, now);
      expect(above.fired, isFalse);
      expect(above.next.watching, AlertSide.falling);
    });

    test('a price on the level decides nothing', () {
      final on = evaluateAlert(once, 100, 100, now);
      expect(on.fired, isFalse);
      expect(on.next, once);
    });

    test('rising fires at or above the level', () {
      final rising = once.copyWith(watching: () => AlertSide.rising);
      expect(evaluateAlert(rising, 100, 99.99, now).fired, isFalse);
      expect(evaluateAlert(rising, 100, 100, now).fired, isTrue);
      expect(evaluateAlert(rising, 100, 120, now).fired, isTrue);
    });

    test('falling fires at or below the level', () {
      final falling = once.copyWith(watching: () => AlertSide.falling);
      expect(evaluateAlert(falling, 100, 100.01, now).fired, isFalse);
      expect(evaluateAlert(falling, 100, 100, now).fired, isTrue);
      expect(evaluateAlert(falling, 100, 80, now).fired, isTrue);
    });

    test('once becomes triggered and never fires again', () {
      final rising = once.copyWith(watching: () => AlertSide.rising);
      final r = evaluateAlert(rising, 100, 101, now);
      expect(r.fired, isTrue);
      expect(r.next.state, AlertState.triggered);
      expect(r.next.lastFired, now);
      final again =
          evaluateAlert(r.next, 100, 99, now.add(const Duration(hours: 1)));
      expect(again.fired, isFalse);
      expect(again.next, r.next);
      expect(evaluateAlert(r.next, 100, 101, now).fired, isFalse);
    });

    test('every time watches the other side after firing', () {
      final rising = every.copyWith(watching: () => AlertSide.rising);
      final up = evaluateAlert(rising, 100, 101, now);
      expect(up.fired, isTrue);
      expect(up.next.state, AlertState.waiting);
      expect(up.next.watching, AlertSide.falling);
      expect(up.next.lastFired, now);

      final later = now.add(Alert.quietPeriod);
      final down = evaluateAlert(up.next, 100, 99, later);
      expect(down.fired, isTrue);
      expect(down.next.watching, AlertSide.rising);
    });

    test('every time ignores prices within the quiet period, keeping the side',
        () {
      final fired = every.copyWith(
        watching: () => AlertSide.falling,
        lastFired: () => now,
      );
      final soon = now.add(Alert.quietPeriod - const Duration(seconds: 1));
      final r = evaluateAlert(fired, 100, 99, soon);
      expect(r.fired, isFalse);
      expect(r.next, fired);
    });

    test('off and triggered never fire', () {
      for (final state in [AlertState.off, AlertState.triggered]) {
        for (final side in AlertSide.values) {
          final alert = Alert(
            repeat: AlertRepeat.everyTime,
            state: state,
            watching: side,
          );
          for (final price in [0.0, 100.0, 1e9]) {
            final r = evaluateAlert(alert, 100, price, now);
            expect(r.fired, isFalse);
            expect(r.next, alert);
          }
        }
      }
    });
  });
}
