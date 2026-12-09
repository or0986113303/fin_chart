import 'dart:ui';

import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/date_period.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:fin_chart/widgets/price_pan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

CandleChartPainter _painterOf(
  List<Candle> candles, {
  Duration interval = const Duration(days: 1),
  double visible = 120,
  double offset = 0,
  bool showDateLines = true,
  bool moonPhases = false,
  PriceRange? priceRange,
  List<SubPane> subPanes = const [],
  int pricePaneIndex = 0,
  List<Drawing> drawings = const [],
  String? selectedDrawingId,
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
      priceRange: priceRange,
      drawings: drawings,
      selectedDrawingId: selectedDrawingId,
      moonPhases: moonPhases,
      showDateLines: showDateLines,
    );

/// The period starts the contract expects in view (P2), computed from the
/// frame independently of the painter.
List<DateTime> _expectedStarts(CandleChartPainter p, {Size at = _size}) {
  final f = p.frame(at);
  final first = p.candles.first.time;
  final left = f.timeAt(0);
  return periodStarts(
    left.isBefore(first) ? first : left,
    f.timeAt(f.chartWidth).add(const Duration(milliseconds: 1)),
    datePeriodFor(p.interval),
  );
}

/// Every entry is an expected start, at its moment's x, none missing.
void _expectLinesMatchFrame(CandleChartPainter p, {Size at = _size}) {
  final f = p.frame(at);
  final lines = p.dateLines(at);
  expect([for (final l in lines) l.time], _expectedStarts(p, at: at));
  for (final l in lines) {
    expect(l.x, f.xOfTime(l.time));
  }
}

List<RecordedInvocation> _record(CandleChartPainter p) {
  final canvas = TestRecordingCanvas();
  p.paint(canvas, _size);
  return canvas.invocations;
}

List<Symbol> _names(List<RecordedInvocation> calls) =>
    [for (final c in calls) c.invocation.memberName];

/// Vertical date lines across every pane (025, contract P1-P6).
void main() {
  group('lines off (P1)', () {
    test('no entries and no points; every other call as with lines on', () {
      final data = _candlesOf(const Duration(days: 1), 300);
      final off = _painterOf(data, showDateLines: false);
      final on = _painterOf(data);
      expect(off.dateLines(_size), isEmpty);
      final offCalls = _names(_record(off));
      expect(offCalls, isNot(contains(#drawRawPoints)));
      expect(on.dateLines(_size), isNotEmpty);
      expect(
        _names(_record(on)).where((n) => n != #drawRawPoints).toList(),
        offCalls,
      );
    });

    test('off is the default', () {
      final p = CandleChartPainter(
        candles: _candlesOf(const Duration(days: 1), 300),
        overlays: const [],
        visible: 120,
        offset: 0,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
      );
      expect(p.showDateLines, isFalse);
      expect(p.dateLines(_size), isEmpty);
      expect(const CandleChart(candles: []).showDateLines, isFalse);
    });
  });

  group('lines on (P2)', () {
    test('1h: every 00:00 UTC in view and nothing else', () {
      final data = _candlesOf(const Duration(hours: 1), 300);
      final p = _painterOf(data, interval: const Duration(hours: 1));
      final lines = p.dateLines(_size);
      expect(lines, isNotEmpty);
      for (final l in lines) {
        expect(l.time, DateTime.utc(l.time.year, l.time.month, l.time.day));
      }
      _expectLinesMatchFrame(p);
    });

    for (final MapEntry(key: name, value: step) in _intervals.entries) {
      test('$name: the starts of its period at the smallest and largest zoom',
          () {
        final data = _candlesOf(
          step,
          1000,
          start: DateTime.utc(2026, 12).subtract(step * 1000),
        );
        final period = datePeriodFor(step);
        for (final visible in [10.0, 1000.0]) {
          final p = _painterOf(data, interval: step, visible: visible);
          _expectLinesMatchFrame(p);
          for (final l in p.dateLines(_size)) {
            expect(periodStarts(l.time, l.time.add(step), period), [l.time]);
          }
        }
        expect(
          _painterOf(data, interval: step, visible: 1000).dateLines(_size),
          isNotEmpty,
        );
      });
    }
  });

  group('positions and bounds (P3)', () {
    test('January 1st inside a weekly candle lies between its slot edges', () {
      // 2025-01-01 is a Wednesday; the weekly candle opened on 2024-12-30.
      const week = Duration(days: 7);
      final data = _candlesOf(week, 60, start: DateTime.utc(2024, 3, 4));
      final i = data.indexWhere((c) => c.time == DateTime.utc(2024, 12, 30));
      expect(i, greaterThan(0));
      final p = _painterOf(data, interval: week, visible: 60);
      final f = p.frame(_size);
      final line =
          p.dateLines(_size).singleWhere((l) => l.time == DateTime.utc(2025));
      final left = f.xOfIndex(i) - f.candleWidth / 2;
      expect(line.x, greaterThan(left));
      expect(line.x, lessThan(left + f.candleWidth));
      expect(line.x, closeTo(left + f.candleWidth * 2 / 7, 1e-6));
    });

    test('the empty area right of the newest candle has its lines', () {
      final data = _candlesOf(const Duration(hours: 1), 300);
      final p = _painterOf(
        data,
        interval: const Duration(hours: 1),
        offset: -60,
      );
      final after = [
        for (final l in p.dateLines(_size))
          if (l.time.isAfter(data.last.time)) l,
      ];
      expect(after, isNotEmpty);
      _expectLinesMatchFrame(p);
    });

    test('none before the first candle', () {
      final data = _candlesOf(
        const Duration(hours: 1),
        30,
        start: DateTime.utc(2024, 1, 5, 7),
      );
      final p = _painterOf(data, interval: const Duration(hours: 1));
      final f = p.frame(_size);
      expect(
        periodStarts(f.timeAt(0), data.first.time, DatePeriod.day),
        isNotEmpty,
        reason: 'the plot shows midnights before the first candle',
      );
      for (final l in p.dateLines(_size)) {
        expect(l.time.isBefore(data.first.time), isFalse);
      }
      _expectLinesMatchFrame(p);
    });

    test('a start at either plot edge is included', () {
      // 92 daily slots of 8 px over 736 px: the left edge is 2023-11-01 and
      // the right edge 2024-02-01, both month starts.
      final data = _candlesOf(
        const Duration(days: 1),
        245,
        start: DateTime.utc(2023, 6),
      );
      expect(data.last.time, DateTime.utc(2024, 1, 31));
      final p = _painterOf(data, visible: 92);
      final f = p.frame(_size);
      expect(f.candleWidth, 8);
      final lines = p.dateLines(_size);
      expect([
        for (final l in lines) l.time
      ], [
        DateTime.utc(2023, 11),
        DateTime.utc(2023, 12),
        DateTime.utc(2024),
        DateTime.utc(2024, 2),
      ]);
      expect(lines.first.x, 0);
      expect(lines.last.x, f.chartWidth);
    });

    test('no candles: no lines and nothing painted', () {
      final p = _painterOf(const []);
      expect(p.dateLines(_size), isEmpty);
      expect(_record(p), isEmpty);
    });
  });

  group('following the view (P4)', () {
    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );
    CandleChartPainter painter(WidgetTester tester) =>
        tester.widget<CustomPaint>(painterFinder).painter!
            as CandleChartPainter;

    testWidgets('a pan, a zoom and a live candle', (tester) async {
      const hour = Duration(hours: 1);
      final data = _candlesOf(hour, 300);
      await tester.pumpWidget(
        _chartApp(data, interval: hour, showDateLines: true),
      );
      final chartSize = tester.getSize(painterFinder);
      expect(painter(tester).dateLines(chartSize), isNotEmpty);
      _expectLinesMatchFrame(painter(tester), at: chartSize);
      final before = painter(tester).dateLines(chartSize).first.x;

      await tester.dragFrom(
        tester.getCenter(painterFinder),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).dateLines(chartSize).first.x, isNot(before));
      _expectLinesMatchFrame(painter(tester), at: chartSize);

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(painterFinder)),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
      await tester.pumpAndSettle();
      _expectLinesMatchFrame(painter(tester), at: chartSize);

      final next = _candlesOf(hour, 301);
      await tester.pumpWidget(
        _chartApp(next, interval: hour, showDateLines: true),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).candles, hasLength(301));
      _expectLinesMatchFrame(painter(tester), at: chartSize);
    });
  });

  group('look and order (P5)', () {
    const hour = Duration(hours: 1);
    const dash = CandleChartPainter.dateLineDash;
    const gap = CandleChartPainter.dateLineGap;

    VolumePane volume(int n) => VolumePane(
          maLabel: 'MA20',
          ma: List<double?>.filled(n, 10),
          maColor: const Color(0xFF888888),
        );

    /// The recorded calls and the index of the one date line call.
    ({List<RecordedInvocation> calls, int index}) linesCall(
      CandleChartPainter p,
    ) {
      final calls = _record(p);
      final names = _names(calls);
      expect(names.where((n) => n == #drawRawPoints), hasLength(1));
      return (calls: calls, index: names.indexOf(#drawRawPoints));
    }

    /// The dashes (top, bottom) of the date line call, by line x in order.
    List<(double, List<(double, double)>)> dashes(RecordedInvocation call) {
      final args = call.invocation.positionalArguments;
      expect(args[0], PointMode.lines);
      final points = args[1] as List<double>;
      expect(points.length % 4, 0);
      final lines = <(double, List<(double, double)>)>[];
      for (var i = 0; i < points.length; i += 4) {
        expect(points[i + 2], points[i], reason: 'a vertical dash');
        if (lines.isEmpty || lines.last.$1 != points[i]) {
          lines.add((points[i], []));
        }
        lines.last.$2.add((points[i + 1], points[i + 3]));
      }
      return lines;
    }

    void expectDashedThroughPlot(CandleChartPainter p) {
      final f = p.frame(_size);
      final plotH = f.layout.plotHeight;
      final (:calls, :index) = linesCall(p);
      final drawn = dashes(calls[index]);
      final expected = [
        for (final l in p.dateLines(_size)) l.x.clamp(0.0, f.chartWidth),
      ];
      expect(drawn, hasLength(expected.length));
      for (var i = 0; i < drawn.length; i++) {
        final (x, segments) = drawn[i];
        expect(x, closeTo(expected[i], 1e-3));
        expect(segments.first.$1, 0);
        for (var j = 0; j < segments.length; j++) {
          final (top, bottom) = segments[j];
          expect(bottom - top, greaterThan(0));
          expect(bottom - top, lessThanOrEqualTo(dash));
          expect(bottom, lessThanOrEqualTo(plotH + 1e-3));
          if (j > 0) {
            expect(top - segments[j - 1].$1, dash + gap);
          }
        }
        expect(segments.last.$1 + dash + gap, greaterThan(plotH));
      }
      final paint = calls[index].invocation.positionalArguments[2] as Paint;
      expect(paint.strokeWidth, CandleChartPainter.dateLineWidth);
      // A paint keeps its colour as 32-bit ARGB.
      expect(paint.color.toARGB32(), p.dateLineColor.toARGB32());
    }

    test('the colour is the text colour at 35 %', () {
      final p = _painterOf(_candlesOf(hour, 10));
      expect(p.dateLineColor.r, p.textColor.r);
      expect(p.dateLineColor.a, closeTo(p.textColor.a * 0.35, 1e-6));
    });

    test('one call after the grid, the price labels and the separators', () {
      final data = _candlesOf(hour, 300);
      final p = _painterOf(
        data,
        interval: hour,
        moonPhases: true,
        subPanes: [volume(300), volume(300)],
        drawings: [HorizontalLine(id: 'd1', price: 103)],
        selectedDrawingId: 'd1',
        selected: 290,
      );
      final f = p.frame(_size);
      final (:calls, :index) = linesCall(p);
      final names = _names(calls);
      final before = names.sublist(0, index);
      expect(before, everyElement(isIn([#drawLine, #drawParagraph])));
      // Five grid lines, the price axis edge, the separators and the bottom.
      expect(
        before.where((n) => n == #drawLine),
        hasLength(5 + 1 + f.layout.separators.length + 1),
      );
      expect(names[index + 1], #save);
      final after = names.sublist(index + 1);
      // Candles, moon marks, the selection handles, the crosshair and its
      // labels are all painted later.
      expect(after, containsAll([#drawRect, #drawCircle, #drawParagraph]));
      expectDashedThroughPlot(p);
    });

    test('through every pane with zero, one and three sub-panes in any order',
        () {
      final data = _candlesOf(hour, 300);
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
          interval: hour,
          subPanes: [for (var i = 0; i < count; i++) volume(300)],
          pricePaneIndex: pricePaneIndex,
        );
        expect(p.dateLines(_size), isNotEmpty);
        expectDashedThroughPlot(p);
      }
    });

    test('a start just past the right edge is drawn at the edge', () {
      final data = _candlesOf(
        const Duration(days: 1),
        245,
        start: DateTime.utc(2023, 6),
      );
      final p = _painterOf(data, visible: 92, offset: 5e-9);
      final f = p.frame(_size);
      final last = p.dateLines(_size).last;
      expect(last.time, DateTime.utc(2024, 2));
      expect(last.x, greaterThan(f.chartWidth));
      final (:calls, :index) = linesCall(p);
      expect(dashes(calls[index]).last.$1, f.chartWidth);
      expectDashedThroughPlot(p);
    });
  });

  group('nothing else changes (P6)', () {
    const hour = Duration(hours: 1);

    test('moved range, moon marks, drawings and a selection', () {
      final data = _candlesOf(hour, 300);
      final drawings = [
        HorizontalLine(id: 'd1', price: 103),
        TrendLine(
          id: 'd2',
          a: ChartPoint(data[250].time, 100),
          b: ChartPoint(data[280].time, 105),
        ),
      ];
      final volume = VolumePane(
        maLabel: 'MA20',
        ma: List<double?>.filled(data.length, 10),
        maColor: const Color(0xFF888888),
      );
      CandleChartPainter make({required bool on, PriceRange? range}) =>
          _painterOf(
            data,
            interval: hour,
            showDateLines: on,
            moonPhases: true,
            priceRange: range,
            subPanes: [volume, volume],
            drawings: drawings,
            selectedDrawingId: 'd2',
            selected: 270,
          );
      final reference = make(on: true).dateLines(_size);
      expect(reference, isNotEmpty);
      for (final range in [null, const PriceRange(90, 120)]) {
        final on = make(on: true, range: range);
        final off = make(on: false, range: range);
        expect(on.dateLines(_size), reference);
        final fOn = on.frame(_size);
        final fOff = off.frame(_size);
        expect(fOn.lo, fOff.lo);
        expect(fOn.hi, fOff.hi);
        expect(fOn.first, fOff.first);
        expect(fOn.last, fOff.last);
        expect(fOn.layout.priceBottom, fOff.layout.priceBottom);
        expect(fOn.layout.subPaneTop(0), fOff.layout.subPaneTop(0));
        expect(fOn.layout.subPaneTop(1), fOff.layout.subPaneTop(1));
        final points = [
          Offset(300, fOn.yOf(103)),
          const Offset(100, 100),
          const Offset(400, 250),
          const Offset(700, 50),
        ];
        expect(hitDrawing(drawings, points.first, fOn)?.id, 'd1');
        for (final pt in points) {
          expect(hitDrawing(drawings, pt, fOn), hitDrawing(drawings, pt, fOff));
          expect(fOn.priceAt(pt.dy), fOff.priceAt(pt.dy));
          expect(fOn.timeAt(pt.dx), fOff.timeAt(pt.dx));
        }
        expect(
          _names(_record(on)).where((n) => n != #drawRawPoints).toList(),
          _names(_record(off)),
        );
      }
    });

    testWidgets('the remembered view is the same with lines on and off',
        (tester) async {
      final data = _candlesOf(hour, 300);
      final views = <bool, RememberedView>{};
      for (final on in [false, true]) {
        await tester.pumpWidget(
          _chartApp(
            data,
            key: ValueKey(on),
            interval: hour,
            showDateLines: on,
            onViewChanged: (v) => views[on] = v,
          ),
        );
        await tester.dragFrom(
          tester.getCenter(find.byType(CandleChart)),
          const Offset(150, 0),
        );
        await tester.pumpAndSettle();
      }
      expect(views[true], isNotNull);
      expect(views[true], views[false]);
    });
  });
}

/// A [CandleChart] alone, filling an 800 x 600 page.
Widget _chartApp(
  List<Candle> candles, {
  Key? key,
  Duration interval = const Duration(days: 1),
  bool showDateLines = false,
  ChartViewChanged? onViewChanged,
}) =>
    MaterialApp(
      locale: appLocale(AppLanguage.en),
      supportedLocales: [for (final l in AppLanguage.values) appLocale(l)],
      localizationsDelegates: const [
        AppStrings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
        body: CandleChart(
          key: key,
          candles: candles,
          interval: interval,
          showDateLines: showDateLines,
          onViewChanged: onViewChanged,
        ),
      ),
    );
