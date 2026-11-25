import 'dart:ui';

import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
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
}
