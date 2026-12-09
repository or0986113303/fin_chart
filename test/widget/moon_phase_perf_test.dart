import 'dart:ui';

import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

/// SC-003 / FR-009 (023, contract M8): moon phase marks add at most 1 ms to a
/// frame of a chart with 1 000 candles. A timing test: run alone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const size = Size(800, 600);

  List<Candle> candlesOf(Duration interval) {
    final t0 = DateTime.utc(2026, 12).subtract(interval * 1000);
    return [
      for (var i = 0; i < 1000; i++)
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
    List<Candle> data,
    Duration interval, {
    required bool moonPhases,
  }) =>
      CandleChartPainter(
        candles: data,
        overlays: const [],
        visible: 1000,
        offset: 0,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
        interval: interval,
        moonPhases: moonPhases,
      );

  int median(List<int> values) => (values.toList()..sort())[values.length ~/ 2];

  /// The median time of one paint in microseconds, after a warm-up.
  int medianMicros(CandleChartPainter painter, {int runs = 101}) {
    void once() {
      final recorder = PictureRecorder();
      painter.paint(Canvas(recorder), size);
      recorder.endRecording().dispose();
    }

    for (var i = 0; i < 20; i++) {
      once();
    }
    final times = <int>[];
    for (var i = 0; i < runs; i++) {
      final watch = Stopwatch()..start();
      once();
      watch.stop();
      times.add(watch.elapsedMicroseconds);
    }
    return median(times);
  }

  for (final MapEntry(key: name, value: interval) in {
    '1d': const Duration(days: 1),
    '1w': const Duration(days: 7),
  }.entries) {
    test('SC-003: marks add at most 1 ms per paint on 1 000 $name candles', () {
      final data = candlesOf(interval);
      final off = painterOf(data, interval, moonPhases: false);
      final on = painterOf(data, interval, moonPhases: true);
      expect(on.moonMarks(size), isNotEmpty);
      final without = medianMicros(off);
      final withMarks = medianMicros(on);
      debugPrint('SC-003 (023) $name: without marks $without us, '
          'with ${on.moonMarks(size).length} marks $withMarks us');
      expect(
        withMarks - without,
        lessThanOrEqualTo(1000),
        reason: 'without: $without us, with marks: $withMarks us',
      );
    });
  }
}
