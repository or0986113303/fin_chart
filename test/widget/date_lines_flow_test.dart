import 'dart:async';

import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/date_period.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repository.dart';

/// Date lines in the app (025, contract S1, S2, S6 and the interval switch of
/// P4).
void main() {
  // Expected Traditional Chinese texts come from the strings class, so this
  // file contains no CJK text.
  const zh = AppStringsZhHant();
  const en = AppStringsEn();
  late AppState state;
  late FakeRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
    repository = FakeRepository();
  });

  final painterFinder = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is CandleChartPainter,
  );

  CandleChartPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(painterFinder).painter! as CandleChartPainter;

  Size chartSize(WidgetTester tester) => tester.getSize(painterFinder);

  /// Whether the chart on screen draws date lines, and has some in view.
  bool lined(WidgetTester tester) {
    final p = painter(tester);
    return p.showDateLines && p.dateLines(chartSize(tester)).isNotEmpty;
  }

  /// The starts the contract expects in view of the chart on screen (P2).
  List<DateTime> expectedStarts(WidgetTester tester) {
    final p = painter(tester);
    final f = p.frame(chartSize(tester));
    final first = p.candles.first.time;
    final left = f.timeAt(0);
    return periodStarts(
      left.isBefore(first) ? first : left,
      f.timeAt(f.chartWidth).add(const Duration(milliseconds: 1)),
      datePeriodFor(p.interval),
    );
  }

  List<DateTime> drawnStarts(WidgetTester tester) => [
        for (final l in painter(tester).dateLines(chartSize(tester))) l.time,
      ];

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<Market, FakeRepository> markets = const {},
  }) async {
    await tester.pumpWidget(
      FinChartApp(state: state, repository: repository, markets: markets),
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

  /// Opens the indicator sheet and scrolls the date lines switch into view.
  Future<Finder> openSwitch(WidgetTester tester) async {
    await tapKey(tester, const Key('indicators-button'));
    final toggle = find.byKey(const Key('date-lines-switch'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    return toggle;
  }

  group('the switch (S1, S2)', () {
    testWidgets('off by default, after the moon phase switch; two taps',
        (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(painter(tester).showDateLines, isFalse);

      // Tap 1: the indicators button; tap 2: the switch (scrolling the sheet
      // to it is not a tap, SC-002).
      final toggle = await openSwitch(tester);
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(
        tester.getTopLeft(toggle).dy,
        greaterThan(tester.getTopLeft(find.byKey(const Key('moon-switch'))).dy),
        reason: 'placed after the moon phase switch',
      );
      await tapKey(tester, const Key('date-lines-switch'));

      expect(state.dateLines, isTrue);
      expect(tester.widget<Switch>(toggle).value, isTrue);
      expect(lined(tester), isTrue, reason: 'lines at once');
      expect(drawnStarts(tester), expectedStarts(tester));

      await tapKey(tester, const Key('date-lines-switch'));
      expect(state.dateLines, isFalse);
      expect(painter(tester).showDateLines, isFalse);
      expect(painter(tester).dateLines(chartSize(tester)), isEmpty);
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
      await openSwitch(tester);
      await tapKey(tester, const Key('date-lines-switch'));
      await closeSheet(tester);
      await back(tester);

      await openChart(tester, 'BTCUSDT');
      expect(lined(tester), isTrue, reason: 'another symbol');
      await tester.tap(find.text('1h'));
      await tester.pumpAndSettle();
      expect(lined(tester), isTrue, reason: 'another interval');
      expect(drawnStarts(tester), expectedStarts(tester));
      await back(tester);

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('row-$bybit')),
          matching: find.text('BTCUSDT'),
        ),
      );
      await tester.pumpAndSettle();
      expect(lined(tester), isTrue, reason: 'another market');
    });

    testWidgets('with the lines on, a tap selects a line and a drag pans',
        (tester) async {
      await state.setDateLines(true);
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(lined(tester), isTrue);
      final origin = tester.getTopLeft(painterFinder);

      // Select a horizontal line placed in the middle of the price pane.
      var f = painter(tester).frame(chartSize(tester));
      final price = f.priceAt(f.layout.priceTop + f.layout.priceHeight / 2);
      await state.addDrawing('BTCUSDT', HorizontalLine(price: price));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('drawing-delete')), findsNothing);
      f = painter(tester).frame(chartSize(tester));
      await tester.tapAt(origin + Offset(f.chartWidth / 2, f.yOf(price)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('drawing-delete')), findsOneWidget);

      // A horizontal drag away from the line pans the chart.
      final before = painter(tester).offset;
      await tester.dragFrom(
        origin + Offset(f.chartWidth / 2, f.layout.priceTop + 10),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).offset, greaterThan(before));
      expect(drawnStarts(tester), expectedStarts(tester));
    });
  });

  group('switching the interval while it loads (P4)', () {
    testWidgets('lines of the chosen interval over the candles shown',
        (tester) async {
      await state.setDateLines(true);
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await tester.tap(find.text('1h'));
      await tester.pumpAndSettle();
      expect(painter(tester).interval, const Duration(hours: 1));
      final hourly = painter(tester).candles;

      final gate = Completer<void>();
      repository.candlesGate = gate;
      await tester.tap(find.text('1d'));
      await tester.pump();
      await tester.pump();
      expect(repository.candleFetchArgs.last, ('BTCUSDT', '1d'));
      final loading = painter(tester);
      expect(loading.interval, const Duration(days: 1));
      // The fake gives the same candles for every interval: the list shown
      // is the one fetched for 1h, still on screen while 1d loads.
      expect(
        identical(loading.candles, hourly),
        isTrue,
        reason: 'the 1h candles are still shown',
      );
      expect(lined(tester), isTrue);
      expect(drawnStarts(tester), expectedStarts(tester));
      for (final t in drawnStarts(tester)) {
        expect(t.day, 1, reason: 'months of the chosen interval');
      }

      gate.complete();
      repository.candlesGate = null;
      await tester.pumpAndSettle();
      final loaded = painter(tester);
      expect(identical(loaded.candles, hourly), isFalse);
      expect(lined(tester), isTrue);
      expect(drawnStarts(tester), expectedStarts(tester));
      for (final t in drawnStarts(tester)) {
        expect(t.day, 1, reason: 'months on a daily chart');
      }
    });
  });

  group('texts (S6)', () {
    testWidgets('the switch row in both languages (FR-007)', (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await openSwitch(tester);
      expect(find.text(zh.dateLinesTitle), findsOneWidget);
      expect(find.text(zh.dateLinesHint), findsOneWidget);
      await closeSheet(tester);
      await back(tester);

      await state.setLanguage(AppLanguage.en);
      await tester.pumpAndSettle();
      await openChart(tester, 'BTCUSDT');
      await openSwitch(tester);
      expect(find.text(en.dateLinesTitle), findsOneWidget);
      expect(find.text(en.dateLinesHint), findsOneWidget);
    });
  });
}
