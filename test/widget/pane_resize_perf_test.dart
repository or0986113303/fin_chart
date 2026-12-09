import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/pane_heights.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// SC-003 (028): a frame of a border drag costs at most 1.1 times a frame of
/// a horizontal pan, on 1 000 candles with indicators, two sub-panes and 50
/// drawings (research.md D11), measured as 022 did. A timing test:
/// `scripts/test.sh` runs it alone after the others.
void main() {
  final t0 = DateTime.utc(2024);

  final candles = [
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

  List<double?> series(double base) =>
      [for (var i = 0; i < candles.length; i++) base + (i % 11) * 0.3];

  /// 50 drawings of mixed kinds in the visible range.
  final drawings = <Drawing>[
    for (var k = 0; k < 15; k++)
      HorizontalLine(
        id: 'd${k + 1}',
        price: 98.0 + k * 0.4,
        alert: k % 5 == 0 ? const Alert(repeat: AlertRepeat.once) : null,
      ),
    for (var k = 0; k < 15; k++)
      TrendLine(
        id: 'd${k + 16}',
        a: ChartPoint(t0.add(Duration(days: 890 + k)), 99.0 + k * 0.2),
        b: ChartPoint(t0.add(Duration(days: 960 + k)), 103.0 - k * 0.1),
      ),
    for (var k = 0; k < 10; k++)
      FibRetracement(
        id: 'd${k + 31}',
        first: ChartPoint(t0.add(Duration(days: 900 + k)), 98.0 + k * 0.2),
        second: ChartPoint(t0.add(Duration(days: 970 + k)), 104.0 - k * 0.1),
      ),
    for (var k = 0; k < 10; k++)
      TextNote(
        id: 'd${k + 41}',
        at: ChartPoint(t0.add(Duration(days: 910 + k * 7)), 100.0 + k * 0.3),
        text: 'note $k',
      ),
  ];

  Widget chart(Key key) => MaterialApp(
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
            overlays: [
              ChartOverlay(
                label: 'MA 20',
                color: const Color(0xFFFFB74D),
                values: series(100),
              ),
            ],
            bands: [
              ChartBand(
                label: 'BB',
                color: const Color(0xFF42A5F5),
                upper: series(105),
                middle: series(101),
                lower: series(96),
              ),
            ],
            subPanes: [
              VolumePane(
                maLabel: 'MA 20',
                ma: series(10),
                maColor: const Color(0xFF888888),
              ),
              RsiPane(
                label: 'RSI 14',
                values: series(50),
                color: const Color(0xFFBA68C8),
                overbought: 70,
                oversold: 30,
              ),
            ],
            drawings: drawings,
            paneHeights: PaneHeights.empty,
            // The drag is measured; storing its end is not.
            onPaneHeightsChanged: (_) {},
          ),
        ),
      );

  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  int median(List<int> values) => (values.toList()..sort())[values.length ~/ 2];

  testWidgets('SC-003: a border drag costs at most 1.1 times a pan per frame',
      (tester) async {
    const steps = 40;

    /// The time of [steps] drag frames on a new chart: on the price / volume
    /// border vertically when [onBorder], else in the price pane sideways;
    /// after an untimed start past the touch slop.
    Future<int> round({required bool onBorder}) async {
      await tester.pumpWidget(chart(UniqueKey()));
      final f = painter(tester).frame(tester.getSize(painterFinder));
      final start = tester.getTopLeft(painterFinder) +
          (onBorder
              ? Offset(f.chartWidth / 2, f.layout.separators.first)
              : Offset(f.chartWidth / 2,
                  f.layout.priceTop + f.layout.priceHeight / 2));
      final direction = onBorder ? const Offset(0, 1) : const Offset(1, 0);
      final gesture = await tester.startGesture(start);
      for (var k = 0; k < 3; k++) {
        await gesture.moveBy(direction * 10);
        await tester.pump();
      }
      expect(painter(tester).activeBorder, onBorder ? 0 : isNull,
          reason: 'the gesture measured');

      final watch = Stopwatch()..start();
      for (var k = 0; k < steps; k++) {
        // Back and forth, so every frame repaints and no limit is reached.
        await gesture.moveBy(direction * (k.isEven ? 3 : -3));
        await tester.pump();
      }
      watch.stop();
      await gesture.up();
      await tester.pumpAndSettle();
      return watch.elapsedMicroseconds;
    }

    // Warm-up, then alternating rounds.
    await round(onBorder: true);
    await round(onBorder: false);
    final border = <int>[];
    final pan = <int>[];
    for (var r = 0; r < 9; r++) {
      border.add(await round(onBorder: true));
      pan.add(await round(onBorder: false));
    }
    final b = median(border);
    final p = median(pan);
    // Recorded in format-comparison.md (T029).
    debugPrint('SC-003 (028): $steps frames: border $b us, pan $p us, '
        'ratio ${(b / p).toStringAsFixed(3)}');
    expect(b, lessThanOrEqualTo(p * 1.1), reason: 'border $b us, pan $p us');
  });
}
