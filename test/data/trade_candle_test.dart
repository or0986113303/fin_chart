import 'package:fin_chart/data/trade_candle.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:flutter_test/flutter_test.dart';

const Duration m15 = Duration(minutes: 15);
const Duration h1 = Duration(hours: 1);
const Duration h4 = Duration(hours: 4);
const Duration d1 = Duration(days: 1);
const Duration w1 = Duration(days: 7);

DateTime utc(int y, int mo, int d, [int h = 0, int mi = 0, int s = 0]) =>
    DateTime.utc(y, mo, d, h, mi, s);

Candle candle(DateTime time,
        {double open = 100,
        double high = 110,
        double low = 90,
        double close = 105,
        double volume = 10}) =>
    Candle(
      time: time,
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    );

void main() {
  group('periodStart', () {
    test('cuts intraday and daily periods at multiples since the epoch', () {
      final t = utc(2026, 11, 29, 13, 47, 31);
      expect(periodStart(t, m15), utc(2026, 11, 29, 13, 45));
      expect(periodStart(t, h1), utc(2026, 11, 29, 13));
      expect(periodStart(t, h4), utc(2026, 11, 29, 12));
      expect(periodStart(t, d1), utc(2026, 11, 29));
    });

    test('weekly periods start on Monday 00:00 UTC', () {
      // 2026-11-29 is a Sunday; its week started on Monday 2026-11-23.
      expect(periodStart(utc(2026, 11, 29, 23, 59), w1), utc(2026, 11, 23));
      expect(periodStart(utc(2026, 11, 30), w1), utc(2026, 11, 30));
      expect(periodStart(utc(2026, 11, 23, 0, 0, 1), w1), utc(2026, 11, 23));
      // The epoch was a Thursday: its week started on Monday 1969-12-29.
      expect(periodStart(utc(1970, 1, 1), w1), utc(1969, 12, 29));
    });

    test('a start is in UTC whatever the time zone of the input', () {
      final local = utc(2026, 11, 29, 13).toLocal();
      expect(periodStart(local, h1).isUtc, isTrue);
      expect(periodStart(local, h1), utc(2026, 11, 29, 13));
    });
  });

  group('foldTrade', () {
    final start = utc(2026, 11, 29, 12);
    final newest = candle(start);

    test('without a seed the trade waits (null)', () {
      expect(
        foldTrade(null, Trade(time: start, price: 1, size: 1), h1),
        isNull,
      );
    });

    test('a trade in the newest period updates high, low, close and volume',
        () {
      final up = foldTrade(
        newest,
        Trade(time: start.add(const Duration(minutes: 5)), price: 120, size: 2),
        h1,
      )!;
      expect(up.time, start);
      expect(up.open, 100);
      expect(up.high, 120);
      expect(up.low, 90);
      expect(up.close, 120);
      expect(up.volume, 12);
      expect(up.takerBuyVolume, isNull);

      final down = foldTrade(
        up,
        Trade(
            time: start.add(const Duration(minutes: 59)), price: 80, size: 0.5),
        h1,
      )!;
      expect(down.high, 120);
      expect(down.low, 80);
      expect(down.close, 80);
      expect(down.volume, 12.5);
    });

    test('a trade at the period start belongs to that period', () {
      final c = foldTrade(newest, Trade(time: start, price: 101, size: 1), h1)!;
      expect(c.time, start);
      expect(c.volume, 11);
    });

    test('a trade in a later period starts a new candle at its period start',
        () {
      final c = foldTrade(
        newest,
        Trade(time: utc(2026, 11, 29, 14, 20), price: 130, size: 3),
        h1,
      )!;
      expect(c.time, utc(2026, 11, 29, 14));
      expect(c.open, 130);
      expect(c.high, 130);
      expect(c.low, 130);
      expect(c.close, 130);
      expect(c.volume, 3);
    });

    test('a trade before the newest period is ignored (null)', () {
      expect(
        foldTrade(
          newest,
          Trade(
              time: start.subtract(const Duration(seconds: 1)),
              price: 1,
              size: 1),
          h1,
        ),
        isNull,
      );
    });

    test('works for every interval, weekly from Monday', () {
      final week = candle(utc(2026, 11, 23));
      final same = foldTrade(
        week,
        Trade(time: utc(2026, 11, 29, 23, 59), price: 111, size: 1),
        w1,
      )!;
      expect(same.time, utc(2026, 11, 23));
      expect(same.high, 111);
      final next = foldTrade(
        week,
        Trade(time: utc(2026, 11, 30, 0, 0, 1), price: 99, size: 1),
        w1,
      )!;
      expect(next.time, utc(2026, 11, 30));

      for (final interval in [m15, h1, h4, d1]) {
        final c = candle(periodStart(utc(2026, 11, 29, 13, 47), interval));
        final later = foldTrade(
          c,
          Trade(time: c.time.add(interval), price: 1, size: 1),
          interval,
        )!;
        expect(later.time, c.time.add(interval), reason: '$interval');
      }
    });
  });
}
