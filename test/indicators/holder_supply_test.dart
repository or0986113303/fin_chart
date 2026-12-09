import 'package:fin_chart/indicators/holder_supply.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:flutter_test/flutter_test.dart';

Candle _candle(DateTime time) =>
    Candle(time: time, open: 1, high: 1, low: 1, close: 1, volume: 1);

DateTime _d(int day) => DateTime.utc(2026, 11, day);

/// Days 2..20 of November with values (day, 100 + day); day 10 missing.
final HolderSeries _series = HolderSeries(
  coin: HolderCoin.btc,
  form: HolderForm.holdingTime,
  days: [
    for (var day = 2; day <= 20; day++)
      if (day != 10) HolderDay(_d(day), [day.toDouble(), 100.0 + day]),
  ],
);

void main() {
  group('holderSupplyForCandles (A1-A3)', () {
    test('daily candles take their UTC day', () {
      final candles = [for (var day = 1; day <= 22; day++) _candle(_d(day))];
      final values =
          holderSupplyForCandles(candles, const Duration(days: 1), _series);
      expect(values, hasLength(candles.length));
      expect(values[0], isNull, reason: 'before the history (A3)');
      expect(values[1], [2, 102]);
      expect(values[8], [9, 109]);
      expect(values[9], isNull, reason: 'a gap (A3)');
      expect(values[19], [20, 120]);
      expect(values[20], isNull, reason: 'not published yet');
    });

    for (final interval in const [
      Duration(minutes: 15),
      Duration(hours: 1),
      Duration(hours: 4),
    ]) {
      test('intraday candles ($interval) take the UTC day they fall in', () {
        final candles = [
          _candle(DateTime.utc(2026, 11, 5, 0)),
          _candle(DateTime.utc(2026, 11, 5, 23, 45)),
          _candle(DateTime.utc(2026, 11, 6, 3)),
        ];
        expect(holderSupplyForCandles(candles, interval, _series), [
          [5, 105],
          [5, 105],
          [6, 106],
        ]);
      });
    }

    test('local-time candle times use their UTC day', () {
      final local = DateTime.utc(2026, 11, 5, 23).toLocal();
      expect(
        holderSupplyForCandles(
            [_candle(local)], const Duration(hours: 1), _series),
        [
          [5, 105],
        ],
      );
    });

    test('weekly candles take the newest published day of their week (A2)', () {
      final candles = [
        _candle(_d(2)), // days 2..8
        _candle(_d(9)), // days 9..15, 10 missing
        _candle(_d(16)), // days 16..22, 21 and 22 missing
        _candle(_d(23)), // nothing published
      ];
      expect(
          holderSupplyForCandles(candles, const Duration(days: 7), _series), [
        [8, 108],
        [15, 115],
        [20, 120],
        null,
      ]);
    });

    test('no series: every value is null', () {
      final candles = [_candle(_d(5)), _candle(_d(6))];
      expect(holderSupplyForCandles(candles, const Duration(days: 1), null),
          [null, null]);
    });
  });

  group('holderAxisRange', () {
    test('visible values only, with 8 % padding, zero not included', () {
      final values = <List<double>?>[
        [1000, 9000],
        null,
        [2000, 5000],
        [0, 1],
      ];
      final range = holderAxisRange(values, 0, 2)!;
      // 1000..9000 and padding of 8 % of 8000.
      expect(range.$1, closeTo(1000 - 640, 1e-9));
      expect(range.$2, closeTo(9000 + 640, 1e-9));
    });

    test('a flat range is widened; no values give null', () {
      final flat = holderAxisRange([
        [5, 5],
      ], 0, 0)!;
      expect(flat.$1, lessThan(5));
      expect(flat.$2, greaterThan(5));
      expect(holderAxisRange([null, null], 0, 1), isNull);
      expect(holderAxisRange(const [], 0, -1), isNull);
    });
  });
}
