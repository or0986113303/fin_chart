import 'dart:ui';

import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:fin_chart/widgets/chart_viewport.dart';
import 'package:fin_chart/widgets/price_pan.dart';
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
  Size Function(TextNote note)? noteSize,
}) =>
    ChartFrame(
      candles: candles,
      overlays: overlays,
      bands: bands,
      viewport: ChartViewport(visible: visible, offset: offset),
      size: const Size(664, 422),
      layout: PaneLayout(plotHeight: 400, subPaneCount: 0, pricePaneIndex: 0),
      interval: hour,
      noteSize: noteSize,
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

    group('Fibonacci retracement', () {
      // First point at hour 16 and 112, second at hour 12 and 124 (set right
      // to left): the levels span x 120..360 and lie at 124 - 12 r, about
      // 26 px or more apart (18.8 px per price unit).
      final first = ChartPoint(t0.add(hour * 16), 112);
      final second = ChartPoint(t0.add(hour * 12), 124);
      final fib = FibRetracement(id: 'd4', first: first, second: second);
      final fx = f.xOfTime(first.time);
      final sx = f.xOfTime(second.time);
      final fy = f.yOf(first.price);
      final sy = f.yOf(second.price);

      test('its points are ends 0 and 1', () {
        expect(
            hitDrawing([fib], Offset(fx + 6, fy - 6), f), (id: 'd4', end: 0));
        expect(
            hitDrawing([fib], Offset(sx - 6, sy + 6), f), (id: 'd4', end: 1));
      });

      test('a level segment inside the time span is the whole drawing', () {
        // Level 0.5 at 118, 20 px right of the left end, where the joining
        // line is at 123.
        final y = f.yOf(118);
        expect(hitDrawing([fib], Offset(sx + 20, y + 8), f),
            (id: 'd4', end: null));
        // Level 0.236 near the right end, where the joining line is at 113.
        final y236 = f.yOf(fib.levels[1].price);
        expect(
            hitDrawing([fib], Offset(fx - 20, y236), f), (id: 'd4', end: null));
      });

      test('the joining line is the whole drawing', () {
        final mid = Offset((fx + sx) / 2, (fy + sy) / 2);
        // 15 % along the line it is at 122.2, about 19 px from level 0.236
        // (121.168) and 34 px from level 0 (124).
        final quarter = Offset(sx + (fx - sx) * 0.15, sy + (fy - sy) * 0.15);
        expect(hitDrawing([fib], quarter, f), (id: 'd4', end: null));
        expect(hitDrawing([fib], mid, f), (id: 'd4', end: null));
      });

      test('beside a level but outside the time span nothing is hit', () {
        final y = f.yOf(118);
        expect(hitDrawing([fib], Offset(sx - 40, y), f), isNull);
        expect(hitDrawing([fib], Offset(fx + 40, y), f), isNull);
        // Between two levels and off the joining line.
        final between =
            (f.yOf(fib.levels[3].price) + f.yOf(fib.levels[4].price)) / 2;
        expect(hitDrawing([fib], Offset(sx + 5, between), f), isNull);
      });

      test('a later drawing over it wins; an earlier one does not', () {
        const line = HorizontalLine(id: 'd1', price: 118);
        final y = f.yOf(118);
        expect(hitDrawing([fib, line], Offset(sx + 20, y), f)?.id, 'd1');
        expect(hitDrawing([line, fib], Offset(sx + 20, y), f)?.id, 'd4');
      });

      test('a flat retracement is hit on its one level', () {
        final flat = FibRetracement(
          id: 'd5',
          first: ChartPoint(t0.add(hour * 16), 118),
          second: ChartPoint(t0.add(hour * 12), 118),
        );
        expect(hitDrawing([flat], Offset((fx + sx) / 2, f.yOf(118) + 5), f),
            (id: 'd5', end: null));
      });

      test('far extension levels never widen the price range', () {
        CandleChartPainter painter(List<Drawing> drawings) =>
            CandleChartPainter(
              candles: hourly(20),
              overlays: const [],
              visible: 10,
              offset: 0,
              selected: null,
              showTime: true,
              textColor: const Color(0xFF000000),
              gridColor: const Color(0xFF000000),
              drawings: drawings,
              interval: hour,
            );
        // A rise from 110 to 130 puts level 4.618 at 130 - 4.618 * 20.
        final far = FibRetracement(
          id: 'd6',
          first: ChartPoint(t0.add(hour * 12), 1000),
          second: ChartPoint(t0.add(hour * 16), 2000),
        );
        final without = painter(const []).frame(const Size(664, 422));
        final withFar = painter([far]).frame(const Size(664, 422));
        expect(withFar.lo, without.lo);
        expect(withFar.hi, without.hi);
      });
    });

    group('text note', () {
      // Every note box is 80 x 20 here; the plot area is 600 wide with 60 px
      // per candle, so hour 14 is at x 240.
      Size fixed(TextNote note) => const Size(80, 20);
      final boxed = frameOf(hourly(20), noteSize: fixed);
      final note = TextNote(
        id: 'd7',
        at: ChartPoint(t0.add(hour * 14), 115),
        text: 'breakout',
      );

      test('the box starts at the anchor and is centred on it', () {
        expect(boxed.xOfTime(note.at.time), closeTo(240, 1e-9));
        expect(
          boxed.noteRect(note),
          Rect.fromLTWH(240, y115 - 10, 80, 20),
        );
      });

      test('a box at the right edge is shifted left to end at the plot edge',
          () {
        final right = TextNote(
          id: 'd8',
          at: ChartPoint(t0.add(hour * 19), 115),
          text: 'late',
        );
        // The anchor is at x 540; 540 + 80 would pass 600.
        final rect = boxed.noteRect(right);
        expect(rect.right, closeTo(600, 1e-9));
        expect(rect.left, closeTo(520, 1e-9));
      });

      test('inside the box (4 px more) or at the anchor hits the note', () {
        expect(hitDrawing([note], Offset(240 + 70, y115 + 5), boxed),
            (id: 'd7', end: null));
        expect(hitDrawing([note], Offset(240 + 83, y115 + 13), boxed),
            (id: 'd7', end: null));
        expect(hitDrawing([note], Offset(240 - 10, y115), boxed),
            (id: 'd7', end: null));
        expect(hitDrawing([note], Offset(240 + 90, y115), boxed), isNull);
        expect(hitDrawing([note], Offset(240 + 40, y115 + 16), boxed), isNull);
      });

      test('without noteSize only the anchor hits', () {
        expect(f.noteRect(note), Rect.fromLTWH(240, y115, 0, 0));
        expect(hitDrawing([note], Offset(240 + 8, y115), f),
            (id: 'd7', end: null));
        expect(hitDrawing([note], Offset(240 + 40, y115), f), isNull);
      });

      test('a note in the empty area keeps its x when a candle is appended',
          () {
        // Anchored two hours after the newest candle, with three empty slots
        // in view; the next candle moves the view by one slot (follow).
        final ahead = TextNote(
          id: 'd9',
          at: ChartPoint(t0.add(hour * 21), 115),
          text: 'next',
        );
        final before =
            frameOf(hourly(20), offset: -3, noteSize: fixed).noteRect(ahead);
        final after =
            frameOf(hourly(21), offset: -2, noteSize: fixed).noteRect(ahead);
        expect(before.left, closeTo(after.left, 1e-9));
        expect(before.left, closeTo(600 - 2 * 60, 1e-9));
      });

      test('a later note over a line wins', () {
        const line = HorizontalLine(id: 'd1', price: 115);
        expect(hitDrawing([line, note], Offset(260, y115), boxed)?.id, 'd7');
        expect(hitDrawing([note, line], Offset(260, y115), boxed)?.id, 'd1');
      });

      test(
          'a larger text size grows the box, its edge shift and hit area (013)',
          () {
        final measured =
            frameOf(hourly(20), noteSize: CandleChartPainter.noteBoxSize);
        final small = TextNote(
          id: 'd8',
          at: ChartPoint(t0.add(hour * 19), 115),
          text: 'late!',
        );
        final large = small.withStyle(
          const DrawingStyle(color: 0xFF42A5F5, size: 3),
        );
        final smallRect = measured.noteRect(small);
        final largeRect = measured.noteRect(large);
        expect(largeRect.height, greaterThan(smallRect.height));
        expect(largeRect.width, greaterThan(smallRect.width));
        // The anchor is at x 540; both boxes pass 600 and are shifted left.
        expect(largeRect.right, closeTo(600, 1e-9));
        expect(largeRect.left, lessThan(smallRect.left));
        final inLargeOnly = Offset(largeRect.left + 1, y115);
        expect(inLargeOnly.dx, lessThan(smallRect.left - 4));
        expect(hitDrawing([large], inLargeOnly, measured)?.id, 'd8');
        expect(hitDrawing([small], inLargeOnly, measured), isNull);
      });
    });
  });

  group('slotEnd (023)', () {
    test('the next candle start, and the newest start plus the interval', () {
      final f = frameOf(hourly(20));
      expect(f.slotEnd(0), t0.add(hour));
      expect(f.slotEnd(18), t0.add(hour * 19));
      expect(f.slotEnd(19), t0.add(hour * 20));
    });

    test('across a gap, up to the next candle start', () {
      final candles = [
        ...hourly(3),
        Candle(
          time: t0.add(hour * 10),
          open: 105,
          high: 110,
          low: 100,
          close: 106,
          volume: 1,
        ),
      ];
      expect(frameOf(candles).slotEnd(2), t0.add(hour * 10));
    });
  });

  group('moved price range (022)', () {
    ChartFrame moved(List<Candle> candles, PriceRange? range,
            {double offset = 0}) =>
        ChartFrame(
          candles: candles,
          viewport: ChartViewport(visible: 10, offset: offset),
          size: const Size(664, 422),
          layout:
              PaneLayout(plotHeight: 400, subPaneCount: 0, pricePaneIndex: 0),
          interval: hour,
          priceRange: range,
        );

    test('lo and hi are the given range whatever the candles in view', () {
      const range = PriceRange(500, 900);
      final f = moved(hourly(20), range);
      expect(f.lo, 500);
      expect(f.hi, 900);
      final scrolled = moved(hourly(20), range, offset: 8);
      expect(scrolled.lo, 500);
      expect(scrolled.hi, 900);
    });

    test('yOf and priceAt round trip, also where no candle reaches', () {
      final f = moved(hourly(20), const PriceRange(500, 900));
      expect(f.yOf(900), closeTo(0, 1e-9));
      expect(f.yOf(500), closeTo(400, 1e-9));
      for (final price in [520.0, 700.0, 899.5, 128.0]) {
        expect(f.priceAt(f.yOf(price)), closeTo(price, 1e-9));
      }
      expect(f.priceAt(100), closeTo(800, 1e-9));
    });

    test('without it the range is fitted as before', () {
      final f = moved(hourly(20), null);
      expect(f.lo, closeTo(108.86, 1e-9));
      expect(f.hi, closeTo(130.14, 1e-9));
    });
  });

  group('vertical lines (026, G1-G3)', () {
    // 20 hourly candles, 10 in view: slots of 60 px, candle 10 at x 0..60,
    // the newest (19) at x 540..600.
    test('slotStartAt: the start of the candle under x (G1)', () {
      final f = frameOf(hourly(20));
      expect(f.slotStartAt(0), t0.add(hour * 10));
      expect(f.slotStartAt(30), t0.add(hour * 10));
      expect(f.slotStartAt(59), t0.add(hour * 10));
      expect(f.slotStartAt(60), t0.add(hour * 11));
      expect(f.slotStartAt(599), t0.add(hour * 19));
      expect(f.slotStartAt(330).isUtc, isTrue);
    });

    test('slotStartAt: slots extrapolated past both ends (G1)', () {
      // The view moved 3 slots right of the newest and, on 5 candles,
      // 5 slots left of the first.
      final right = frameOf(hourly(20), offset: -3);
      expect(right.slotStartAt(599), t0.add(hour * 22));
      expect(right.slotStartAt(420), t0.add(hour * 20));
      final left = frameOf(hourly(5));
      expect(left.slotStartAt(0), t0.subtract(hour * 5));
      expect(left.slotStartAt(250), t0.subtract(hour * 1));
      expect(left.slotStartAt(300), t0);
    });

    test('slotStartAt on daily candles', () {
      const day = Duration(days: 1);
      final candles = [
        for (var i = 0; i < 20; i++)
          Candle(
            time: t0.add(day * i),
            open: 1,
            high: 2,
            low: 0.5,
            close: 1.5,
            volume: 1,
          ),
      ];
      final f = ChartFrame(
        candles: candles,
        overlays: const [],
        bands: const [],
        viewport: const ChartViewport(visible: 10, offset: 0),
        size: const Size(664, 422),
        layout: PaneLayout(plotHeight: 400, subPaneCount: 0, pricePaneIndex: 0),
        interval: day,
      );
      expect(f.slotStartAt(130), t0.add(day * 12));
    });

    test('inPlot: the corners in, just outside out', () {
      final f = frameOf(hourly(20));
      for (final p in const [
        Offset(0, 0),
        Offset(600, 0),
        Offset(0, 400),
        Offset(600, 400),
      ]) {
        expect(f.inPlot(p), isTrue, reason: '$p');
      }
      for (final p in const [
        Offset(-0.5, 10),
        Offset(600.5, 10),
        Offset(10, -0.5),
        Offset(10, 400.5),
      ]) {
        expect(f.inPlot(p), isFalse, reason: '$p');
      }
    });

    /// 20 hourly candles with one sub-pane below the price pane.
    ChartFrame withSubPane() => ChartFrame(
          candles: hourly(20),
          overlays: const [],
          bands: const [],
          viewport: const ChartViewport(visible: 10, offset: 0),
          size: const Size(664, 422),
          layout:
              PaneLayout(plotHeight: 400, subPaneCount: 1, pricePaneIndex: 0),
          interval: hour,
        );

    test('a vertical line is hit within 12 px in every pane (G2)', () {
      final f = withSubPane();
      final line = VerticalLine(id: 'd1', time: t0.add(hour * 15));
      final x = f.xOfTime(line.time);
      final priceY = f.layout.priceTop + 20;
      final subY = f.layout.subPaneTop(0) + 20;
      expect(f.inPricePane(Offset(x, subY)), isFalse);
      for (final y in [priceY, subY]) {
        expect(hitDrawing([line], Offset(x + 12, y), f), (id: 'd1', end: null));
        expect(hitDrawing([line], Offset(x - 12, y), f), (id: 'd1', end: null));
        expect(hitDrawing([line], Offset(x + 13, y), f), isNull);
      }
      expect(hitDrawing([line], Offset(x, 401), f), isNull);
      expect(hitDrawing([line], Offset(x, -1), f), isNull);
    });

    test('other kinds are still hit in the price pane only (G2)', () {
      final f = withSubPane();
      final subY = f.layout.subPaneTop(0) + 20;
      final price = f.priceAt(f.layout.priceTop + 50);
      final drawings = <Drawing>[
        HorizontalLine(id: 'd1', price: price),
        TrendLine(
          id: 'd2',
          a: ChartPoint(t0.add(hour * 11), price),
          b: ChartPoint(t0.add(hour * 18), price),
        ),
        FibRetracement(
          id: 'd3',
          first: ChartPoint(t0.add(hour * 11), price),
          second: ChartPoint(t0.add(hour * 18), price + 5),
        ),
        TextNote(id: 'd4', at: ChartPoint(t0.add(hour * 14), price), text: 'x'),
      ];
      for (final x in [100.0, 250.0, 400.0]) {
        expect(hitDrawing(drawings, Offset(x, subY), f), isNull);
      }
      expect(
        hitDrawing(
                drawings, Offset(f.xOfTime(t0.add(hour * 11)), f.yOf(price)), f)
            ?.id,
        isNotNull,
      );
    });

    test('vertical lines are tested first, the later one first (G3)', () {
      final f = frameOf(hourly(20));
      final at = t0.add(hour * 15);
      final x = f.xOfTime(at);
      final y = f.layout.priceTop + 200;
      final price = f.priceAt(y);
      final trend = TrendLine(
        id: 'd2',
        a: ChartPoint(t0.add(hour * 11), price),
        b: ChartPoint(t0.add(hour * 18), price),
      );
      final first = VerticalLine(id: 'd1', time: at);
      final second = VerticalLine(id: 'd3', time: at);
      // The trend line is drawn after the vertical line, yet the vertical
      // line, painted above every other drawing, is the one hit.
      expect(hitDrawing([first, trend], Offset(x, y), f)?.id, 'd1');
      expect(hitDrawing([first, trend, second], Offset(x, y), f)?.id, 'd3');
      // Away from the vertical lines the trend line is hit as before.
      expect(hitDrawing([first, trend], Offset(x + 60, y), f)?.id, 'd2');
    });
  });
}
