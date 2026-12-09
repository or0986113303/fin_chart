import 'package:fin_chart/indicators/stablecoin_flows.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/stablecoin.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_onchain_repository.dart';

/// The stablecoin sub-pane: painting (024 contract P3-P4) and legend (L1,
/// L2, L4, L5, L6, FR-007).
void main() {
  const size = Size(800, 600);
  const en = AppStringsEn();
  const zh = AppStringsZhHant();
  const usdtColor = Color(0xFF4CAF50);
  const usdcColor = Color(0xFF2196F3);

  /// [count] daily candles from 2026-11-01, prices around 100.
  List<Candle> candlesOf(int count) => [
        for (var i = 0; i < count; i++)
          Candle(
            time: DateTime.utc(2026, 11).add(Duration(days: i)),
            open: 100.0 + i % 7,
            high: 104.0 + i % 7,
            low: 97.0 + i % 7,
            close: 101.0 + i % 5,
            volume: 10.0 + i % 3,
          ),
      ];

  StablecoinFlow flow(double issued, double redeemed) =>
      StablecoinFlow(issued: issued, redeemed: redeemed);

  /// The flows of 20 days from 2026-11-01: USDT issues 1 000 and redeems
  /// 200, USDC issues 300 and redeems 500 (the fake's default).
  final series = stablecoinSeriesOf(DateTime.utc(2026, 11), 20);

  StablecoinPane paneOf(
    List<Candle> candles, {
    StablecoinSeries? from,
    StablecoinForm form = StablecoinForm.issuedRedeemed,
    StablecoinPaneStatus status = StablecoinPaneStatus.ready,
    StablecoinDayNote dayNote = StablecoinDayNote.daily,
    VoidCallback? onRetry,
  }) {
    final s = from ?? series;
    return StablecoinPane(
      label: en.stablecoinTitle,
      values: status == StablecoinPaneStatus.ready
          ? stablecoinForCandles(candles, const Duration(days: 1), s)
          : const {},
      form: form,
      status: status,
      latest: status == StablecoinPaneStatus.ready ? stablecoinLatest(s) : null,
      dayNote: dayNote,
      onRetry: onRetry,
    );
  }

  group('painting (P3, P4)', () {
    CandleChartPainter painterOf(List<Candle> candles, StablecoinPane pane) =>
        CandleChartPainter(
          candles: candles,
          overlays: const [],
          subPanes: [pane],
          visible: candles.length.toDouble(),
          offset: 0,
          selected: null,
          showTime: false,
          textColor: const Color(0xFF999999),
          gridColor: const Color(0xFF333333),
          interval: const Duration(days: 1),
        );

    /// The path drawn in [color], from a recorded paint of [p].
    Path pathIn(CandleChartPainter p, Color color) {
      final canvas = TestRecordingCanvas();
      p.paint(canvas, size);
      final paths = [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawPath &&
              (call.invocation.positionalArguments[1] as Paint)
                      .color
                      .toARGB32() ==
                  color.toARGB32())
            call.invocation.positionalArguments[0] as Path,
      ];
      expect(paths, hasLength(1), reason: 'one path per coin');
      return paths.single;
    }

    /// The linear value → y mapping of the pane, from the bounds of a bar
    /// spanning [top] down to [bottom] (values).
    double Function(double) mapping(Rect bounds, double top, double bottom) {
      final perUnit = (bounds.bottom - bounds.top) / (top - bottom);
      return (v) => bounds.top + (top - v) * perUnit;
    }

    test('issued / redeemed: issuance stacked up (USDT first), redemption down',
        () {
      // Every candle: USDT +100 / -40, USDC +30 / -80.
      final candles = candlesOf(20);
      final p = painterOf(
        candles,
        paneOf(
          candles,
          from: stablecoinSeriesOf(
            DateTime.utc(2026, 11),
            20,
            flowOf: (coin, _) => switch (coin) {
              Stablecoin.usdt => flow(100, 40),
              Stablecoin.usdc => flow(30, 80),
            },
          ),
        ),
      );
      final usdt = pathIn(p, usdtColor);
      final usdc = pathIn(p, usdcColor);
      // USDT spans +100 down to -40; USDC +130 down to -120.
      final yOf = mapping(usdt.getBounds(), 100, -40);
      expect(usdc.getBounds().top, closeTo(yOf(130), 0.6));
      expect(usdc.getBounds().bottom, closeTo(yOf(-120), 0.6));

      final f = p.frame(size);
      for (final i in [1, 10, 19]) {
        final x = f.xOfIndex(i);
        expect(usdt.contains(Offset(x, yOf(50))), isTrue, reason: '$i');
        expect(usdt.contains(Offset(x, yOf(-20))), isTrue, reason: '$i');
        expect(usdt.contains(Offset(x, yOf(115))), isFalse, reason: '$i');
        expect(usdc.contains(Offset(x, yOf(115))), isTrue, reason: '$i');
        expect(usdc.contains(Offset(x, yOf(-80))), isTrue, reason: '$i');
        expect(usdc.contains(Offset(x, yOf(50))), isFalse, reason: '$i');
        // Bars are narrower than the candle spacing.
        final gap = (f.xOfIndex(i + 1 < 20 ? i + 1 : i - 1) - x) / 2;
        expect(usdt.contains(Offset(x + gap, yOf(50))), isFalse, reason: '$i');
      }
    });

    test('net: positive nets up, negative nets down', () {
      final candles = candlesOf(20);
      final p = painterOf(
        candles,
        paneOf(candles, form: StablecoinForm.net),
      );
      // USDT net +800, USDC net -200.
      final usdt = pathIn(p, usdtColor);
      final usdc = pathIn(p, usdcColor);
      expect(usdt.getBounds().bottom, closeTo(usdc.getBounds().top, 0.6),
          reason: 'both start at the zero line');
      final yOf = mapping(
        Rect.fromLTRB(0, usdt.getBounds().top, 1, usdc.getBounds().bottom),
        800,
        -200,
      );
      final x = p.frame(size).xOfIndex(10);
      expect(usdt.contains(Offset(x, yOf(400))), isTrue);
      expect(usdc.contains(Offset(x, yOf(-100))), isTrue);
      expect(usdc.contains(Offset(x, yOf(400))), isFalse);
    });

    test('candles without a flow draw no bar', () {
      // 25 candles, flows only for the first 20.
      final candles = candlesOf(25);
      final p = painterOf(candles, paneOf(candles));
      final usdt = pathIn(p, usdtColor);
      final f = p.frame(size);
      final bounds = usdt.getBounds();
      final mid = (bounds.top + bounds.bottom) / 2;
      expect(bounds.right, lessThan(f.xOfIndex(20)));
      for (var i = 20; i < 25; i++) {
        expect(usdt.contains(Offset(f.xOfIndex(i), mid)), isFalse);
      }
    });
  });

  group('legend (L1, L2, L4-L6)', () {
    final legendKeys = (
      day: find.byKey(const Key('stablecoin-legend-day')),
      usdt: find.byKey(const Key('stablecoin-legend-usdt')),
      usdc: find.byKey(const Key('stablecoin-legend-usdc')),
      source: find.byKey(const Key('stablecoin-legend-source')),
      status: find.byKey(const Key('stablecoin-legend-status')),
      retry: find.byKey(const Key('stablecoin-retry')),
    );

    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );

    Future<void> pumpChart(
      WidgetTester tester,
      List<Candle> candles,
      StablecoinPane pane, {
      AppLanguage language = AppLanguage.en,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: appLocale(language),
          supportedLocales: [for (final l in AppLanguage.values) appLocale(l)],
          localizationsDelegates: const [
            AppStrings.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: CandleChart(
              candles: candles,
              interval: const Duration(days: 1),
              subPanes: [pane],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Holds a finger on candle [index] until the crosshair shows.
    Future<TestGesture> holdOn(WidgetTester tester, int index) async {
      final painter = tester.widget<CustomPaint>(painterFinder).painter!
          as CandleChartPainter;
      final f = painter.frame(tester.getSize(painterFinder));
      final gesture = await tester.startGesture(
        tester.getTopLeft(painterFinder) +
            Offset(f.xOfIndex(index), f.layout.priceTop + 40),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      return gesture;
    }

    String text(WidgetTester tester, Finder finder) =>
        tester.widget<Text>(finder).data!;

    Color? color(WidgetTester tester, Finder finder) =>
        tester.widget<Text>(finder).style?.color;

    testWidgets('without the crosshair: the latest common day (L2)',
        (tester) async {
      // 25 candles; flows only up to 2026-11-20.
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles));
      expect(text(tester, legendKeys.day), en.stablecoinLatest('2026-11-20'));
      expect(text(tester, legendKeys.usdt), 'USDT +1.00K / -200');
      expect(text(tester, legendKeys.usdc), 'USDC +300 / -500');
      expect(text(tester, legendKeys.source), 'Coin Metrics');
    });

    testWidgets(
        'with the crosshair: the candle day and amounts in the coin colours '
        '(L1, P4)', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles));
      final gesture = await holdOn(tester, 5);
      expect(text(tester, legendKeys.day), en.stablecoinDay('2026-11-06'));
      expect(text(tester, legendKeys.usdt), 'USDT +1.00K / -200');
      expect(color(tester, legendKeys.usdt), usdtColor);
      expect(color(tester, legendKeys.usdc), usdcColor);
      await gesture.up();
      await tester.pumpAndSettle();

      // A candle without a flow falls back to the latest day (FR-007).
      final later = await holdOn(tester, 22);
      expect(text(tester, legendKeys.day), en.stablecoinLatest('2026-11-20'));
      await later.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the net form gives signed nets', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(
          tester, candles, paneOf(candles, form: StablecoinForm.net));
      expect(text(tester, legendKeys.usdt), 'USDT +800');
      expect(text(tester, legendKeys.usdc), 'USDC -200');
    });

    testWidgets('intraday and weekly candles name the day accordingly',
        (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles,
          paneOf(candles, dayNote: StablecoinDayNote.intraday));
      var gesture = await holdOn(tester, 5);
      expect(text(tester, legendKeys.day), en.stablecoinDaily('2026-11-06'));
      await gesture.up();
      await tester.pumpAndSettle();

      await pumpChart(
          tester, candles, paneOf(candles, dayNote: StablecoinDayNote.weekly));
      gesture = await holdOn(tester, 1);
      expect(text(tester, legendKeys.day), en.stablecoinWeek('2026-11-02'));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a published zero day is named with zero amounts (FR-007)',
        (tester) async {
      final candles = candlesOf(25);
      final zeroDay = DateTime.utc(2026, 11, 6);
      final withZero = {
        for (final coin in Stablecoin.values)
          coin: {...series[coin]!, zeroDay: StablecoinFlow.zero},
      };
      await pumpChart(tester, candles, paneOf(candles, from: withZero));
      final gesture = await holdOn(tester, 5);
      expect(text(tester, legendKeys.day), en.stablecoinDay('2026-11-06'));
      expect(text(tester, legendKeys.usdt), 'USDT +0 / -0');
      expect(text(tester, legendKeys.usdc), 'USDC +0 / -0');
      await gesture.up();
      await tester.pumpAndSettle();

      await pumpChart(tester, candles,
          paneOf(candles, from: withZero, form: StablecoinForm.net));
      final net = await holdOn(tester, 5);
      expect(text(tester, legendKeys.usdt), 'USDT 0');
      await net.up();
      await tester.pumpAndSettle();
    });

    testWidgets('loading and unavailable with a retry, credited in every state',
        (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles,
          paneOf(candles, status: StablecoinPaneStatus.loading));
      expect(text(tester, legendKeys.status), en.stablecoinLoading);
      expect(legendKeys.day, findsNothing);
      expect(text(tester, legendKeys.source), 'Coin Metrics');

      var retries = 0;
      await pumpChart(
        tester,
        candles,
        paneOf(
          candles,
          status: StablecoinPaneStatus.unavailable,
          onRetry: () => retries++,
        ),
      );
      expect(find.text(en.stablecoinUnavailable), findsOneWidget);
      expect(text(tester, legendKeys.source), 'Coin Metrics');
      await tester.tap(legendKeys.retry);
      await tester.pumpAndSettle();
      expect(retries, 1);
    });

    testWidgets('Traditional Chinese texts (L6)', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles),
          language: AppLanguage.zhHant);
      expect(text(tester, legendKeys.day), zh.stablecoinLatest('2026-11-20'));
      expect(text(tester, legendKeys.usdt), 'USDT +1.00K / -200');
      expect(text(tester, legendKeys.source), 'Coin Metrics');
      await pumpChart(tester, candles,
          paneOf(candles, status: StablecoinPaneStatus.loading),
          language: AppLanguage.zhHant);
      expect(text(tester, legendKeys.status), zh.stablecoinLoading);
    });

    testWidgets('the MVRV Z legend credits Coin Metrics in every state (L5a)',
        (tester) async {
      final candles = candlesOf(25);
      final source = find.byKey(const Key('mvrv-legend-source'));
      for (final status in MvrvPaneStatus.values) {
        for (final language in AppLanguage.values) {
          await tester.pumpWidget(
            MaterialApp(
              locale: appLocale(language),
              supportedLocales: [
                for (final l in AppLanguage.values) appLocale(l),
              ],
              localizationsDelegates: const [
                AppStrings.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: Scaffold(
                body: CandleChart(
                  candles: candles,
                  interval: const Duration(days: 1),
                  subPanes: [
                    MvrvPane(
                      values: [for (var i = 0; i < candles.length; i++) 1.5],
                      upperZone: false,
                      status: status,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(text(tester, source), 'Coin Metrics',
              reason: '$status $language');
        }
      }
    });
  });
}
