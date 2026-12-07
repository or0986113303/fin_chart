import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/l10n/app_strings.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/moon_phase.dart';
import 'package:fin_chart/util/format.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repository.dart';

/// Moon phase marks in the app (023, contract S1-S2 and L1-L4).
void main() {
  // Expected Traditional Chinese texts come from the strings class, so this
  // file contains no CJK text.
  const zh = AppStringsZhHant();
  const en = AppStringsEn();
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
  });

  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  /// Whether the chart on screen marks moon phases, and has marks in view.
  bool marked(WidgetTester tester) {
    final p = painter(tester);
    return p.moonPhases &&
        p.moonMarks(tester.getSize(painterFinder)).isNotEmpty;
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<Market, FakeRepository> markets = const {},
  }) async {
    await tester.pumpWidget(
      FinChartApp(
        state: state,
        repository: FakeRepository(),
        markets: markets,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    final context = tester.element(find.byType(ChartScreen));
    await tester.tap(
      find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip),
    );
    await tester.pumpAndSettle();
  }

  /// Closes the indicator sheet by tapping above it.
  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
  }

  /// Opens the chart of the watchlist row of listing [key] (its symbol is
  /// [key] without a market prefix).
  Future<void> openChart(WidgetTester tester, String key) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('row-$key')),
        matching: find.text(key.split(':').last),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('the switch (S1, S2)', () {
    testWidgets('off by default; two taps turn it on, one more off',
        (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(painter(tester).moonPhases, isFalse);

      // Tap 1: the indicators button; tap 2: the switch (scrolling the sheet
      // to it is not a tap, SC-002).
      await tapKey(tester, const Key('indicators-button'));
      final toggle = find.byKey(const Key('moon-switch'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggle).value, isFalse);
      await tapKey(tester, const Key('moon-switch'));

      expect(state.moonPhases, isTrue);
      expect(tester.widget<Switch>(toggle).value, isTrue);
      expect(marked(tester), isTrue, reason: 'marks at once');

      await tapKey(tester, const Key('moon-switch'));
      expect(state.moonPhases, isFalse);
      expect(painter(tester).moonPhases, isFalse);
      expect(painter(tester).moonMarks(tester.getSize(painterFinder)), isEmpty);
    });

    testWidgets('on in one chart: on for another symbol, interval and market',
        (tester) async {
      const bybit = 'bybit-spot:BTCUSDT';
      await state.addSymbol(bybit);
      await pumpApp(
        tester,
        markets: {Market.bybitSpot: FakeRepository()},
      );
      await openChart(tester, 'ETHUSDT');
      await tapKey(tester, const Key('indicators-button'));
      await tester.ensureVisible(find.byKey(const Key('moon-switch')));
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('moon-switch'));
      await closeSheet(tester);
      await back(tester);

      await openChart(tester, 'BTCUSDT');
      expect(marked(tester), isTrue, reason: 'another symbol');
      await tester.tap(find.text('1h'));
      await tester.pumpAndSettle();
      expect(painter(tester).moonPhases, isTrue, reason: 'another interval');
      await back(tester);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('row-$bybit')),
          matching: find.text('BTCUSDT'),
        ),
      );
      await tester.pumpAndSettle();
      expect(marked(tester), isTrue, reason: 'another market');
    });

    testWidgets('the switch row in both languages (FR-007)', (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await tapKey(tester, const Key('indicators-button'));
      await tester.ensureVisible(find.byKey(const Key('moon-switch')));
      await tester.pumpAndSettle();
      expect(find.text(zh.moonPhasesTitle), findsOneWidget);
      expect(find.text(zh.moonPhasesHint), findsOneWidget);
      await closeSheet(tester);
      await back(tester);

      await state.setLanguage(AppLanguage.en);
      await tester.pumpAndSettle();
      await openChart(tester, 'BTCUSDT');
      await tapKey(tester, const Key('indicators-button'));
      await tester.ensureVisible(find.byKey(const Key('moon-switch')));
      await tester.pumpAndSettle();
      expect(find.text(en.moonPhasesTitle), findsOneWidget);
      expect(find.text(en.moonPhasesHint), findsOneWidget);
    });
  });

  group('the legend (L1-L4)', () {
    final legend = find.byKey(const Key('moon-legend'));

    /// The index of the candle whose span holds [time].
    int candleHolding(List<Candle> candles, DateTime time) {
      var i = 0;
      while (i + 1 < candles.length && !candles[i + 1].time.isAfter(time)) {
        i++;
      }
      return i;
    }

    /// Holds a finger on candle [index] in the price pane until the
    /// crosshair shows; the caller lifts it.
    Future<TestGesture> holdOn(WidgetTester tester, int index) async {
      final f = painter(tester).frame(tester.getSize(painterFinder));
      final at = tester.getTopLeft(painterFinder) +
          Offset(
            f.xOfIndex(index),
            f.layout.priceTop + f.layout.priceHeight / 2,
          );
      final gesture = await tester.startGesture(at);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      return gesture;
    }

    Future<void> lift(WidgetTester tester, TestGesture gesture) async {
      await gesture.up();
      await tester.pumpAndSettle();
    }

    /// A mark well inside the plot of the chart on screen.
    ({MoonPhaseEvent event, Offset center}) innerMark(WidgetTester tester) {
      final p = painter(tester);
      final size = tester.getSize(painterFinder);
      final width = p.frame(size).chartWidth;
      return p
          .moonMarks(size)
          .firstWhere((m) => m.center.dx > 60 && m.center.dx < width - 60);
    }

    testWidgets(
        'the crosshair on a candle holding a phase names it with its UTC '
        'moment; elsewhere and without the crosshair nothing (L1, L2)',
        (tester) async {
      await state.setMoonPhases(true);
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(legend, findsNothing, reason: 'no crosshair');

      final mark = innerMark(tester);
      final i = candleHolding(painter(tester).candles, mark.event.time);
      var gesture = await holdOn(tester, i);
      expect(legend, findsOneWidget);
      expect(
        find.text(
          zh.moonPhaseLegend(
            zh.moonPhaseName(mark.event.phase),
            formatUtcMoment(mark.event.time),
          ),
        ),
        findsOneWidget,
      );
      await lift(tester, gesture);
      expect(legend, findsNothing, reason: 'the crosshair is gone');

      // Daily candles: the next phase is at least 13 days away.
      gesture = await holdOn(tester, i + 3);
      expect(legend, findsNothing, reason: 'a candle without a phase');
      await lift(tester, gesture);

      await state.setMoonPhases(false);
      await tester.pumpAndSettle();
      gesture = await holdOn(tester, i);
      expect(legend, findsNothing, reason: 'marks off');
      await lift(tester, gesture);
    });

    testWidgets('a phase at a candle start belongs to that candle (L3)',
        (tester) async {
      final e =
          moonPhaseEvents(DateTime.utc(2024, 3), DateTime.utc(2024, 4)).first;
      const step = Duration(minutes: 15);
      final candles = [
        for (var i = 0; i < 80; i++)
          Candle(
            time: e.time.add(step * (i - 40)),
            open: 100,
            high: 104,
            low: 97,
            close: 101,
            volume: 10,
          ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          locale: appLocale(AppLanguage.en),
          supportedLocales: [for (final l in AppLanguage.values) appLocale(l)],
          localizationsDelegates: const [
            AppStrings.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: CandleChart(
              candles: candles,
              interval: step,
              moonPhases: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      var gesture = await holdOn(tester, 40);
      expect(
        find.text(
          en.moonPhaseLegend(
            en.moonPhaseName(e.phase),
            formatUtcMoment(e.time),
          ),
        ),
        findsOneWidget,
      );
      await lift(tester, gesture);
      gesture = await holdOn(tester, 39);
      expect(legend, findsNothing);
      await lift(tester, gesture);
    });

    testWidgets('English text, read by screen readers (L4)', (tester) async {
      final semantics = tester.ensureSemantics();
      await state.setMoonPhases(true);
      await state.setLanguage(AppLanguage.en);
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');

      final mark = innerMark(tester);
      final gesture = await holdOn(
        tester,
        candleHolding(painter(tester).candles, mark.event.time),
      );
      final text = en.moonPhaseLegend(
        en.moonPhaseName(mark.event.phase),
        formatUtcMoment(mark.event.time),
      );
      expect(find.text(text), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(text))),
        findsWidgets,
      );
      await lift(tester, gesture);
      semantics.dispose();
    });
  });
}
