import 'dart:ui';

import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

final DateTime t0 = DateTime.utc(2024);

/// 1000 daily candles around 100.
List<Candle> candles() => [
      for (var i = 0; i < 1000; i++)
        Candle(
          time: t0.add(Duration(days: i)),
          open: 100.0 + i % 7,
          high: 104.0 + i % 7,
          low: 97.0 + i % 7,
          close: 101.0 + i % 5,
          volume: 10.0 + i % 3,
        ),
    ];

/// 25 horizontal lines and 25 trend lines in the visible range, every fifth
/// with an alert.
List<Drawing> fiftyDrawings() => [
      for (var k = 0; k < 25; k++)
        HorizontalLine(
          id: 'd${k + 1}',
          price: 98.0 + k * 0.4,
          alert: k % 5 == 0 ? const Alert(repeat: AlertRepeat.once) : null,
        ),
      for (var k = 0; k < 25; k++)
        TrendLine(
          id: 'd${k + 26}',
          a: ChartPoint(t0.add(Duration(days: 890 + k)), 99.0 + k * 0.2),
          b: ChartPoint(t0.add(Duration(days: 960 + k)), 103.0 - k * 0.1),
          alert: k % 5 == 0 ? const Alert(repeat: AlertRepeat.everyTime) : null,
        ),
    ];

CandleChartPainter painterWith(List<Candle> data, List<Drawing> drawings) =>
    CandleChartPainter(
      candles: data,
      overlays: const [],
      subPanes: [
        VolumePane(
          maLabel: 'MA20',
          ma: List<double?>.filled(data.length, 10),
          maColor: const Color(0xFF888888),
        ),
      ],
      visible: 120,
      offset: 0,
      selected: null,
      showTime: false,
      textColor: const Color(0xFF999999),
      gridColor: const Color(0xFF333333),
      drawings: drawings,
    );

/// The average time of one paint over [runs] runs, after a warm-up.
double averageMicros(CandleChartPainter painter, {int runs = 100}) {
  const size = Size(400, 700);
  void once() {
    final recorder = PictureRecorder();
    painter.paint(Canvas(recorder), size);
    recorder.endRecording().dispose();
  }

  for (var i = 0; i < 20; i++) {
    once();
  }
  final watch = Stopwatch()..start();
  for (var i = 0; i < runs; i++) {
    once();
  }
  watch.stop();
  return watch.elapsedMicroseconds / runs;
}

/// Paint-time budgets of the chart painter (SC-002 of 009 and 011, SC-004 of
/// 012 and 013, SC-003 of 026). A timing test: `scripts/test.sh
/// --timing-only` runs it alone, never among the other tests (027).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SC-002: 50 drawings add at most 2 ms per paint', () {
    final data = candles();
    final without = averageMicros(painterWith(data, const []));
    final with50 = averageMicros(painterWith(data, fiftyDrawings()));
    expect(
      with50 - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, with 50: ${with50.round()} us',
    );
  });

  test(
      'SC-002 (011): 50 Fibonacci retracements add at most 2 ms per paint '
      'with the label cache', () {
    final data = candles();
    final fibs = [
      for (var k = 0; k < 50; k++)
        FibRetracement(
          id: 'd${k + 1}',
          first: ChartPoint(t0.add(Duration(days: 890 + k)), 98.0 + k * 0.2),
          second: ChartPoint(t0.add(Duration(days: 960 + k)), 104.0 - k * 0.1),
        ),
    ];
    final without = averageMicros(painterWith(data, const []));
    addTearDown(() => CandleChartPainter.labelCacheEnabled = true);
    CandleChartPainter.labelCacheEnabled = false;
    final uncached = averageMicros(painterWith(data, fibs));
    CandleChartPainter.labelCacheEnabled = true;
    final cached = averageMicros(painterWith(data, fibs));
    // Recorded in format-comparison.md (T022).
    debugPrint('SC-002 (011): without drawings ${without.round()} us, '
        '50 Fibonacci uncached ${uncached.round()} us, '
        'cached ${cached.round()} us');
    expect(
      cached - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, cached: ${cached.round()} us, '
          'uncached: ${uncached.round()} us',
    );
  });

  test(
      'SC-002 (011): 50 mixed drawings (Fibonacci retracements, notes, '
      'lines) add at most 2 ms per paint', () {
    final data = candles();
    final mixed = <Drawing>[
      for (var k = 0; k < 17; k++)
        FibRetracement(
          id: 'd${k + 1}',
          first: ChartPoint(t0.add(Duration(days: 890 + k)), 98.0 + k * 0.2),
          second: ChartPoint(t0.add(Duration(days: 960 + k)), 104.0 - k * 0.1),
        ),
      for (var k = 0; k < 17; k++)
        TextNote(
          id: 'd${k + 18}',
          at: ChartPoint(t0.add(Duration(days: 900 + k * 5)), 98.0 + k * 0.4),
          text: k.isEven
              ? 'note $k'
              : 'a longer note $k that wraps over more than one line\n'
                  'with a line break',
        ),
      for (var k = 0; k < 8; k++)
        HorizontalLine(id: 'd${k + 35}', price: 98.0 + k * 0.8),
      for (var k = 0; k < 8; k++)
        TrendLine(
          id: 'd${k + 43}',
          a: ChartPoint(t0.add(Duration(days: 890 + k)), 99.0 + k * 0.2),
          b: ChartPoint(t0.add(Duration(days: 960 + k)), 103.0 - k * 0.1),
        ),
    ];
    expect(mixed, hasLength(50));
    final without = averageMicros(painterWith(data, const []));
    final with50 = averageMicros(painterWith(data, mixed));
    // Recorded in format-comparison.md (T033).
    debugPrint('SC-002 (011): without drawings ${without.round()} us, '
        '50 mixed ${with50.round()} us');
    expect(
      with50 - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, with 50: ${with50.round()} us',
    );
  });

  test(
      'SC-004 (013): 50 drawings of every kind in mixed styles add at most '
      '2 ms per paint', () {
    final data = candles();
    DrawingStyle styleOf(int k) => DrawingStyle(
          color: drawingColors[k % drawingColors.length],
          size: k % lineWidths.length,
        );
    final mixed = <Drawing>[
      for (var k = 0; k < 13; k++)
        HorizontalLine(
          id: 'd${k + 1}',
          price: 98.0 + k * 0.6,
          alert: k.isEven ? const Alert(repeat: AlertRepeat.once) : null,
          style: styleOf(k),
        ),
      for (var k = 0; k < 13; k++)
        TrendLine(
          id: 'd${k + 14}',
          a: ChartPoint(t0.add(Duration(days: 890 + k)), 99.0 + k * 0.2),
          b: ChartPoint(t0.add(Duration(days: 960 + k)), 103.0 - k * 0.1),
          alert: k % 3 == 0 ? const Alert(repeat: AlertRepeat.everyTime) : null,
          style: styleOf(k + 1),
        ),
      for (var k = 0; k < 12; k++)
        FibRetracement(
          id: 'd${k + 27}',
          first: ChartPoint(t0.add(Duration(days: 890 + k)), 98.0 + k * 0.2),
          second: ChartPoint(t0.add(Duration(days: 960 + k)), 104.0 - k * 0.1),
          style: styleOf(k + 2),
        ),
      for (var k = 0; k < 12; k++)
        TextNote(
          id: 'd${k + 39}',
          at: ChartPoint(t0.add(Duration(days: 900 + k * 5)), 98.0 + k * 0.4),
          text: k.isEven ? 'note $k' : 'a longer note $k\nwith a line break',
          style: styleOf(k + 3),
        ),
    ];
    expect(mixed, hasLength(50));
    expect(mixed.map((d) => d.style).toSet().length, greaterThan(4));
    final without = averageMicros(painterWith(data, const []));
    final with50 = averageMicros(painterWith(data, mixed));
    // Recorded in format-comparison.md (013).
    debugPrint('SC-004 (013): without drawings ${without.round()} us, '
        '50 mixed styles ${with50.round()} us');
    expect(
      with50 - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, with 50: ${with50.round()} us',
    );
  });

  test('SC-004 (012): the MVRV sub-pane adds at most 2 ms per paint', () {
    final data = candles();
    // Values from -1 to 8.9 (both zones inside the pane), a gap every 50.
    final values = [
      for (var i = 0; i < data.length; i++)
        i % 50 == 0 ? null : (i % 100) / 10 - 1,
    ];
    final plain = painterWith(data, const []);
    final withMvrv = CandleChartPainter(
      candles: data,
      overlays: const [],
      subPanes: [
        ...plain.subPanes,
        MvrvPane(values: values, upperZone: true),
      ],
      visible: 120,
      offset: 0,
      selected: null,
      showTime: false,
      textColor: const Color(0xFF999999),
      gridColor: const Color(0xFF333333),
    );
    final without = averageMicros(plain);
    final with1 = averageMicros(withMvrv);
    // Recorded in format-comparison.md.
    debugPrint('SC-004 (012): without ${without.round()} us, '
        'with MVRV ${with1.round()} us');
    expect(
      with1 - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, with: ${with1.round()} us',
    );
  });

  test(
      'SC-003 (026): 50 vertical lines with their labels add at most 2 ms '
      'per paint', () {
    final data = candles();
    final lines = [
      for (var k = 0; k < 50; k++)
        VerticalLine(
          id: 'd${k + 1}',
          time: t0.add(Duration(days: 890 + k * 2)),
          style: DrawingStyle(
            color: drawingColors[k % drawingColors.length],
            size: k % lineWidths.length,
          ),
        ),
    ];
    final withLines = painterWith(data, lines);
    expect(withLines.verticalLines(const Size(400, 700)), hasLength(50));
    final without = averageMicros(painterWith(data, const []));
    final with50 = averageMicros(withLines);
    // Recorded in format-comparison.md (026).
    debugPrint('SC-003 (026): without drawings ${without.round()} us, '
        '50 vertical lines ${with50.round()} us');
    expect(
      with50 - without,
      lessThanOrEqualTo(2000),
      reason: 'without: ${without.round()} us, with 50: ${with50.round()} us',
    );
  });
}
