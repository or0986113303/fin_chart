import 'dart:ui';

import 'package:fin_chart/indicators/stablecoin_flows.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/stablecoin.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

/// SC-003 / FR-010 (024, contract M1): the stablecoin sub-pane adds at most
/// 1 ms to a paint of a chart with 1 000 candles. A timing test: run alone.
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

  /// Flows of the size the recorded answers show (hundreds of millions to a
  /// few billion a day), varying from day to day, on every day the candles
  /// span.
  StablecoinSeries seriesFor(List<Candle> data, Duration interval) {
    final first = data.first.time.toUtc();
    final start = DateTime.utc(first.year, first.month, first.day);
    final days = data.last.time.add(interval).difference(start).inDays + 1;
    return stablecoinSeriesOf(
      start,
      days,
      flowOf: (coin, i) => switch (coin) {
        Stablecoin.usdt => StablecoinFlow(
            issued: 1e9 * (i % 5),
            redeemed: 3e8 * (i % 4),
          ),
        Stablecoin.usdc => StablecoinFlow(
            issued: 2e8 * (i % 3),
            redeemed: 4e8 * (i % 6),
          ),
      },
    );
  }

  CandleChartPainter painterOf(
    List<Candle> data,
    Duration interval, {
    StablecoinPane? pane,
  }) =>
      CandleChartPainter(
        candles: data,
        overlays: const [],
        subPanes: [if (pane != null) pane],
        visible: 1000,
        offset: 0,
        selected: null,
        showTime: false,
        textColor: const Color(0xFF999999),
        gridColor: const Color(0xFF333333),
        interval: interval,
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
    test('SC-003: the pane adds at most 1 ms per paint on 1 000 $name candles',
        () {
      final data = candlesOf(interval);
      final series = seriesFor(data, interval);
      final values = stablecoinForCandles(data, interval, series);
      for (final coin in Stablecoin.values) {
        expect(values[coin], everyElement(isNotNull), reason: '$coin');
      }
      final pane = StablecoinPane(
        label: 'Stablecoins',
        values: values,
        form: StablecoinForm.issuedRedeemed,
        latest: stablecoinLatest(series),
      );
      final without = medianMicros(painterOf(data, interval));
      final withPane = medianMicros(painterOf(data, interval, pane: pane));
      debugPrint('SC-003 (024) $name: without the pane $without us, '
          'with it $withPane us');
      expect(
        withPane - without,
        lessThanOrEqualTo(1000),
        reason: 'without: $without us, with the pane: $withPane us',
      );
    });
  }
}
