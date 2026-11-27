import 'dart:io';
import 'dart:math' as math;

import 'package:fin_chart/data/coin_metrics_repository.dart';
import 'package:fin_chart/indicators/mvrv.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/mvrv_day.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

final DateTime d0 = DateTime.utc(2024, 1, 1);

/// The Z-Score of the last of [days] computed in two passes (mean, then
/// variance), independently of [mvrvZScore].
double? twoPass(List<MvrvDay> days) {
  final values = [for (final d in days) d.marketValue];
  final mean = values.reduce((a, b) => a + b) / values.length;
  final variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          values.length;
  final sd = math.sqrt(variance);
  if (sd == 0) {
    return null;
  }
  final last = days.last;
  return (last.marketValue - last.realizedValue) / sd;
}

/// A candle starting at [time]; only the time matters here.
Candle candleAt(DateTime time) => Candle(
      time: time,
      open: 1,
      high: 1,
      low: 1,
      close: 1,
      volume: 1,
    );

/// [count] daily candles from [start].
List<Candle> dailyCandles(DateTime start, int count) => [
      for (var i = 0; i < count; i++) candleAt(start.add(Duration(days: i))),
    ];

DateTime day(int i) => d0.add(Duration(days: i));

void main() {
  group('mvrvZScore', () {
    test('three hand-computed days; the first has no deviation', () {
      final days =
          mvrvDays(d0, 3, marketValue: (i) => 100.0 * (i + 1), mvrv: (_) => 2);
      final z = mvrvZScore(days);
      expect(z.containsKey(d0), isFalse);
      expect(z[d0.add(const Duration(days: 1))], closeTo(2, 1e-12));
      expect(
        z[d0.add(const Duration(days: 2))],
        closeTo(150 / math.sqrt(20000 / 3), 1e-12),
      );
    });

    test('a constant market value has no Z-Score', () {
      final days = mvrvDays(d0, 5, marketValue: (_) => 100, mvrv: (_) => 2);
      expect(mvrvZScore(days), isEmpty);
    });

    test('no days give no values', () {
      expect(mvrvZScore(const []), isEmpty);
    });

    test('6 000 days match a two-pass computation', () {
      // Market values of the size of Bitcoin's (1e9 .. 1e12), swinging.
      final days = mvrvDays(
        d0,
        6000,
        marketValue: (i) => 1e9 * (1 + i / 10) * (1.5 + math.sin(i / 300)),
        mvrv: (i) => 1 + 0.8 * math.sin(i / 400).abs(),
      );
      final z = mvrvZScore(days);
      expect(z, hasLength(5999));
      for (final i in [1, 2, 10, 500, 2999, 5999]) {
        final expected = twoPass(days.sublist(0, i + 1))!;
        expect(
          z[days[i].day]!,
          closeTo(expected, expected.abs() * 1e-9 + 1e-12),
          reason: 'day $i',
        );
      }
    });
  });

  group('mvrvForCandles on daily candles', () {
    const oneDay = Duration(days: 1);

    test(
        'a candle takes its own UTC day; before the series, a gap and the '
        'newest unpublished day are null', () {
      final z = {day(1): 0.5, day(2): 1.25, day(4): -0.3};
      final values = mvrvForCandles(dailyCandles(d0, 6), oneDay, z);
      expect(values, [null, 0.5, 1.25, null, -0.3, null]);
    });

    test('a start time in another zone still uses its UTC day', () {
      final z = {day(1): 0.5, day(2): 1.25};
      // 23:00 UTC on day 1, as a local time.
      final late = DateTime.utc(2024, 1, 2, 23).toLocal();
      expect(mvrvForCandles([candleAt(late)], oneDay, z), [0.5]);
    });

    test('no values give one null per candle', () {
      expect(mvrvForCandles(dailyCandles(d0, 3), oneDay, const {}),
          [null, null, null]);
      expect(mvrvForCandles(const [], oneDay, {day(0): 1}), isEmpty);
    });
  });

  group('mvrvForCandles on intraday candles', () {
    final z = {day(1): 0.5, day(2): 1.25};

    /// Candles of [step] from 22:00 UTC on day 1 to 02:00 UTC on day 3.
    List<Candle> intraday(Duration step) => [
          for (var t = day(1).add(const Duration(hours: 22));
              t.isBefore(day(3).add(const Duration(hours: 2)));
              t = t.add(step))
            candleAt(t),
        ];

    for (final (name, step) in [
      ('1h', const Duration(hours: 1)),
      ('15m', const Duration(minutes: 15)),
      ('4h', const Duration(hours: 4)),
    ]) {
      test('$name candles share their UTC day and step at 00:00 UTC', () {
        final candles = intraday(step);
        final values = mvrvForCandles(candles, step, z);
        for (var i = 0; i < candles.length; i++) {
          final t = candles[i].time;
          final expected = t.isBefore(day(2))
              ? 0.5
              : t.isBefore(day(3))
                  ? 1.25
                  : null;
          expect(values[i], expected, reason: '$t');
        }
      });
    }
  });

  group('mvrvForCandles on weekly candles', () {
    const oneWeek = Duration(days: 7);
    // d0 is a Monday, as Binance weekly candles start.
    List<Candle> weeks(int count) => [
          for (var i = 0; i < count; i++) candleAt(day(i * 7)),
        ];

    test('a week takes the latest published day inside it', () {
      final z = {day(0): 0.1, day(3): 0.4, day(6): 0.7, day(7): 1.0};
      expect(mvrvForCandles(weeks(2), oneWeek, z), [0.7, 1.0]);
    });

    test('a day of the next week never counts', () {
      final z = {day(2): 0.3, day(7): 1.0};
      expect(mvrvForCandles(weeks(1), oneWeek, z), [0.3]);
    });

    test('a week without published days is null', () {
      final z = {day(1): 0.2, day(15): 1.6};
      expect(mvrvForCandles(weeks(3), oneWeek, z), [0.2, null, 1.6]);
    });

    test('the current week shows its latest day before its last is published',
        () {
      // Week 1 runs to day 13; only days 7 to 9 are published so far.
      final z = {day(6): 0.6, day(7): 0.7, day(8): 0.8, day(9): 0.9};
      expect(mvrvForCandles(weeks(2), oneWeek, z), [0.6, 0.9]);
    });

    test('a start time in another zone still uses its UTC days', () {
      final z = {day(6): 0.6, day(7): 0.7};
      expect(mvrvForCandles([candleAt(day(0).toLocal())], oneWeek, z), [0.6]);
    });
  });

  group('mvrvLatest', () {
    test('the latest day and its value, whatever the map order', () {
      final latest = mvrvLatest({day(4): -0.3, day(1): 0.5, day(2): 1.25});
      expect(latest?.day, day(4));
      expect(latest?.value, -0.3);
    });

    test('no values give null', () {
      expect(mvrvLatest(const {}), isNull);
    });
  });

  group('SC-002: recorded BTC days', () {
    // The first 348 days of Bitcoin's series as the Coin Metrics Community
    // API answered them (recorded on 2026-11-26).
    final days = parseMvrvDays(
      File('test/indicators/fixtures/btc_mvrv_2010_2011.json')
          .readAsStringSync(),
    );

    test('five sampled days match a two-pass computation to two decimals', () {
      expect(days, hasLength(348));
      final candles = [for (final d in days) candleAt(d.day)];
      final values =
          mvrvForCandles(candles, const Duration(days: 1), mvrvZScore(days));
      for (final i in [1, 30, 120, 250, 347]) {
        final expected = twoPass(days.sublist(0, i + 1))!;
        expect(values[i], closeTo(expected, 0.005), reason: '${days[i].day}');
      }
    });
  });

  group('mvrvAxisRange', () {
    test('always includes zero', () {
      final (lo, hi) = mvrvAxisRange([2, 3, null]);
      expect(lo, lessThan(0));
      expect(hi, greaterThan(3));
      final (lo2, hi2) = mvrvAxisRange([-3, -2]);
      expect(lo2, lessThan(-3));
      expect(hi2, greaterThan(0));
    });

    test('widens to extreme values with the sub-pane padding', () {
      final (lo, hi) = mvrvAxisRange([10, -1, null, 4]);
      // 11 wide, 8 % on each side.
      expect(lo, closeTo(-1 - 0.88, 1e-9));
      expect(hi, closeTo(10 + 0.88, 1e-9));
    });

    test('is not raised to the upper zone when the values stay low', () {
      final (_, hi) = mvrvAxisRange([0.5, 1.5, 2]);
      expect(hi, lessThan(7));
    });

    test('no values give (-1, 1)', () {
      expect(mvrvAxisRange(const []), (-1.0, 1.0));
      expect(mvrvAxisRange(const [null, null]), (-1.0, 1.0));
    });
  });
}
