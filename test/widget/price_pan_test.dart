import 'package:fin_chart/widgets/price_pan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PriceRange', () {
    test('value equality and height', () {
      const a = PriceRange(100, 150);
      expect(a, const PriceRange(100, 150));
      expect(a.hashCode, const PriceRange(100, 150).hashCode);
      expect(a == const PriceRange(100, 151), isFalse);
      expect(a.height, 50);
    });
  });

  group('movePriceRange', () {
    const base = PriceRange(100, 200);

    test('a positive dy (pointer down) shows higher prices', () {
      final moved = movePriceRange(base, 40, 400, 200);
      // 40 px of 400 px is a tenth of the height of 100.
      expect(moved.lo, closeTo(110, 1e-9));
      expect(moved.hi, closeTo(210, 1e-9));
    });

    test('a negative dy (pointer up) shows lower prices', () {
      final moved = movePriceRange(base, -80, 400, 200);
      expect(moved.lo, closeTo(80, 1e-9));
      expect(moved.hi, closeTo(180, 1e-9));
    });

    test('the shift scales with height / paneHeight (L1 keeps the height)', () {
      final moved = movePriceRange(base, 100, 200, 200);
      expect(moved.lo, closeTo(150, 1e-9));
      expect(moved.height, closeTo(100, 1e-9));
    });

    test('stops at zero (L2)', () {
      final moved = movePriceRange(base, -10000, 400, 200);
      expect(moved.lo, 0);
      expect(moved.hi, closeTo(100, 1e-9));
    });

    test('a base already below zero keeps its lowest price as the limit (L2)',
        () {
      const low = PriceRange(-5, 95);
      expect(movePriceRange(low, 0, 400, 90), low);
      final down = movePriceRange(low, -400, 400, 90);
      expect(down.lo, -5);
      expect(down.hi, closeTo(95, 1e-9));
      final up = movePriceRange(low, 40, 400, 90);
      expect(up.lo, closeTo(5, 1e-9));
    });

    test('stops at 10 x the highest high (L3)', () {
      final moved = movePriceRange(base, 1e9, 400, 200);
      expect(moved.lo, 2000);
      expect(moved.hi, closeTo(2100, 1e-9));
    });

    test('a base above the upper limit keeps its lowest price as the limit',
        () {
      const high = PriceRange(3000, 3100);
      expect(movePriceRange(high, 400, 400, 200).lo, 3000);
      expect(movePriceRange(high, -40, 400, 200).lo, closeTo(2990, 1e-9));
    });

    test('moving back from a limit moves at once (L4)', () {
      // The same base, the pointer far past the wall and then back a little:
      // the clamp applies to the result, so the way back has no dead zone.
      final atWall = movePriceRange(base, -10000, 400, 200);
      expect(atWall.lo, 0);
      // Back from -400 px (exactly at zero) by 4 px.
      final back = movePriceRange(base, -396, 400, 200);
      expect(back.lo, closeTo(1, 1e-9));
    });

    test('a pane without height or non-finite input returns the base', () {
      expect(movePriceRange(base, 40, 0, 200), base);
      expect(movePriceRange(base, 40, -5, 200), base);
      expect(movePriceRange(base, double.nan, 400, 200), base);
      expect(movePriceRange(base, double.infinity, 400, 200), base);
      expect(movePriceRange(base, 40, double.nan, 200), base);
      expect(movePriceRange(base, 40, 400, double.nan), base);
    });

    test('tiny prices keep their height and stop at zero', () {
      const tiny = PriceRange(0.00001100, 0.00001350);
      final up = movePriceRange(tiny, 40, 400, 0.00001300);
      expect(up.height, closeTo(tiny.height, 1e-15));
      expect(up.lo, greaterThan(tiny.lo));
      final down = movePriceRange(tiny, -10000, 400, 0.00001300);
      expect(down.lo, 0);
      expect(down.height, closeTo(tiny.height, 1e-15));
    });
  });

  group('PricePan', () {
    const shown = PriceRange(100, 200);

    test('inactive up to and at the threshold, in both directions (SC-005)',
        () {
      final pan = PricePan(const Offset(50, 100));
      expect(PricePan.threshold, 10);
      for (final dy in [0.0, 5.0, -5.0, 10.0, -10.0]) {
        expect(pan.update(Offset(80, 100 + dy), shown, 400, 200), isNull);
      }
      expect(pan.base, isNull);
    });

    test('activates past the threshold with the whole distance (G2)', () {
      final pan = PricePan(const Offset(50, 100));
      final moved = pan.update(const Offset(50, 120), shown, 400, 200);
      expect(pan.base, shown);
      // 20 px from the press: a twentieth of the height of 100.
      expect(moved, isNotNull);
      expect(moved!.lo, closeTo(105, 1e-9));
      expect(moved.hi, closeTo(205, 1e-9));
    });

    test('activates upwards too', () {
      final pan = PricePan(const Offset(50, 100));
      final moved = pan.update(const Offset(50, 89), shown, 400, 200);
      expect(moved!.lo, closeTo(100 - 11 / 4, 1e-9));
    });

    test('later updates ignore a changed shown range', () {
      final pan = PricePan(const Offset(50, 100));
      pan.update(const Offset(50, 120), shown, 400, 200);
      final later =
          pan.update(const Offset(50, 140), const PriceRange(0, 1), 400, 200);
      expect(pan.base, shown);
      expect(later!.lo, closeTo(110, 1e-9));
    });

    test('back within the threshold after activation still moves', () {
      final pan = PricePan(const Offset(50, 100));
      pan.update(const Offset(50, 120), shown, 400, 200);
      final back = pan.update(const Offset(50, 104), shown, 400, 200);
      expect(back!.lo, closeTo(101, 1e-9));
    });

    test('cancel() ends it for good (G6)', () {
      final pan = PricePan(const Offset(50, 100));
      pan.update(const Offset(50, 120), shown, 400, 200);
      pan.cancel();
      expect(pan.cancelled, isTrue);
      expect(pan.update(const Offset(50, 160), shown, 400, 200), isNull);
      final early = PricePan(const Offset(50, 100))..cancel();
      expect(early.update(const Offset(50, 160), shown, 400, 200), isNull);
      expect(early.base, isNull);
    });
  });
}
