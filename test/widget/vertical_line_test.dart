import 'dart:ui';

import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/util/format.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:fin_chart/widgets/price_pan.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(800, 600);

const _intervals = {
  '15m': Duration(minutes: 15),
  '1h': Duration(hours: 1),
  '4h': Duration(hours: 4),
  '1d': Duration(days: 1),
  '1w': Duration(days: 7),
};

/// [count] candles of [interval] from [start], prices around 100.
List<Candle> _candlesOf(Duration interval, int count, {DateTime? start}) {
  final t0 = start ?? DateTime.utc(2024);
  return [
    for (var i = 0; i < count; i++)
      Candle(
        time: t0.add(interval * i),
        open: 100.0 + i % 7,
        high: 104.0 + i % 7,
        low: 97.0 + i % 7,
        close: 101.0 + i % 5,
        volume: 10.0 + i % 3,
      ),
  ];
}

VolumePane _volume(int n) => VolumePane(
      maLabel: 'MA20',
      ma: List<double?>.filled(n, 10),
      maColor: const Color(0xFF888888),
    );

CandleChartPainter _painterOf(
  List<Candle> candles, {
  Duration interval = const Duration(hours: 1),
  double visible = 120,
  double offset = 0,
  List<Drawing> drawings = const [],
  String? selectedDrawingId,
  List<SubPane> subPanes = const [],
  int pricePaneIndex = 0,
  PriceRange? priceRange,
  bool showDateLines = false,
  int? selected,
}) =>
    CandleChartPainter(
      candles: candles,
      overlays: const [],
      subPanes: subPanes,
      pricePaneIndex: pricePaneIndex,
      visible: visible,
      offset: offset,
      selected: selected,
      showTime: true,
      textColor: const Color(0xFF999999),
      gridColor: const Color(0xFF333333),
      interval: interval,
      drawings: drawings,
      selectedDrawingId: selectedDrawingId,
      priceRange: priceRange,
      showDateLines: showDateLines,
    );

List<RecordedInvocation> _record(CandleChartPainter p) {
  final canvas = TestRecordingCanvas();
  p.paint(canvas, _size);
  return canvas.invocations;
}

List<Symbol> _names(List<RecordedInvocation> calls) =>
    [for (final c in calls) c.invocation.memberName];

/// The index of each recorded vertical line: a `drawLine` from y 0 to the
/// plot height with the same x at both ends and a stroke of a drawing (the
/// crosshair's 0.5 and the grid's 0.5 are thinner).
List<int> _lineCalls(List<RecordedInvocation> calls, double plotHeight) => [
      for (var i = 0; i < calls.length; i++)
        if (calls[i].invocation.memberName == #drawLine)
          if (calls[i].invocation.positionalArguments
              case [final Offset a, final Offset b, final Paint paint]
              when a.dx == b.dx &&
                  a.dy == 0 &&
                  b.dy == plotHeight &&
                  paint.strokeWidth >= lineWidths.first)
            i,
    ];

/// Whether [call] draws on the time axis, below [plotHeight].
bool _onTimeAxis(RecordedInvocation call, double plotHeight) =>
    call.invocation.positionalArguments.any(
      (a) =>
          (a is Offset && a.dy >= plotHeight) ||
          (a is Rect && a.top >= plotHeight),
    );

/// The calls of [p] without the vertical line pass (save, clip, lines,
/// restore) and without anything on the time axis.
List<Symbol> _otherCalls(CandleChartPainter p) {
  final calls = _record(p);
  final plotH = p.frame(_size).layout.plotHeight;
  final lines = _lineCalls(calls, plotH);
  final skip = <int>{};
  if (lines.isNotEmpty) {
    final start = lines.first - 2;
    var end = lines.last + 1;
    while (calls[end].invocation.memberName != #restore) {
      end++;
    }
    for (var i = start; i <= end; i++) {
      skip.add(i);
    }
  }
  return [
    for (var i = 0; i < calls.length; i++)
      if (!skip.contains(i) && !_onTimeAxis(calls[i], plotH))
        calls[i].invocation.memberName,
  ];
}

/// Vertical lines through every pane (026, contract P1, P3, P5, P6).
void main() {
  const hour = Duration(hours: 1);
  final data = _candlesOf(hour, 300);
  final at = data[250].time;

  group('lines in view (P1, P6)', () {
    test('each line in view at xOfTime, in drawing order, no other', () {
      final drawings = <Drawing>[
        VerticalLine(id: 'd1', time: data[280].time),
        const HorizontalLine(id: 'd2', price: 103),
        VerticalLine(id: 'd3', time: at),
        VerticalLine(id: 'd4', time: data[10].time),
      ];
      final p = _painterOf(data, drawings: drawings);
      final f = p.frame(_size);
      final lines = p.verticalLines(_size);
      expect([for (final l in lines) l.line.id], ['d1', 'd3']);
      for (final l in lines) {
        expect(l.x, f.xOfTime(l.line.time));
      }
    });

    for (final MapEntry(key: name, value: step) in _intervals.entries) {
      test('$name: x equals xOfTime at the smallest and largest zoom (P6)', () {
        final candles = _candlesOf(
          step,
          1000,
          start: DateTime.utc(2026, 12).subtract(step * 1000),
        );
        final line = VerticalLine(id: 'd1', time: candles[995].time);
        for (final visible in [10.0, 1000.0]) {
          final p = _painterOf(
            candles,
            interval: step,
            visible: visible,
            drawings: [line],
          );
          final lines = p.verticalLines(_size);
          expect(lines, hasLength(1), reason: '$name at $visible');
          expect(lines.single.x, p.frame(_size).xOfTime(line.time));
        }
      });
    }
  });

  group('painting (P1)', () {
    test('one solid line through every pane, in its stroke', () {
      final line = VerticalLine(
        id: 'd1',
        time: at,
        style: DrawingStyle(color: drawingColors[3], size: 2),
      );
      for (final (count, pricePaneIndex) in [
        (0, 0),
        (1, 0),
        (1, 1),
        (3, 0),
        (3, 2),
        (3, 3),
      ]) {
        final p = _painterOf(
          data,
          drawings: [line],
          subPanes: [for (var i = 0; i < count; i++) _volume(300)],
          pricePaneIndex: pricePaneIndex,
        );
        final f = p.frame(_size);
        final calls = _record(p);
        final found = _lineCalls(calls, f.layout.plotHeight);
        expect(found, hasLength(1), reason: '$count / $pricePaneIndex');
        final args = calls[found.single].invocation.positionalArguments;
        final (:color, :width, dashed: _) =
            CandleChartPainter.strokeOf(line, false);
        expect((args[0] as Offset).dx, f.xOfTime(at));
        expect((args[2] as Paint).color.toARGB32(), color.toARGB32());
        expect((args[2] as Paint).strokeWidth, width);
        expect(CandleChartPainter.strokeOf(line, false).dashed, isFalse);
      }
    });

    test('after the panes and other drawings, before the last price label', () {
      final p = _painterOf(
        data,
        drawings: [
          VerticalLine(id: 'd1', time: at),
          const HorizontalLine(id: 'd2', price: 103),
        ],
        subPanes: [_volume(300), _volume(300)],
        showDateLines: true,
      );
      final f = p.frame(_size);
      final calls = _record(p);
      final names = _names(calls);
      final index = _lineCalls(calls, f.layout.plotHeight).single;
      // Under its own clip of the whole plot.
      expect(names[index - 2], #save);
      expect(names[index - 1], #clipRect);
      expect(
        calls[index - 1].invocation.positionalArguments.first,
        Rect.fromLTWH(0, 0, f.chartWidth, f.layout.plotHeight),
      );
      // Candles, volume bars and the date lines (025) come before it.
      expect(names.indexOf(#drawRawPoints), lessThan(index));
      // Rects inside the panes (candles, volume bars), not the labels on the
      // axes.
      final rectsInPanes = [
        for (var i = 0; i < calls.length; i++)
          if (names[i] == #drawRect)
            if (calls[i].invocation.positionalArguments.first case final Rect r
                when r.left < f.chartWidth && r.top < f.layout.plotHeight)
              i,
      ];
      expect(rectsInPanes, isNotEmpty);
      expect(rectsInPanes.last, lessThan(index));
      // The other drawing too (a horizontal line across the price pane).
      final hline = [
        for (var i = 0; i < calls.length; i++)
          if (names[i] == #drawLine)
            if (calls[i].invocation.positionalArguments
                case [final Offset a, final Offset b, _]
                when a.dy == b.dy && a.dy == f.yOf(103))
              i,
      ];
      expect(hline.single, lessThan(index));
      // The last price label (a box on the price axis) comes after it.
      final lastLabel = [
        for (var i = 0; i < calls.length; i++)
          if (names[i] == #drawRect &&
              (calls[i].invocation.positionalArguments.first as Rect).left ==
                  f.chartWidth)
            i,
      ];
      expect(lastLabel.first, greaterThan(index));
    });
  });

  group('where lines stand (P3)', () {
    test('a line of a shorter interval falls inside the longer candle', () {
      const day = Duration(days: 1);
      final daily = _candlesOf(day, 60);
      final moment = daily[50].time.add(const Duration(hours: 7));
      final p = _painterOf(
        daily,
        interval: day,
        visible: 60,
        drawings: [VerticalLine(id: 'd1', time: moment)],
      );
      final f = p.frame(_size);
      final x = p.verticalLines(_size).single.x;
      final left = f.xOfIndex(50) - f.candleWidth / 2;
      expect(x, closeTo(left + f.candleWidth * 7 / 24, 1e-6));
    });

    test('before the first candle when that area is in view', () {
      final few = _candlesOf(hour, 5);
      final before = few.first.time.subtract(hour * 2);
      final p = _painterOf(
        few,
        visible: 10,
        drawings: [VerticalLine(id: 'd1', time: before)],
      );
      final lines = p.verticalLines(_size);
      expect(lines, hasLength(1));
      expect(lines.single.x, greaterThan(0));
      expect(
        _lineCalls(_record(p), p.frame(_size).layout.plotHeight),
        hasLength(1),
      );
    });

    test('outside the visible span: not drawn, kept', () {
      final drawings = [
        VerticalLine(id: 'd1', time: data.first.time),
        VerticalLine(
          id: 'd2',
          time: data.last.time.add(const Duration(days: 30)),
        ),
      ];
      final p = _painterOf(data, drawings: drawings);
      expect(p.verticalLines(_size), isEmpty);
      expect(_lineCalls(_record(p), p.frame(_size).layout.plotHeight), isEmpty);
      expect(p.drawings, drawings);
    });

    test('a line within its stroke width outside the plot is kept', () {
      final p = _painterOf(data, drawings: [VerticalLine(id: 'd1', time: at)]);
      final f = p.frame(_size);
      final x0 = f.xOfTime(at);
      double offsetFor(double x) => (x - x0) / f.candleWidth;
      final inside = _painterOf(
        data,
        offset: offsetFor(f.chartWidth + 1),
        drawings: [VerticalLine(id: 'd1', time: at)],
      );
      expect(inside.verticalLines(_size), hasLength(1));
      final outside = _painterOf(
        data,
        offset: offsetFor(f.chartWidth + 10),
        drawings: [VerticalLine(id: 'd1', time: at)],
      );
      expect(outside.verticalLines(_size), isEmpty);
    });
  });

  group('selected (P2)', () {
    test('wider by 0.8, one handle in the middle of the price pane, solid', () {
      final line = VerticalLine(id: 'd1', time: at);
      final p = _painterOf(
        data,
        drawings: [line],
        selectedDrawingId: 'd1',
        subPanes: [_volume(300)],
      );
      final f = p.frame(_size);
      final calls = _record(p);
      final index = _lineCalls(calls, f.layout.plotHeight).single;
      final paint = calls[index].invocation.positionalArguments[2] as Paint;
      expect(
        paint.strokeWidth,
        CandleChartPainter.strokeOf(line, false).width + 0.8,
      );
      expect(CandleChartPainter.strokeOf(line, true).dashed, isFalse);
      final centre = Offset(
        f.xOfTime(at),
        f.layout.priceTop + f.layout.priceHeight / 2,
      );
      final handles = [
        for (var i = index; i < calls.length; i++)
          if (calls[i].invocation.memberName == #drawCircle &&
              calls[i].invocation.positionalArguments.first == centre)
            i,
      ];
      expect(handles, hasLength(2), reason: 'outer and inner circle');
      // Not selected: no handle.
      final plain = _record(_painterOf(data, drawings: [line]));
      expect(
        plain.where((c) =>
            c.invocation.memberName == #drawCircle &&
            c.invocation.positionalArguments.first == centre),
        isEmpty,
      );
    });
  });

  group('the time axis label (P4)', () {
    test('16 px high under the plot, centred, shifted in at the edges', () {
      final line = VerticalLine(id: 'd1', time: at);
      final p = _painterOf(data, drawings: [line]);
      final f = p.frame(_size);
      final x = f.xOfTime(at);
      final text = formatTime(at, withTime: true);
      final layout = CandleChartPainter.labelLayout(
        text,
        CandleChartPainter.labelTextOn(Color(line.style.color)),
      );
      final rect = p.verticalLabelRect(_size, line);
      expect(rect.height, 16);
      expect(rect.top, f.layout.plotHeight + 3);
      expect(rect.width, layout.width + 8);
      expect(rect.center.dx, closeTo(x, 1e-9));

      double offsetFor(double target) => (target - x) / f.candleWidth;
      final left = _painterOf(
        data,
        offset: offsetFor(2),
        drawings: [line],
      );
      expect(left.verticalLabelRect(_size, line).left, 0);
      final right = _painterOf(
        data,
        offset: offsetFor(f.chartWidth - 2),
        drawings: [line],
      );
      expect(
        right.verticalLabelRect(_size, line).right,
        closeTo(f.chartWidth, 1e-9),
      );
    });

    test('a box in the line colour with its text, after the time labels', () {
      final line = VerticalLine(
        id: 'd1',
        time: at,
        style: DrawingStyle(color: drawingColors[4], size: 1),
      );
      final p = _painterOf(data, drawings: [line]);
      final f = p.frame(_size);
      final rect = p.verticalLabelRect(_size, line);
      final calls = _record(p);
      final names = _names(calls);
      final box = [
        for (var i = 0; i < calls.length; i++)
          if (names[i] == #drawRect &&
              calls[i].invocation.positionalArguments.first == rect)
            i,
      ].single;
      final fill = calls[box].invocation.positionalArguments[1] as Paint;
      expect(fill.color.toARGB32(), line.style.color);
      expect(names[box + 1], #drawParagraph, reason: 'its text');
      final timeLabels = [
        for (var i = 0; i < calls.length; i++)
          if (names[i] == #drawParagraph &&
              (calls[i].invocation.positionalArguments[1] as Offset).dy ==
                  f.layout.plotHeight + 5)
            i,
      ];
      expect(timeLabels, isNotEmpty);
      expect(box, greaterThan(timeLabels.last));
    });

    test('daily charts show the date only', () {
      const day = Duration(days: 1);
      final daily = _candlesOf(day, 100);
      final line = VerticalLine(id: 'd1', time: daily[90].time);
      final p = CandleChartPainter(
        candles: daily,
        overlays: const [],
        visible: 60,
        offset: 0,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
        interval: day,
        drawings: [line],
      );
      final layout = CandleChartPainter.labelLayout(
        formatTime(line.time, withTime: false),
        CandleChartPainter.labelTextOn(Color(line.style.color)),
      );
      expect(p.verticalLabelRect(_size, line).width, layout.width + 8);
    });

    test('no label for a line outside the plot', () {
      final line = VerticalLine(id: 'd1', time: at);
      final base = _painterOf(data, drawings: [line]);
      final f = base.frame(_size);
      final x = f.xOfTime(at);
      final p = _painterOf(
        data,
        offset: (f.chartWidth + 1 - x) / f.candleWidth,
        drawings: [line],
      );
      expect(p.verticalLines(_size), hasLength(1), reason: 'within its width');
      final plotH = p.frame(_size).layout.plotHeight;
      final boxes = _record(p).where(
        (c) =>
            c.invocation.memberName == #drawRect &&
            (c.invocation.positionalArguments.first as Rect).top == plotH + 3,
      );
      expect(boxes, isEmpty);
    });
  });

  group('nothing else changes (P5)', () {
    test('ranges, layout, drawings, alerts, crosshair and the other calls', () {
      final others = <Drawing>[
        const HorizontalLine(id: 'd2', price: 103),
        TrendLine(
          id: 'd3',
          a: ChartPoint(data[240].time, 100),
          b: ChartPoint(data[290].time, 105),
        ),
      ];
      final withLines = [
        ...others,
        VerticalLine(id: 'd4', time: at),
        VerticalLine(id: 'd5', time: data[270].time),
      ];
      for (final range in [null, const PriceRange(90, 120)]) {
        CandleChartPainter make(List<Drawing> drawings) => _painterOf(
              data,
              drawings: drawings,
              subPanes: [_volume(300), _volume(300)],
              priceRange: range,
              selected: 260,
            );
        final on = make(withLines);
        final off = make(others);
        final fOn = on.frame(_size);
        final fOff = off.frame(_size);
        expect(fOn.lo, fOff.lo);
        expect(fOn.hi, fOff.hi);
        expect(fOn.layout.priceBottom, fOff.layout.priceBottom);
        expect(fOn.layout.subPaneTop(0), fOff.layout.subPaneTop(0));
        expect(fOn.layout.subPaneTop(1), fOff.layout.subPaneTop(1));
        expect(fOn.yOf(103), fOff.yOf(103));
        expect(
          hitDrawing(withLines, Offset(400, fOn.yOf(103)), fOn)?.id,
          'd2',
        );
        expect(_otherCalls(on), _otherCalls(off));
      }
    });
  });
}
