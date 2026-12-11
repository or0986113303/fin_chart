import 'dart:ui' show PathMetric;

import 'package:fin_chart/indicators/holder_supply.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The holder sub-pane: painting (029 contract A1, A3, research D6) and
/// legend (A1, A4, V4, L1, L2, L5).
void main() {
  const size = Size(800, 600);
  const en = AppStringsEn();
  const zh = AppStringsZhHant();
  const day = Duration(days: 1);
  final moreColor = Color(HolderGroup.moreThanYear.color);
  final lessColor = Color(HolderGroup.lessThanYear.color);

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

  /// Holding-time days from 2026-11-01 to 2026-11-20 without 2026-11-10:
  /// on day i (from 0) 13.00 M + i × 10 K held a year or more, 7.00 M − i ×
  /// 10 K less.
  final timeSeries = HolderSeries(
    coin: HolderCoin.btc,
    form: HolderForm.holdingTime,
    days: [
      for (var i = 0; i < 20; i++)
        if (i != 9)
          HolderDay(DateTime.utc(2026, 11, 1 + i), [
            13000000.0 + i * 10000,
            7000000.0 - i * 10000,
          ]),
    ],
  );

  /// Balance days from 2026-11-01 to 2026-11-20: group k holds (k + 1) M.
  final amountSeries = HolderSeries(
    coin: HolderCoin.btc,
    form: HolderForm.holdingAmount,
    days: [
      for (var i = 0; i < 20; i++)
        HolderDay(DateTime.utc(2026, 11, 1 + i),
            [for (var k = 0; k < 5; k++) (k + 1) * 1e6]),
    ],
  );

  HoldersPane paneOf(
    List<Candle> candles, {
    HolderSeries? from,
    HoldersPaneStatus status = HoldersPaneStatus.ready,
    bool intraday = false,
    VoidCallback? onRetry,
  }) {
    final s = from ?? timeSeries;
    final ready = status == HoldersPaneStatus.ready;
    return HoldersPane(
      label: en.holdersTitle,
      form: s.form,
      values: ready ? holderSupplyForCandles(candles, day, s) : const [],
      status: status,
      latest: ready ? s.latest : null,
      intraday: intraday,
      onRetry: onRetry,
    );
  }

  group('painting (A3, D6)', () {
    CandleChartPainter painterOf(List<Candle> candles, HoldersPane pane) =>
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
          interval: day,
        );

    /// The stroked paths drawn in [color], from a recorded paint of [p].
    List<Path> strokesIn(CandleChartPainter p, Color color) {
      final canvas = TestRecordingCanvas();
      p.paint(canvas, size);
      return [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawPath)
            if (call.invocation.positionalArguments[1] case final Paint paint
                when paint.style == PaintingStyle.stroke &&
                    paint.color.toARGB32() == color.toARGB32())
              call.invocation.positionalArguments[0] as Path,
      ];
    }

    test('one line per group in the group colours, inside the sub-pane', () {
      final candles = candlesOf(25);
      final p = painterOf(candles, paneOf(candles));
      final more = strokesIn(p, moreColor).single.getBounds();
      final less = strokesIn(p, lessColor).single.getBounds();
      final layout = p.frame(size).layout;
      final top = layout.subPaneTop(0);
      final bottom = top + layout.subPaneHeight(0);
      for (final b in [more, less]) {
        expect(b.top, greaterThanOrEqualTo(top));
        expect(b.bottom, lessThanOrEqualTo(bottom));
      }
      // More coins are higher up.
      expect(more.bottom, lessThan(less.top));
    });

    test('the axis fits the visible values, not zero', () {
      final candles = candlesOf(25);
      final p = painterOf(candles, paneOf(candles));
      final more = strokesIn(p, moreColor).single.getBounds();
      final less = strokesIn(p, lessColor).single.getBounds();
      final layout = p.frame(size).layout;
      // From 6.81 M to 13.19 M with 8 % padding fills most of the pane;
      // with zero included it would fill about half.
      expect(
          (less.bottom - more.top) / layout.subPaneHeight(0), greaterThan(0.7));
    });

    test('lines run day by day and break where a day is missing (A3)', () {
      final candles = candlesOf(25);
      final p = painterOf(candles, paneOf(candles));
      final f = p.frame(size);
      final path = strokesIn(p, moreColor).single;
      final List<PathMetric> parts = path.computeMetrics().toList();
      // 2026-11-01..09, then 11-11..20; the candles after 11-20 have none.
      expect(parts, hasLength(2));
      final bounds = path.getBounds();
      expect(bounds.left, closeTo(f.xOfIndex(0), 0.01));
      expect(bounds.right, closeTo(f.xOfIndex(19), 0.01));
    });

    test('five lines in the balance form', () {
      final candles = candlesOf(25);
      final p = painterOf(candles, paneOf(candles, from: amountSeries));
      final tops = [
        for (final group in HolderForm.holdingAmount.groups)
          strokesIn(p, Color(group.color)).single.getBounds().top,
      ];
      // Group k holds (k + 1) M, so each line is above the one before.
      for (var k = 1; k < tops.length; k++) {
        expect(tops[k], lessThan(tops[k - 1]));
      }
    });

    test('nothing is drawn while loading, unavailable or unsupported', () {
      final candles = candlesOf(25);
      for (final status in [
        HoldersPaneStatus.loading,
        HoldersPaneStatus.unavailable,
        HoldersPaneStatus.unsupported,
      ]) {
        final p = painterOf(candles, paneOf(candles, status: status));
        expect(strokesIn(p, moreColor), isEmpty, reason: '$status');
        expect(strokesIn(p, lessColor), isEmpty, reason: '$status');
      }
    });
  });

  group('legend (A1, A4, V4, L1, L2, L5)', () {
    final keys = (
      day: find.byKey(const Key('holders-legend-day')),
      more: find.byKey(const Key('holders-legend-moreThanYear')),
      less: find.byKey(const Key('holders-legend-lessThanYear')),
      source: find.byKey(const Key('holders-legend-source')),
      status: find.byKey(const Key('holders-legend-status')),
      retry: find.byKey(const Key('holders-retry')),
    );

    final painterFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is CandleChartPainter,
    );

    Future<void> pumpChart(
      WidgetTester tester,
      List<Candle> candles,
      HoldersPane pane, {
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
              interval: day,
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

    testWidgets('without the crosshair: the newest day (A4, V4)',
        (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles));
      expect(find.text(en.holdersTitle), findsOneWidget);
      expect(text(tester, keys.day), en.holdersLatest('2026-11-20'));
      expect(text(tester, keys.more), 'Over 1 year 13.19M');
      expect(text(tester, keys.less), 'Under 1 year 6.81M');
      expect(text(tester, keys.source), 'BGeometrics');
    });

    testWidgets('with the crosshair: the candle day in the group colours (A4)',
        (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles));
      final gesture = await holdOn(tester, 5);
      expect(text(tester, keys.day), en.holdersDay('2026-11-06'));
      expect(text(tester, keys.more), 'Over 1 year 13.05M');
      expect(text(tester, keys.less), 'Under 1 year 6.95M');
      expect(color(tester, keys.more), moreColor);
      expect(color(tester, keys.less), lessColor);
      await gesture.up();
      await tester.pumpAndSettle();

      // A missing day falls back to the newest day.
      final gap = await holdOn(tester, 9);
      expect(text(tester, keys.day), en.holdersLatest('2026-11-20'));
      await gap.up();
      await tester.pumpAndSettle();
    });

    testWidgets('intraday candles say the values are the whole day (A1)',
        (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles, intraday: true));
      final gesture = await holdOn(tester, 5);
      expect(text(tester, keys.day), en.holdersDaily('2026-11-06'));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the balance form names its five bands', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles, from: amountSeries));
      final texts = [
        for (final group in HolderForm.holdingAmount.groups)
          text(tester, find.byKey(Key('holders-legend-${group.name}'))),
      ];
      expect(texts, [
        '< 1 1.00M',
        '1–10 2.00M',
        '10–100 3.00M',
        '100–1K 4.00M',
        '≥ 1K 5.00M'
      ]);
    });

    testWidgets(
        'loading, unavailable with a retry, unsupported; credited in '
        'every state (L1, L2, L5)', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(
          tester, candles, paneOf(candles, status: HoldersPaneStatus.loading));
      expect(text(tester, keys.status), en.holdersLoading);
      expect(keys.day, findsNothing);
      expect(text(tester, keys.source), 'BGeometrics');

      await pumpChart(tester, candles,
          paneOf(candles, status: HoldersPaneStatus.unsupported));
      expect(text(tester, keys.status), en.holdersUnsupported);
      expect(text(tester, keys.source), 'BGeometrics');

      var retries = 0;
      await pumpChart(
        tester,
        candles,
        paneOf(
          candles,
          status: HoldersPaneStatus.unavailable,
          onRetry: () => retries++,
        ),
      );
      expect(find.text(en.holdersUnavailable), findsOneWidget);
      expect(text(tester, keys.source), 'BGeometrics');
      await tester.tap(keys.retry);
      await tester.pumpAndSettle();
      expect(retries, 1);
    });

    testWidgets('Traditional Chinese texts', (tester) async {
      final candles = candlesOf(25);
      await pumpChart(tester, candles, paneOf(candles),
          language: AppLanguage.zhHant);
      expect(text(tester, keys.day), zh.holdersLatest('2026-11-20'));
      expect(text(tester, keys.more), '${zh.holdersMoreThanYear} 13.19M');
      expect(text(tester, keys.source), 'BGeometrics');
      await pumpChart(
          tester, candles, paneOf(candles, status: HoldersPaneStatus.loading),
          language: AppLanguage.zhHant);
      expect(text(tester, keys.status), zh.holdersLoading);
    });
  });
}
