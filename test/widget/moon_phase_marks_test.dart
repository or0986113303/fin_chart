import 'dart:ui';

import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/moon_phase.dart';
import 'package:fin_chart/models/remembered_view.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/price_pan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Moon phase marks on the price pane (023, contract M1-M7).
void main() {
  const size = Size(800, 600);
  const r = CandleChartPainter.moonMarkRadius;

  /// [count] candles of [interval] from [start], prices around 100.
  List<Candle> candlesOf(
    Duration interval,
    int count, {
    DateTime? start,
  }) {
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

  CandleChartPainter painterOf(
    List<Candle> candles, {
    Duration interval = const Duration(days: 1),
    double visible = 120,
    double offset = 0,
    bool moonPhases = true,
    PriceRange? priceRange,
    List<SubPane> subPanes = const [],
    List<Drawing> drawings = const [],
  }) =>
      CandleChartPainter(
        candles: candles,
        overlays: const [],
        subPanes: subPanes,
        visible: visible,
        offset: offset,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
        interval: interval,
        priceRange: priceRange,
        drawings: drawings,
        moonPhases: moonPhases,
      );

  /// The events whose x lies within the mark radius of the plot, found from
  /// every event since the first candle (independent of the painter's span).
  List<MoonPhaseEvent> expectedInView(CandleChartPainter p, Size at) {
    final f = p.frame(at);
    final all = moonPhaseEvents(
      p.candles.first.time,
      f.timeAt(f.chartWidth).add(const Duration(days: 60)),
    );
    return [
      for (final e in all)
        if (f.xOfTime(e.time) >= -r && f.xOfTime(e.time) <= f.chartWidth + r) e,
    ];
  }

  /// Every mark at its moment's x on the bottom edge, one per event in view.
  void expectMarksMatchFrame(CandleChartPainter p, {Size at = size}) {
    final f = p.frame(at);
    final marks = p.moonMarks(at);
    expect([for (final m in marks) m.event], expectedInView(p, at));
    for (final m in marks) {
      expect(m.center.dx, closeTo(f.xOfTime(m.event.time), 1e-6));
      expect(m.center.dy, closeTo(f.layout.priceBottom - 8, 1e-9));
    }
  }

  List<RecordedInvocation> record(CandleChartPainter p) {
    final canvas = TestRecordingCanvas();
    p.paint(canvas, size);
    return canvas.invocations;
  }

  List<Symbol> names(List<RecordedInvocation> calls) =>
      [for (final c in calls) c.invocation.memberName];

  group('marks off (M1)', () {
    test('no marks and no circles; every other call as with marks on', () {
      final data = candlesOf(const Duration(days: 1), 300);
      final off = painterOf(data, moonPhases: false);
      final on = painterOf(data);
      expect(off.moonMarks(size), isEmpty);
      final offCalls = names(record(off));
      expect(offCalls, isNot(contains(#drawCircle)));
      expect(on.moonMarks(size), isNotEmpty);
      expect(
        names(record(on)).where((n) => n != #drawCircle).toList(),
        offCalls,
      );
    });

    test('off is the default', () {
      final p = CandleChartPainter(
        candles: candlesOf(const Duration(days: 1), 300),
        overlays: const [],
        visible: 120,
        offset: 0,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
      );
      expect(p.moonPhases, isFalse);
      expect(p.moonMarks(size), isEmpty);
      expect(const CandleChart(candles: []).moonPhases, isFalse);
    });
  });

  group('marks on (M2, M3)', () {
    test('January 2024: the published new and full moon, and no others', () {
      // USNO: new moon 2024-01-11 11:57, full moon 2024-01-25 17:54 (UT).
      final data = candlesOf(
        const Duration(days: 1),
        90,
        start: DateTime.utc(2023, 11, 1),
      );
      final p = painterOf(data, visible: 90);
      final january = [
        for (final m in p.moonMarks(size))
          if (m.event.time.year == 2024 && m.event.time.month == 1) m.event,
      ];
      expect(january, hasLength(2));
      expect(january[0].phase, MoonPhase.newMoon);
      expect(
        january[0].time.difference(DateTime.utc(2024, 1, 11, 11, 57)).abs(),
        lessThanOrEqualTo(const Duration(minutes: 10)),
      );
      expect(january[1].phase, MoonPhase.fullMoon);
      expect(
        january[1].time.difference(DateTime.utc(2024, 1, 25, 17, 54)).abs(),
        lessThanOrEqualTo(const Duration(minutes: 10)),
      );
      expectMarksMatchFrame(p);
    });

    test('an event exactly at a candle start sits at that slot left edge', () {
      final e =
          moonPhaseEvents(DateTime.utc(2024, 3), DateTime.utc(2024, 4)).first;
      const step = Duration(minutes: 15);
      final data = candlesOf(step, 80, start: e.time.subtract(step * 40));
      expect(data[40].time, e.time);
      final p = painterOf(data, interval: step, visible: 80);
      final f = p.frame(size);
      final marks = p.moonMarks(size);
      expect([for (final m in marks) m.event], [e]);
      expect(
        marks.single.center.dx,
        closeTo(f.xOfIndex(40) - f.candleWidth / 2, 1e-6),
      );
    });

    test('the empty area right of the newest candle is marked', () {
      final data = candlesOf(const Duration(days: 1), 300);
      final p = painterOf(data, offset: -60);
      final after = [
        for (final m in p.moonMarks(size))
          if (m.event.time.isAfter(data.last.time)) m,
      ];
      expect(after, isNotEmpty);
      expectMarksMatchFrame(p);
    });

    test('nothing before the first candle', () {
      final data = candlesOf(const Duration(days: 1), 30);
      final p = painterOf(data, visible: 120);
      final f = p.frame(size);
      expect(
        moonPhaseEvents(f.timeAt(0), data.first.time),
        isNotEmpty,
        reason: 'the plot shows moments before the first candle',
      );
      for (final m in p.moonMarks(size)) {
        expect(m.event.time.isBefore(data.first.time), isFalse);
      }
    });

    test('a mark whose centre is within the radius outside the plot is kept',
        () {
      final data = candlesOf(const Duration(days: 1), 300);
      final base = painterOf(data);
      final f0 = base.frame(size);
      final e = base.moonMarks(size)[2].event;
      final x0 = f0.xOfTime(e.time);
      // Moving the view right by one slot moves every x right by its width.
      double offsetFor(double x) => (x - x0) / f0.candleWidth;

      final inside = painterOf(data, offset: offsetFor(f0.chartWidth + 3));
      expect(
        [for (final m in inside.moonMarks(size)) m.event],
        contains(e),
      );
      final outside = painterOf(data, offset: offsetFor(f0.chartWidth + 6));
      expect(
        [for (final m in outside.moonMarks(size)) m.event],
        isNot(contains(e)),
      );
    });

    test('no candles: no marks and nothing painted', () {
      final p = painterOf(const []);
      expect(p.moonMarks(size), isEmpty);
      expect(record(p), isEmpty);
    });

    testWidgets('no candles: the no data text', (tester) async {
      await tester.pumpWidget(_chartApp(const [], moonPhases: true));
      expect(find.text(AppStringsEn().noData), findsOneWidget);
    });
  });

  group('every interval and zoom (M4)', () {
    const intervals = {
      '15m': Duration(minutes: 15),
      '1h': Duration(hours: 1),
      '4h': Duration(hours: 4),
      '1d': Duration(days: 1),
      '1w': Duration(days: 7),
    };
    for (final MapEntry(key: name, value: step) in intervals.entries) {
      test('$name: each event in view once, at the smallest and largest zoom',
          () {
        final data = candlesOf(
          step,
          1000,
          start: DateTime.utc(2026, 12).subtract(step * 1000),
        );
        for (final visible in [10.0, 1000.0]) {
          final p = painterOf(data, interval: step, visible: visible);
          final events = [for (final m in p.moonMarks(size)) m.event];
          expect(events.toSet(), hasLength(events.length));
          expectMarksMatchFrame(p);
        }
      });
    }
  });

  group('following the view (M5)', () {
    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );
    CandleChartPainter painter(WidgetTester tester) =>
        tester.widget<CustomPaint>(painterFinder).painter!
            as CandleChartPainter;

    testWidgets('a pan, a zoom and a live candle', (tester) async {
      final data = candlesOf(const Duration(days: 1), 300);
      await tester.pumpWidget(_chartApp(data, moonPhases: true));
      final chartSize = tester.getSize(painterFinder);
      expectMarksMatchFrame(painter(tester), at: chartSize);
      final before = painter(tester).moonMarks(chartSize).first.center.dx;

      await tester.dragFrom(
        tester.getCenter(painterFinder),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(
        painter(tester).moonMarks(chartSize).first.center.dx,
        isNot(before),
      );
      expectMarksMatchFrame(painter(tester), at: chartSize);

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(painterFinder)),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
      await tester.pumpAndSettle();
      expectMarksMatchFrame(painter(tester), at: chartSize);

      final next = candlesOf(const Duration(days: 1), 301);
      await tester.pumpWidget(_chartApp(next, moonPhases: true));
      await tester.pumpAndSettle();
      expect(painter(tester).candles, hasLength(301));
      expectMarksMatchFrame(painter(tester), at: chartSize);
    });
  });

  group('nothing else changes (M6)', () {
    test('moved range: same y; range, sub-panes and drawings as with off', () {
      final data = candlesOf(const Duration(days: 1), 300);
      const moved = PriceRange(300, 400);
      final volume = VolumePane(
        maLabel: 'MA20',
        ma: List<double?>.filled(data.length, 10),
        maColor: const Color(0xFF888888),
      );
      final drawings = [
        HorizontalLine(id: 'd1', price: 350),
        TrendLine(
          id: 'd2',
          a: ChartPoint(data[250].time, 320),
          b: ChartPoint(data[280].time, 380),
        ),
      ];
      for (final range in [null, moved]) {
        final on = painterOf(
          data,
          priceRange: range,
          subPanes: [volume],
          drawings: drawings,
        );
        final off = painterOf(
          data,
          priceRange: range,
          subPanes: [volume],
          drawings: drawings,
          moonPhases: false,
        );
        final fOn = on.frame(size);
        final fOff = off.frame(size);
        expect(fOn.lo, fOff.lo);
        expect(fOn.hi, fOff.hi);
        expect(fOn.layout.priceBottom, fOff.layout.priceBottom);
        expect(fOn.layout.subPaneTop(0), fOff.layout.subPaneTop(0));
        for (final d in drawings) {
          final level = switch (d) {
            HorizontalLine(:final price) => price,
            TrendLine(:final b) => b.price,
          };
          expect(fOn.yOf(level), fOff.yOf(level));
        }
        for (final m in on.moonMarks(size)) {
          expect(m.center.dy, closeTo(fOn.layout.priceBottom - 8, 1e-9));
        }
        expect(
          names(record(on)).where((n) => n != #drawCircle).toList(),
          names(record(off)),
        );
      }
    });

    testWidgets('the remembered view is the same with marks on and off',
        (tester) async {
      final data = candlesOf(const Duration(days: 1), 300);
      final views = <bool, RememberedView>{};
      for (final on in [false, true]) {
        await tester.pumpWidget(
          _chartApp(
            data,
            key: ValueKey(on),
            moonPhases: on,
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

  group('look (M7)', () {
    test('discs for new moons, rings for full moons, before the candles', () {
      final data = candlesOf(const Duration(days: 1), 300);
      final p = painterOf(data);
      final marks = p.moonMarks(size);
      final calls = record(p);
      final circles = [
        for (final c in calls)
          if (c.invocation.memberName == #drawCircle) c.invocation,
      ];
      expect(circles, hasLength(marks.length));
      for (var i = 0; i < marks.length; i++) {
        final args = circles[i].positionalArguments;
        final paint = args[2] as Paint;
        expect(args[0], marks[i].center);
        expect(args[1], r);
        if (marks[i].event.phase == MoonPhase.newMoon) {
          expect(paint.style, PaintingStyle.fill);
        } else {
          expect(paint.style, PaintingStyle.stroke);
          expect(paint.strokeWidth, 1.5);
        }
      }
      final lastCircle =
          calls.lastIndexWhere((c) => c.invocation.memberName == #drawCircle);
      final firstCandle =
          calls.indexWhere((c) => c.invocation.memberName == #drawRect);
      expect(lastCircle, lessThan(firstCandle));
    });

    test('the same radius at every zoom; no line for a mark', () {
      final data = candlesOf(const Duration(days: 1), 1000);
      for (final visible in [10.0, 1000.0]) {
        final on = painterOf(data, visible: visible);
        final off = painterOf(data, visible: visible, moonPhases: false);
        final calls = record(on);
        for (final c in calls) {
          if (c.invocation.memberName == #drawCircle) {
            expect(c.invocation.positionalArguments[1], r);
          }
        }
        int lines(List<RecordedInvocation> all) =>
            all.where((c) => c.invocation.memberName == #drawLine).length;
        expect(lines(calls), lines(record(off)));
      }
    });
  });
}

/// A [CandleChart] alone, filling an 800 x 600 page.
Widget _chartApp(
  List<Candle> candles, {
  Key? key,
  bool moonPhases = false,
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
          moonPhases: moonPhases,
          onViewChanged: onViewChanged,
        ),
      ),
    );
