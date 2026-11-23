import 'package:fin_chart/data/candle_merge.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:flutter_test/flutter_test.dart';

Candle _c(int hour, double close, {double? takerBuyVolume = 1}) => Candle(
      time: DateTime.utc(2024, 1, 1, hour),
      open: 100,
      high: 110,
      low: 90,
      close: close,
      volume: 2,
      takerBuyVolume: takerBuyVolume,
    );

void main() {
  group('mergeCandle', () {
    test('an empty list becomes the update alone', () {
      final result = mergeCandle([], _c(0, 101));
      expect(result, isNotNull);
      expect(result!.single.close, 101);
    });

    test('the same start time replaces the newest candle', () {
      final candles = [_c(0, 100), _c(1, 101)];
      final result = mergeCandle(candles, _c(1, 105))!;
      expect(result, hasLength(2));
      expect(result.last.close, 105);
      expect(result.first.close, 100);
      expect(candles.last.close, 101, reason: 'input list is not changed');
    });

    test('a later start time appends', () {
      final result = mergeCandle([_c(0, 100), _c(1, 101)], _c(2, 102))!;
      expect(result, hasLength(3));
      expect(result.last.time, DateTime.utc(2024, 1, 1, 2));
      expect(result.last.close, 102);
    });

    test('an earlier start time is ignored', () {
      expect(mergeCandle([_c(0, 100), _c(1, 101)], _c(0, 99)), isNull);
    });

    test('the result is never the input instance', () {
      final candles = [_c(0, 100)];
      expect(identical(mergeCandle(candles, _c(0, 100)), candles), isFalse);
      expect(identical(mergeCandle(candles, _c(1, 100)), candles), isFalse);
    });

    test('an update without taker buy volume keeps it null', () {
      final result = mergeCandle(
        [_c(0, 100), _c(1, 101)],
        _c(1, 103, takerBuyVolume: null),
      )!;
      expect(result.last.takerBuyVolume, isNull);
      expect(result.first.takerBuyVolume, 1);
    });
  });

  group('mergeCandles', () {
    test('an empty buffer returns a new list equal to the fetched one', () {
      final fetched = [_c(0, 100), _c(1, 101)];
      final result = mergeCandles(fetched, const []);
      expect(identical(result, fetched), isFalse);
      expect(result, orderedEquals(fetched));
    });

    test('buffered updates are applied in order', () {
      final result = mergeCandles(
        [_c(0, 100), _c(1, 101)],
        [_c(1, 102), _c(2, 103), _c(2, 104)],
      );
      expect(result.map((c) => c.close), [100, 102, 104]);
    });

    test('older buffered updates are skipped', () {
      final result = mergeCandles(
        [_c(0, 100), _c(1, 101), _c(2, 102)],
        [_c(0, 90), _c(2, 105)],
      );
      expect(result.map((c) => c.close), [100, 101, 105]);
    });
  });
}
