import 'package:fin_chart/indicators/moving_average.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sma', () {
    test('資料不足的位置為 null，其餘為視窗平均', () {
      expect(sma([1, 2, 3, 4, 5], 3), [null, null, 2.0, 3.0, 4.0]);
    });

    test('週期為 1 時等於原始資料', () {
      expect(sma([3, 5, 7], 1), [3.0, 5.0, 7.0]);
    });

    test('資料筆數少於週期時全部為 null', () {
      expect(sma([1, 2], 200), [null, null]);
    });

    test('空資料回傳空串列', () {
      expect(sma([], 100), isEmpty);
    });

    test('週期不合法時拋出 ArgumentError', () {
      expect(() => sma([1, 2, 3], 0), throwsArgumentError);
    });

    test('MA200 在第 200 筆開始有值', () {
      final values = [for (var i = 1; i <= 250; i++) i.toDouble()];
      final result = sma(values, 200);
      expect(result[198], isNull);
      // 1..200 的平均
      expect(result[199], closeTo(100.5, 1e-9));
      // 51..250 的平均
      expect(result[249], closeTo(150.5, 1e-9));
    });
  });

  group('ema', () {
    test('以 SMA 作為起始值並套用平滑係數', () {
      final result = ema([10, 11, 12, 13, 20], 3);
      expect(result[0], isNull);
      expect(result[1], isNull);
      expect(result[2], closeTo(11, 1e-9));
      expect(result[3], closeTo(12, 1e-9));
      expect(result[4], closeTo(16, 1e-9));
    });

    test('資料筆數少於週期時全部為 null', () {
      expect(ema([1, 2], 5), [null, null]);
    });

    test('週期不合法時拋出 ArgumentError', () {
      expect(() => ema([1, 2, 3], -1), throwsArgumentError);
    });
  });

  test('movingAverage 依設定選擇演算法', () {
    const values = <double>[10, 11, 12, 13, 20];
    const smaConfig =
        IndicatorConfig(type: MaType.sma, period: 3, colorValue: 0xFFFFFFFF);
    const emaConfig =
        IndicatorConfig(type: MaType.ema, period: 3, colorValue: 0xFFFFFFFF);
    expect(movingAverage(values, smaConfig).last, closeTo(15, 1e-9));
    expect(movingAverage(values, emaConfig).last, closeTo(16, 1e-9));
  });
}
