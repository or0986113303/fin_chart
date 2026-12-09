import 'dart:math' as math;

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/alert.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/util/format.dart';
import '../support/fake_alert_notifier.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:fin_chart/widgets/price_pan.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repository.dart';

/// Vertical movement of the price pane (022, contracts/price-pan.md).
void main() {
  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  /// The geometry the chart paints and handles gestures with; its `lo` /
  /// `hi` are the shown range, from which the axis labels are spaced.
  ChartFrame frame(WidgetTester tester) =>
      painter(tester).frame(tester.getSize(painterFinder));

  /// [local] (in the chart's coordinates) on the screen.
  Offset onScreen(WidgetTester tester, Offset local) =>
      tester.getTopLeft(painterFinder) + local;

  /// The middle of the price pane's plot area, on the screen.
  Offset priceMiddle(WidgetTester tester) {
    final f = frame(tester);
    return onScreen(
      tester,
      Offset(f.chartWidth / 2, f.layout.priceTop + f.layout.priceHeight / 2),
    );
  }

  /// The highest high of the candles in view.
  double visibleHigh(ChartFrame f) => [
        for (var i = f.first; i <= f.last; i++) f.candles[i].high,
      ].reduce(math.max);

  /// [count] candles of the fake data.
  List<Candle> fakeCandles([int count = 300]) =>
      [for (var i = 0; i < count; i++) FakeRepository.candleAt(i)];

  /// A [CandleChart] alone, filling an 800 x 600 page.
  Widget chartApp(
    List<Candle> candles, {
    Key? key,
    List<SubPane> subPanes = const [],
    int viewResetCount = 0,
    AppLanguage language = AppLanguage.en,
  }) =>
      MaterialApp(
        locale: appLocale(language),
        supportedLocales: [for (final l in AppLanguage.values) appLocale(l)],
        localizationsDelegates: const [
          AppStrings.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: CandleChart(
            key: key,
            candles: candles,
            subPanes: subPanes,
            viewResetCount: viewResetCount,
          ),
        ),
      );

  Future<void> dragBy(WidgetTester tester, Offset from, Offset by) async {
    await tester.dragFrom(from, by);
    await tester.pumpAndSettle();
  }

  group('moving the price pane (US1)', () {
    testWidgets(
        'a drag straight down moves every candle down by its distance and '
        'shows higher prices (G2, U3)', (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      final before = frame(tester);
      final high = visibleHigh(before);
      final visible = painter(tester).visible;
      final offset = painter(tester).offset;
      expect(painter(tester).priceRange, isNull, reason: 'fitted');

      const d = 120.0;
      await dragBy(tester, priceMiddle(tester), const Offset(0, d));

      final after = frame(tester);
      expect(painter(tester).priceRange, isNotNull, reason: 'moved');
      for (var i = after.first; i <= after.last; i++) {
        final c = after.candles[i];
        expect(after.yOf(c.high), closeTo(before.yOf(c.high) + d, 1));
        expect(after.yOf(c.low), closeTo(before.yOf(c.low) + d, 1));
      }
      expect(after.hi, greaterThan(high));
      expect(after.hi - after.lo, closeTo(before.hi - before.lo, 1e-9));
      expect(painter(tester).visible, visible);
      expect(painter(tester).offset, offset, reason: 'no time change');
    });

    testWidgets('a drag up shows lower prices, never below zero (L2)',
        (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      final before = frame(tester);
      await dragBy(tester, priceMiddle(tester), const Offset(0, -60));
      expect(frame(tester).lo, lessThan(before.lo));

      await dragBy(tester, priceMiddle(tester), const Offset(0, -20000));
      final after = frame(tester);
      expect(after.lo, 0);
      expect(after.hi, closeTo(before.hi - before.lo, 1e-9));
    });

    testWidgets(
        'a sideways drag within 10 px vertically keeps the fitted range and '
        'pans as a straight one (G1, SC-005)', (tester) async {
      Future<double> offsetAfter(Offset by) async {
        // A new chart each time: a new state with the default view.
        await tester.pumpWidget(chartApp(fakeCandles(), key: UniqueKey()));
        final before = frame(tester);
        await dragBy(tester, priceMiddle(tester), by);
        expect(painter(tester).priceRange, isNull, reason: '$by');
        final f = frame(tester);
        expect(f.lo, isNot(before.lo), reason: 'other candles: refitted');
        return painter(tester).offset;
      }

      final straight = await offsetAfter(const Offset(300, 0));
      expect(straight, greaterThan(0));
      for (final dy in [10.0, -10.0, 6.0, -3.0]) {
        expect(await offsetAfter(Offset(300, dy)), closeTo(straight, 1e-9),
            reason: 'dy $dy');
      }
    });

    testWidgets(
        'after a move, horizontal drags, wheel zoom and pinches keep the '
        'range (G3, G7)', (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      await dragBy(tester, priceMiddle(tester), const Offset(0, 80));
      final moved = painter(tester).priceRange;
      expect(moved, isNotNull);

      final offset = painter(tester).offset;
      await dragBy(tester, priceMiddle(tester), const Offset(200, 0));
      expect(painter(tester).offset, isNot(offset), reason: 'panned');
      expect(painter(tester).priceRange, moved);

      final visible = painter(tester).visible;
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(priceMiddle(tester)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 20)));
      await tester.pumpAndSettle();
      expect(painter(tester).visible, isNot(visible), reason: 'zoomed');
      expect(painter(tester).priceRange, moved);

      final zoomed = painter(tester).visible;
      final middle = priceMiddle(tester);
      final a = await tester.startGesture(middle - const Offset(40, 0));
      final b =
          await tester.startGesture(middle + const Offset(40, 0), pointer: 7);
      for (var k = 0; k < 10; k++) {
        await a.moveBy(const Offset(-10, 0));
        await b.moveBy(const Offset(10, 0));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(painter(tester).visible, isNot(zoomed), reason: 'pinched');
      expect(painter(tester).priceRange, moved);
    });

    testWidgets(
        'a vertical movement after a second pointer joined moves nothing '
        '(G6)', (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      final middle = priceMiddle(tester);
      final a = await tester.startGesture(middle);
      await tester.pump();
      final b =
          await tester.startGesture(middle + const Offset(60, 0), pointer: 7);
      await tester.pump();
      for (var k = 0; k < 6; k++) {
        await a.moveBy(const Offset(0, 10));
        await b.moveBy(const Offset(0, 10));
        await tester.pump();
      }
      await b.up();
      await tester.pump();
      for (var k = 0; k < 6; k++) {
        await a.moveBy(const Offset(0, 10));
        await tester.pump();
      }
      await a.up();
      await tester.pumpAndSettle();
      expect(painter(tester).priceRange, isNull);
    });

    testWidgets(
        'a vertical drag from a sub-pane or the time axis moves no range '
        '(G4)', (tester) async {
      final candles = fakeCandles();
      await tester.pumpWidget(chartApp(candles, subPanes: [
        VolumePane(
          maLabel: 'MA 20',
          ma: List<double?>.filled(candles.length, null),
          maColor: const Color(0xFF42A5F5),
        ),
      ]));
      String volumeLegend() => tester
          .widget<Text>(find.byKey(const Key('volume-legend-value')))
          .data!;
      final legend = volumeLegend();
      final f = frame(tester);
      final subMiddle = onScreen(
        tester,
        Offset(f.chartWidth / 2,
            f.layout.subPaneTop(0) + f.layout.subPaneHeight(0) / 2),
      );
      await dragBy(tester, subMiddle, const Offset(0, -150));
      expect(painter(tester).priceRange, isNull, reason: 'sub-pane');
      await dragBy(tester, subMiddle, const Offset(0, 40));
      expect(painter(tester).priceRange, isNull, reason: 'sub-pane');

      final timeAxis = onScreen(
        tester,
        Offset(f.chartWidth / 2,
            f.size.height - CandleChartPainter.timeAxisHeight / 2),
      );
      await dragBy(tester, timeAxis, const Offset(0, -200));
      expect(painter(tester).priceRange, isNull, reason: 'time axis');
      expect(volumeLegend(), legend);
    });

    testWidgets('the price axis column takes part in the price pane (G2)',
        (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      final f = frame(tester);
      final onAxis = onScreen(
        tester,
        Offset(f.chartWidth + CandleChartPainter.priceAxisWidth / 2,
            f.layout.priceTop + f.layout.priceHeight / 2),
      );
      await dragBy(tester, onAxis, const Offset(0, 60));
      expect(painter(tester).priceRange, isNotNull);
    });

    testWidgets('very small prices move and stop at zero (edge case)',
        (tester) async {
      final tiny = [
        for (var i = 0; i < 200; i++)
          Candle(
            time: DateTime.utc(2024).add(Duration(days: i)),
            open: 0.00001234,
            high: 0.00001300 + (i % 7) * 1e-8,
            low: 0.00001180 - (i % 5) * 1e-8,
            close: 0.00001240,
            volume: 1,
          ),
      ];
      await tester.pumpWidget(chartApp(tiny));
      final before = frame(tester);
      await dragBy(tester, priceMiddle(tester), const Offset(0, 100));
      final up = frame(tester);
      expect(up.lo, greaterThan(before.lo));
      expect(up.hi - up.lo, closeTo(before.hi - before.lo, 1e-15));

      await dragBy(tester, priceMiddle(tester), const Offset(0, -100000));
      final down = frame(tester);
      expect(down.lo, 0);
      expect(down.hi - down.lo, closeTo(before.hi - before.lo, 1e-15));
    });

    testWidgets('a vertical drag on a chart without candles throws nothing',
        (tester) async {
      await tester.pumpWidget(chartApp(const []));
      expect(find.text(const AppStringsEn().noData), findsOneWidget);
      await tester.dragFrom(const Offset(400, 300), const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(const AppStringsEn().noData), findsOneWidget);
    });
  });

  group('through the app (US1)', () {
    late AppState state;
    late FakeRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState(SettingsStore());
      await state.load();
    });

    Future<void> openChart(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(FinChartApp(state: state, repository: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    testWidgets('a live candle with a new high keeps a moved range (R1)',
        (tester) async {
      await openChart(tester);
      await dragBy(tester, priceMiddle(tester), const Offset(0, -90));
      final moved = painter(tester).priceRange;
      expect(moved, isNotNull);

      repo.pushCandle(FakeRepository.candleAt(299, close: 400));
      await tester.pumpAndSettle();
      expect(painter(tester).candles.last.high, 400, reason: 'delivered');
      expect(painter(tester).priceRange, moved);
      expect(frame(tester).lo, moved!.lo);
    });

    testWidgets('a sub-pane drag in the app moves no range (G4)',
        (tester) async {
      await state.setVolume('BTCUSDT', const VolumeConfig(enabled: true));
      await openChart(tester);
      final f = frame(tester);
      final sub = onScreen(
        tester,
        Offset(f.chartWidth / 2,
            f.layout.subPaneTop(0) + f.layout.subPaneHeight(0) / 2),
      );
      await dragBy(tester, sub, const Offset(0, -120));
      expect(painter(tester).priceRange, isNull);
    });
  });

  group('fit prices (US2)', () {
    const fitKey = Key('price-fit');

    testWidgets(
        'the button shows exactly while moved, at the bottom right of the '
        'price pane left of the axis (U1)', (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      expect(find.byKey(fitKey), findsNothing);
      await dragBy(tester, priceMiddle(tester), const Offset(0, 80));
      expect(find.byKey(fitKey), findsOneWidget);

      final f = frame(tester);
      final origin = tester.getTopLeft(painterFinder);
      final rect = tester.getRect(find.byKey(fitKey));
      expect(rect.right, lessThanOrEqualTo(origin.dx + f.chartWidth + 0.5));
      expect(rect.left, greaterThan(origin.dx + f.chartWidth / 2));
      expect(rect.bottom,
          lessThanOrEqualTo(origin.dy + f.layout.priceBottom + 0.5));
      expect(
          rect.top,
          greaterThan(
              origin.dy + f.layout.priceTop + f.layout.priceHeight / 2));
    });

    testWidgets('its tooltip in both languages (U2)', (tester) async {
      String tooltip() =>
          tester.widget<IconButton>(find.byKey(fitKey)).tooltip!;

      await tester.pumpWidget(chartApp(fakeCandles()));
      await dragBy(tester, priceMiddle(tester), const Offset(0, 80));
      expect(tooltip(), 'Fit prices to candles');

      await tester.pumpWidget(chartApp(fakeCandles(),
          key: UniqueKey(), language: AppLanguage.zhHant));
      await dragBy(tester, priceMiddle(tester), const Offset(0, 80));
      expect(tooltip(), AppStrings.forLanguage(AppLanguage.zhHant).fitPrices);
      expect(find.byTooltip(tooltip()), findsOneWidget);
    });

    testWidgets(
        'one tap fits the range; later pans refit and the button is gone '
        '(R4, SC-003)', (tester) async {
      await tester.pumpWidget(chartApp(fakeCandles()));
      final fitted = frame(tester);
      await dragBy(tester, priceMiddle(tester), const Offset(0, 150));
      expect(frame(tester).lo, isNot(fitted.lo));

      await tester.tap(find.byKey(fitKey));
      await tester.pumpAndSettle();
      expect(painter(tester).priceRange, isNull);
      expect(find.byKey(fitKey), findsNothing);
      expect(frame(tester).lo, fitted.lo);
      expect(frame(tester).hi, fitted.hi);

      await dragBy(tester, priceMiddle(tester), const Offset(300, 0));
      expect(painter(tester).priceRange, isNull);
      expect(frame(tester).lo, isNot(fitted.lo), reason: 'refitted');
    });

    testWidgets('a load (viewResetCount change) fits the range (R2)',
        (tester) async {
      final candles = fakeCandles();
      await tester.pumpWidget(chartApp(candles));
      await dragBy(tester, priceMiddle(tester), const Offset(0, 80));
      expect(painter(tester).priceRange, isNotNull);
      await tester.pumpWidget(chartApp(candles, viewResetCount: 1));
      await tester.pumpAndSettle();
      expect(painter(tester).priceRange, isNull);
      expect(find.byKey(fitKey), findsNothing);
    });

    group('through the app', () {
      late AppState state;
      late FakeRepository repo;

      setUp(() async {
        SharedPreferences.setMockInitialValues({});
        state = AppState(SettingsStore());
        await state.load();
      });

      Future<void> openChart(WidgetTester tester) async {
        repo = FakeRepository()..enableLive();
        await tester.pumpWidget(FinChartApp(state: state, repository: repo));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BTCUSDT'));
        await tester.pumpAndSettle();
      }

      Future<void> moveDown(WidgetTester tester) async {
        await dragBy(tester, priceMiddle(tester), const Offset(0, 100));
        expect(painter(tester).priceRange, isNotNull);
      }

      Future<void> tapKey(WidgetTester tester, String key) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      testWidgets('after fitting, a live candle with a new high refits (R1)',
          (tester) async {
        await openChart(tester);
        await moveDown(tester);
        await tapKey(tester, 'price-fit');
        repo.pushCandle(FakeRepository.candleAt(299, close: 400));
        await tester.pumpAndSettle();
        expect(painter(tester).priceRange, isNull);
        expect(frame(tester).hi, greaterThan(400));
      });

      testWidgets(
          'an interval switch, Reset this chart and reopening the chart '
          'start fitted (R2, R3, FR-009)', (tester) async {
        await openChart(tester);
        await moveDown(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, '4h'));
        await tester.pumpAndSettle();
        expect(painter(tester).priceRange, isNull, reason: 'interval');
        expect(find.byKey(fitKey), findsNothing);

        await moveDown(tester);
        await tapKey(tester, 'indicators-button');
        await tapKey(tester, 'reset-symbol');
        await tapKey(tester, 'confirm-reset');
        expect(painter(tester).priceRange, isNull, reason: 'reset');

        await moveDown(tester);
        final page = tester.element(find.byType(BackButton));
        await tester.tap(
            find.byTooltip(MaterialLocalizations.of(page).backButtonTooltip));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BTCUSDT'));
        await tester.pumpAndSettle();
        expect(painter(tester).priceRange, isNull, reason: 'reopened');
      });

      testWidgets('a vertical move stores nothing (FR-009)', (tester) async {
        await openChart(tester);
        await dragBy(tester, priceMiddle(tester), const Offset(200, 0));
        final prefs = await SharedPreferences.getInstance();
        Map<String, Object?> stored() =>
            {for (final k in prefs.getKeys()) k: prefs.get(k)};
        final before = stored();
        expect(before.keys, contains('view.BTCUSDT.1d'));

        await moveDown(tester);
        expect(stored(), equals(before));
      });
    });
  });

  group('drawing in the moved area (US3)', () {
    late AppState state;
    late FakeRepository repo;
    late FakeAlertNotifier notifier;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      state = AppState(SettingsStore());
      await state.load();
      notifier = FakeAlertNotifier();
    });

    Future<void> openChart(WidgetTester tester) async {
      repo = FakeRepository()..enableLive();
      await tester.pumpWidget(
        FinChartApp(state: state, repository: repo, notifier: notifier),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('BTCUSDT'));
      await tester.pumpAndSettle();
    }

    Future<void> tapKey(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    /// A point of the plot area [fraction] of the price pane from the top,
    /// [xFraction] of its width from the left (chart coordinates).
    Offset at(ChartFrame f, double fraction, [double xFraction = 0.5]) =>
        Offset(
          f.chartWidth * xFraction,
          f.layout.priceTop + f.layout.priceHeight * fraction,
        );

    /// Moves the pane down by 1.1 pane heights: the top shows prices more
    /// than one visible range above the candles.
    Future<void> moveFar(WidgetTester tester) async {
      final f = frame(tester);
      await dragBy(tester, onScreen(tester, at(f, 0.05)),
          Offset(0, f.layout.priceHeight * 1.1));
      expect(painter(tester).priceRange, isNotNull);
    }

    testWidgets(
        'one drag and one tap place a line a visible range above the '
        'candles, at the price shown there (SC-001, SC-002, D1, D2)',
        (tester) async {
      await openChart(tester);
      final fitted = frame(tester);
      final high = visibleHigh(fitted);
      final range = fitted.hi - fitted.lo;

      await moveFar(tester);
      await tapKey(tester, 'tool-hline');
      final f = frame(tester);
      final tap = at(f, 0.05);
      await tester.tapAt(onScreen(tester, tap));
      await tester.pumpAndSettle();

      final line = state.drawingsFor('BTCUSDT').single as HorizontalLine;
      expect(line.price, snapPrice(f.priceAt(tap.dy)));
      expect(line.price, greaterThanOrEqualTo(high + range));

      await tapKey(tester, 'price-fit');
      expect(state.drawingsFor('BTCUSDT').single, line, reason: 'D2');
    });

    testWidgets(
        'a trend line keeps both points across a vertical move (D1, '
        'research D7)', (tester) async {
      await openChart(tester);
      await moveFar(tester);
      await tapKey(tester, 'tool-trend');
      final f1 = frame(tester);
      final first = at(f1, 0.2, 0.3);
      await tester.tapAt(onScreen(tester, first));
      await tester.pumpAndSettle();
      final firstPrice = f1.priceAt(first.dy);

      await dragBy(
          tester, onScreen(tester, at(f1, 0.5, 0.5)), const Offset(0, -60));
      final f2 = frame(tester);
      expect(f2.lo, isNot(f1.lo), reason: 'moved again');
      final second = at(f2, 0.3, 0.7);
      await tester.tapAt(onScreen(tester, second));
      await tester.pumpAndSettle();

      final line = state.drawingsFor('BTCUSDT').single as TrendLine;
      expect(line.a.price, closeTo(firstPrice, 1e-9));
      expect(line.b.price, closeTo(f2.priceAt(second.dy), 1e-9));
    });

    testWidgets(
        'a drag on the selected line moves the line into the empty area, '
        'not the range (G5, US3 s3)', (tester) async {
      await openChart(tester);
      await moveFar(tester);
      // Back up by 0.6 pane heights: candles in the lower part of the pane,
      // empty prices above them.
      final far = frame(tester);
      await dragBy(tester, onScreen(tester, at(far, 0.5)),
          Offset(0, -far.layout.priceHeight * 0.6));
      final moved = painter(tester).priceRange;
      final f = frame(tester);
      // A line where the candles are, near the bottom of the pane.
      final price = snapPrice(f.priceAt(at(f, 0.8).dy));
      await state.addDrawing('BTCUSDT', HorizontalLine(price: price));
      await tester.pumpAndSettle();
      final y0 = f.yOf(price);
      await tester.tapAt(onScreen(tester, Offset(f.chartWidth / 2, y0)));
      await tester.pumpAndSettle();
      expect(painter(tester).selectedDrawingId, 'd1');

      await dragBy(tester, onScreen(tester, Offset(f.chartWidth / 2, y0)),
          const Offset(0, -200));
      expect(painter(tester).priceRange, moved, reason: 'range unchanged');
      final expected = snapPrice(price + f.priceAt(y0 - 200) - f.priceAt(y0));
      expect(state.drawingsFor('BTCUSDT'),
          [HorizontalLine(id: 'd1', price: expected)]);
    });

    testWidgets('the crosshair shows the candle under the finger as before',
        (tester) async {
      await openChart(tester);
      String legend() =>
          tester.widget<Text>(find.byKey(const Key('price-legend'))).data!;

      Future<(String, int?)> pressAt(Offset local) async {
        final g = await tester.startGesture(onScreen(tester, local));
        await tester.pump(const Duration(milliseconds: 700));
        final shown = (legend(), painter(tester).selected);
        await g.up();
        await tester.pumpAndSettle();
        return shown;
      }

      final point = at(frame(tester), 0.5, 0.4);
      final fitted = await pressAt(point);
      expect(fitted.$2, isNotNull);
      await moveFar(tester);
      expect(await pressAt(point), fitted);
    });

    testWidgets(
        'an alert line placed in the moved area is selected at its y and '
        'fires on a crossing price (D2, US3 s4, FR-005)', (tester) async {
      await openChart(tester);
      await moveFar(tester);
      await tapKey(tester, 'tool-hline');
      final f = frame(tester);
      await tester.tapAt(onScreen(tester, at(f, 0.1)));
      await tester.pumpAndSettle();
      final line = state.drawingsFor('BTCUSDT').single as HorizontalLine;
      await state.setAlert('BTCUSDT', line.id, AlertRepeat.once);
      await tester.pumpAndSettle();

      await tester
          .tapAt(onScreen(tester, Offset(f.chartWidth / 2, f.yOf(line.price))));
      await tester.pumpAndSettle();
      expect(painter(tester).selectedDrawingId, line.id);

      for (final price in [line.price - 1, line.price + 1]) {
        repo.pushPriceToAll('BTCUSDT', price);
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(state.drawingsFor('BTCUSDT').single.alert!.state,
          AlertState.triggered);
    });
  });

  test('PriceRange is the type the painter carries', () {
    const range = PriceRange(1, 2);
    expect(
      CandleChartPainter(
        candles: const [],
        overlays: const [],
        visible: 10,
        offset: 0,
        selected: null,
        showTime: true,
        textColor: const Color(0xFF000000),
        gridColor: const Color(0xFF000000),
        priceRange: range,
      ).frame(const Size(100, 100)).hi,
      2,
    );
  });
}
