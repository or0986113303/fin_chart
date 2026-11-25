import 'dart:ui';

import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:fin_chart/widgets/chart_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime t0 = DateTime.utc(2024, 11, 24);
const Duration hour = Duration(hours: 1);

/// Hourly candles from [t0]: low 100 + i, high 110 + i.
List<Candle> hourly(int count) => [
      for (var i = 0; i < count; i++)
        Candle(
          time: t0.add(hour * i),
          open: 105.0 + i,
          high: 110.0 + i,
          low: 100.0 + i,
          close: 106.0 + i,
          volume: 1,
        ),
    ];

/// 664 x 422: a 600 wide plot area and a 400 high price pane (no sub-panes).
ChartFrame frameOf(
  List<Candle> candles, {
  double visible = 10,
  double offset = 0,
  List<ChartOverlay> overlays = const [],
  List<ChartBand> bands = const [],
}) =>
    ChartFrame(
      candles: candles,
      overlays: overlays,
      bands: bands,
      viewport: ChartViewport(visible: visible, offset: offset),
      size: const Size(664, 422),
      layout: PaneLayout(plotHeight: 400, subPaneCount: 0, pricePaneIndex: 0),
      interval: hour,
    );

void main() {
  group('price range', () {
    test('visible candles with 6 % padding', () {
      final f = frameOf(hourly(20));
      expect(f.first, 10);
      expect(f.last, 19);
      // Lows 110..119, highs 120..129: range 19, padding 1.14.
      expect(f.lo, closeTo(108.86, 1e-9));
      expect(f.hi, closeTo(130.14, 1e-9));
    });

    test('overlays and band edges in view widen it, others do not', () {
      final overlay = List<double?>.filled(20, null)
        ..[15] = 200
        ..[5] = 1000;
      final lower = List<double?>.filled(20, null)..[12] = 50;
      final upper = List<double?>.filled(20, null)..[12] = 120;
      final f = frameOf(
        hourly(20),
        overlays: [
          ChartOverlay(
              label: 'MA', color: const Color(0xFF000000), values: overlay),
        ],
        bands: [
          ChartBand(
            label: 'BB',
            color: const Color(0xFF000000),
            upper: upper,
            middle: List<double?>.filled(20, null),
            lower: lower,
          ),
        ],
      );
      expect(f.lo, closeTo(50 - 150 * 0.06, 1e-9));
      expect(f.hi, closeTo(200 + 150 * 0.06, 1e-9));
    });

    test('a flat range is one unit high before padding', () {
      final flat = [
        for (var i = 0; i < 12; i++)
          Candle(
            time: t0.add(hour * i),
            open: 100,
            high: 100,
            low: 100,
            close: 100,
            volume: 1,
          ),
      ];
      final f = frameOf(flat);
      expect(f.lo, closeTo(100 - 0.06, 1e-9));
      expect(f.hi, closeTo(101.06, 1e-9));
    });
  });

  group('price and y', () {
    test('the range spans the price pane', () {
      final f = frameOf(hourly(20));
      expect(f.yOf(f.hi), closeTo(0, 1e-9));
      expect(f.yOf(f.lo), closeTo(400, 1e-9));
    });

    test('yOf and priceAt round trip', () {
      final f = frameOf(hourly(20));
      for (final price in [100.0, 115.5, 131.0]) {
        expect(f.priceAt(f.yOf(price)), closeTo(price, 1e-9));
      }
      for (final y in [0.0, 123.4, 400.0]) {
        expect(f.yOf(f.priceAt(y)), closeTo(y, 1e-9));
      }
    });

    test('a price pane below a sub-pane starts lower', () {
      final f = ChartFrame(
        candles: hourly(20),
        viewport: const ChartViewport(visible: 10),
        size: const Size(664, 422),
        layout: PaneLayout(plotHeight: 400, subPaneCount: 1, pricePaneIndex: 1),
        interval: hour,
      );
      // One sub-pane takes 30 % (120) above the price pane.
      expect(f.yOf(f.hi), closeTo(120, 1e-9));
      expect(f.yOf(f.lo), closeTo(400, 1e-9));
      expect(f.inPricePane(const Offset(10, 100)), isFalse);
      expect(f.inPricePane(const Offset(10, 130)), isTrue);
    });
  });

  group('time and x', () {
    test('xOfIndex is the centre of the candle slot', () {
      final f = frameOf(hourly(20));
      expect(f.chartWidth, 600);
      expect(f.candleWidth, 60);
      expect(f.xOfIndex(19), 570);
      expect(f.xOfIndex(10), 30);
    });

    test('a candle start is its left edge, half an hour its centre', () {
      final f = frameOf(hourly(20));
      expect(f.xOfTime(t0.add(hour * 19)), 540);
      expect(f.xOfTime(t0.add(hour * 19 + const Duration(minutes: 30))), 570);
    });

    test('times before the first and after the newest are extrapolated', () {
      final f = frameOf(hourly(20), offset: -5);
      // end = 25: candle 19 starts at 600 - (25 - 19) * 60 = 240.
      expect(f.xOfTime(t0.add(hour * 19)), 240);
      expect(f.xOfTime(t0.add(hour * 22)), 420);
      expect(f.xOfTime(t0.subtract(hour * 2)), 600 - 27 * 60);
    });

    test('a gap between candles is interpolated over one slot', () {
      final candles = hourly(20);
      // Candle 19 starts three hours after candle 18.
      candles[19] = Candle(
        time: t0.add(hour * 21),
        open: 1,
        high: 2,
        low: 1,
        close: 2,
        volume: 1,
      );
      final f = frameOf(candles);
      expect(f.xOfTime(t0.add(hour * 18)), 480);
      expect(f.xOfTime(t0.add(hour * 19 + const Duration(minutes: 30))), 510);
      expect(f.xOfTime(t0.add(hour * 21)), 540);
    });

    test('timeAt is the inverse of xOfTime', () {
      final f = frameOf(hourly(20), offset: -3);
      for (final time in [
        t0.add(hour * 12),
        t0.add(hour * 15 + const Duration(minutes: 20)),
        t0.add(hour * 21),
        t0.subtract(hour * 3),
      ]) {
        expect(f.timeAt(f.xOfTime(time)), time, reason: '$time');
      }
      expect(f.timeAt(f.xOfTime(t0)).isUtc, isTrue);
    });
  });

  group('hitDrawing', () {
    final f = frameOf(hourly(20));
    final y115 = f.yOf(115);

    test('within 12 px of a horizontal line', () {
      const lines = [HorizontalLine(id: 'd1', price: 115)];
      expect(
          hitDrawing(lines, Offset(300, y115 + 11), f), (id: 'd1', end: null));
      expect(
          hitDrawing(lines, Offset(300, y115 - 11), f), (id: 'd1', end: null));
      expect(hitDrawing(lines, Offset(300, y115 + 13), f), isNull);
    });

    test('outside the price pane nothing is hit', () {
      const lines = [HorizontalLine(id: 'd1', price: 115)];
      expect(hitDrawing(lines, Offset(620, y115), f), isNull);
    });

    test('the last drawn wins', () {
      const lines = [
        HorizontalLine(id: 'd1', price: 115),
        HorizontalLine(id: 'd2', price: 115.1),
      ];
      expect(hitDrawing(lines, Offset(300, y115), f)?.id, 'd2');
    });

    test('trend line ends and body', () {
      final a = ChartPoint(t0.add(hour * 11), 112);
      final b = ChartPoint(t0.add(hour * 17), 124);
      final lines = [TrendLine(id: 'd3', a: a, b: b)];
      final ax = f.xOfTime(a.time);
      final bx = f.xOfTime(b.time);
      final ay = f.yOf(a.price);
      final by = f.yOf(b.price);
      expect(hitDrawing(lines, Offset(ax + 8, ay + 8), f), (id: 'd3', end: 0));
      expect(hitDrawing(lines, Offset(bx - 6, by), f), (id: 'd3', end: 1));
      final mid = Offset((ax + bx) / 2, (ay + by) / 2);
      expect(hitDrawing(lines, mid + const Offset(0, 10), f),
          (id: 'd3', end: null));
      expect(hitDrawing(lines, mid + const Offset(0, 40), f), isNull);
      // Beyond the later end the segment ends.
      expect(
          hitDrawing(
              lines, Offset(bx + 40, by - 40 * (ay - by) / (bx - ax)), f),
          isNull);
    });
  });
}
