import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/l10n/app_strings_en.dart';
import 'package:fin_chart/l10n/app_strings_zh_hant.dart';
import 'package:fin_chart/models/app_language.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/screens/chart_screen.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_repository.dart';

/// The vertical line tool in the app (026, contract F1-F8 and the following
/// of P6).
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

  ChartFrame frame(WidgetTester tester) =>
      painter(tester).frame(tester.getSize(painterFinder));

  Offset onScreen(WidgetTester tester, Offset p) =>
      tester.getTopLeft(painterFinder) + p;

  List<VerticalLine> lines(String key) =>
      state.drawingsFor(key).whereType<VerticalLine>().toList();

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

  Future<void> openChart(WidgetTester tester, String key) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('row-$key')),
        matching: find.text(key.split(':').last),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Chooses the tool and taps the price pane at [x]; returns the moment the
  /// line should take.
  Future<DateTime> place(WidgetTester tester, double x) async {
    await tapKey(tester, const Key('tool-vline'));
    final f = frame(tester);
    final expected = f.slotStartAt(x);
    await tester.tapAt(onScreen(tester, Offset(x, f.layout.priceTop + 40)));
    await tester.pumpAndSettle();
    return expected;
  }

  bool toolSelected(WidgetTester tester) =>
      tester
          .widget<IconButton>(find.byKey(const Key('tool-vline')))
          .isSelected ??
      false;

  /// Every vertical line on screen stands at its moment's x.
  void expectAtTheirMoments(WidgetTester tester) {
    final f = frame(tester);
    for (final l
        in painter(tester).verticalLines(tester.getSize(painterFinder))) {
      expect(l.x, f.xOfTime(l.line.time));
    }
  }

  group('placing (F1, F2)', () {
    testWidgets('after the text tool; two taps place a line on a candle start',
        (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(
        tester.getTopLeft(find.byKey(const Key('tool-vline'))).dx,
        greaterThan(tester.getTopLeft(find.byKey(const Key('tool-text'))).dx),
      );

      final f = frame(tester);
      final x = f.xOfIndex(250) + f.candleWidth / 4;
      final expected = await place(tester, x);
      expect(expected, painter(tester).candles[250].time);
      expect(lines('BTCUSDT').map((l) => l.time), [expected]);
      expect(toolSelected(tester), isFalse, reason: 'the tool is released');
      expect(
        painter(tester).verticalLines(tester.getSize(painterFinder)),
        hasLength(1),
      );
    });

    testWidgets('in the empty area right of the newest candle', (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await tester.dragFrom(
        tester.getCenter(painterFinder),
        const Offset(-600, 0),
      );
      await tester.pumpAndSettle();
      final newest = painter(tester).candles.last.time;
      final expected = await place(tester, frame(tester).chartWidth - 5);
      expect(expected.isAfter(newest), isTrue);
      expect(
        expected.difference(newest).inMicroseconds %
            const Duration(days: 1).inMicroseconds,
        0,
        reason: 'a slot start of the interval',
      );
      expect(lines('BTCUSDT').single.time, expected);
    });

    testWidgets('left of the first candle', (tester) async {
      repository.candleCount = 5;
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      final first = painter(tester).candles.first.time;
      final expected = await place(tester, 5);
      expect(expected.isBefore(first), isTrue);
      expect(lines('BTCUSDT').single.time, expected);
      expect(
        painter(tester).verticalLines(tester.getSize(painterFinder)),
        hasLength(1),
      );
    });

    testWidgets('a tap in a sub-pane with the tool places nothing',
        (tester) async {
      state.openSymbol('BTCUSDT');
      await state.setVolume('BTCUSDT', const VolumeConfig(enabled: true));
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await tapKey(tester, const Key('tool-vline'));
      final f = frame(tester);
      await tester.tapAt(
        onScreen(tester, Offset(300, f.layout.subPaneTop(0) + 30)),
      );
      await tester.pumpAndSettle();
      expect(lines('BTCUSDT'), isEmpty);
    });
  });

  group('kept per listing (F3)', () {
    testWidgets('every interval, a restart, never another listing',
        (tester) async {
      const bybit = 'bybit-spot:BTCUSDT';
      await state.addSymbol(bybit);
      final markets = {Market.bybitSpot: FakeRepository()};
      await pumpApp(tester, markets: markets);
      await openChart(tester, 'BTCUSDT');
      final f = frame(tester);
      final moment = await place(tester, f.xOfIndex(290));

      for (final interval in ['15m', '1h', '4h', '1w']) {
        await tester.tap(find.text(interval));
        await tester.pumpAndSettle();
        expect(
          [for (final d in painter(tester).drawings) d],
          contains(VerticalLine(id: 'd1', time: moment)),
          reason: interval,
        );
        expectAtTheirMoments(tester);
      }
      await back(tester);

      // A restart: a new state on the same preferences.
      state = AppState(SettingsStore());
      await state.load();
      await pumpApp(tester, markets: markets);
      expect(lines('BTCUSDT').single.time, moment);

      await openChart(tester, 'ETHUSDT');
      expect(painter(tester).drawings.whereType<VerticalLine>(), isEmpty);
      await back(tester);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('row-$bybit')),
          matching: find.text('BTCUSDT'),
        ),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).drawings.whereType<VerticalLine>(), isEmpty);
    });
  });

  group('following the view (P6)', () {
    testWidgets('a pan, a wheel zoom and a live candle', (tester) async {
      repository.enableLive();
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      await place(tester, frame(tester).xOfIndex(280));
      expectAtTheirMoments(tester);
      final before = painter(tester)
          .verticalLines(
            tester.getSize(painterFinder),
          )
          .single
          .x;

      await tester.dragFrom(
        onScreen(tester, Offset(100, frame(tester).layout.priceTop + 20)),
        const Offset(120, 0),
      );
      await tester.pumpAndSettle();
      final after = painter(tester).verticalLines(
        tester.getSize(painterFinder),
      );
      expect(after.single.x, isNot(before));
      expectAtTheirMoments(tester);

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(painterFinder)),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
      await tester.pumpAndSettle();
      expectAtTheirMoments(tester);

      final count = painter(tester).candles.length;
      repository.pushCandle(FakeRepository.candleAt(count));
      await tester.pumpAndSettle();
      expect(painter(tester).candles, hasLength(count + 1));
      expectAtTheirMoments(tester);
    });
  });

  group('texts and the narrow row (F7, F8)', () {
    testWidgets('the tooltip in both languages (F7)', (tester) async {
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      expect(find.byTooltip(zh.toolVerticalLine), findsOneWidget);
      await back(tester);
      await state.setLanguage(AppLanguage.en);
      await tester.pumpAndSettle();
      await openChart(tester, 'BTCUSDT');
      expect(find.byTooltip(en.toolVerticalLine), findsOneWidget);
    });

    testWidgets('the drawing row fits a 360 px screen (F8)', (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');

      Future<void> selectAndCheck(Drawing drawing, Offset at) async {
        await state.addDrawing('BTCUSDT', drawing);
        await tester.pumpAndSettle();
        await tester.tapAt(onScreen(tester, at));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('drawing-delete')), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const Key('drawing-delete'))).right,
          lessThanOrEqualTo(360),
        );
        expect(tester.takeException(), isNull);
      }

      var f = frame(tester);
      final price = f.priceAt(f.layout.priceTop + f.layout.priceHeight / 2);
      await selectAndCheck(
        HorizontalLine(price: price),
        Offset(f.chartWidth / 2, f.yOf(price)),
      );
      expect(find.byKey(const Key('drawing-alert')), findsOneWidget);

      f = frame(tester);
      final at = ChartPoint(
        painter(tester).candles[290].time,
        f.priceAt(f.layout.priceTop + 30),
      );
      await selectAndCheck(
        TextNote(at: at, text: 'n'),
        Offset(f.xOfTime(at.time), f.yOf(at.price)),
      );
      expect(find.byKey(const Key('drawing-edit')), findsOneWidget);
    });
  });

  group('editing (F4, F5, F6)', () {
    /// Opens BTCUSDT with the volume pane and one vertical line at candle
    /// [index]; returns the line's x.
    Future<double> openWithLine(WidgetTester tester, int index) async {
      state.openSymbol('BTCUSDT');
      await state.setVolume('BTCUSDT', const VolumeConfig(enabled: true));
      await pumpApp(tester);
      await openChart(tester, 'BTCUSDT');
      final time = painter(tester).candles[index].time;
      await state.addDrawing('BTCUSDT', VerticalLine(time: time));
      await tester.pumpAndSettle();
      return frame(tester).xOfTime(time);
    }

    double subY(WidgetTester tester) => frame(tester).layout.subPaneTop(0) + 30;
    double priceY(WidgetTester tester) => frame(tester).layout.priceTop + 40;

    testWidgets('a tap selects it in the price pane and in a sub-pane (F4)',
        (tester) async {
      final x = await openWithLine(tester, 280);
      for (final y in [priceY(tester), subY(tester)]) {
        await tester.tapAt(onScreen(tester, Offset(x + 6, y)));
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, 'd1', reason: 'y $y');
        expect(find.byKey(const Key('drawing-style')), findsOneWidget);
        expect(find.byKey(const Key('drawing-delete')), findsOneWidget);
        expect(find.byKey(const Key('drawing-alert')), findsNothing);
        expect(find.byKey(const Key('drawing-edit')), findsNothing);
        // A tap away clears the selection.
        await tester.tapAt(onScreen(tester, Offset(x - 200, priceY(tester))));
        await tester.pumpAndSettle();
        expect(painter(tester).selectedDrawingId, isNull);
      }
    });

    testWidgets('a drag moves it by whole slots in every pane (F5)',
        (tester) async {
      final x = await openWithLine(tester, 280);
      final candles = painter(tester).candles;
      final width = frame(tester).candleWidth;

      Future<void> dragLine(double y, double dx) async {
        final lineX = frame(tester).xOfTime(lines('BTCUSDT').single.time);
        await tester.tapAt(onScreen(tester, Offset(lineX, y)));
        await tester.pumpAndSettle();
        final offset = painter(tester).offset;
        await tester.dragFrom(
            onScreen(tester, Offset(lineX, y)), Offset(dx, 0));
        await tester.pumpAndSettle();
        expect(painter(tester).offset, offset, reason: 'no pan');
        expect(painter(tester).selected, isNull, reason: 'no crosshair');
      }

      await dragLine(priceY(tester), width * 3.4);
      expect(lines('BTCUSDT').single.time, candles[283].time);
      // 4.4 slots (past the drag slop): from slot 283 into slot 278.
      await dragLine(subY(tester), -width * 4.4);
      expect(lines('BTCUSDT').single.time, candles[278].time);
      // Past the newest candle (299): from slot 278 into slot 300, an
      // extrapolated slot start.
      await dragLine(priceY(tester), width * 22.4);
      expect(
        lines('BTCUSDT').single.time,
        candles.last.time.add(const Duration(days: 1)),
      );
      expect(x, isNot(frame(tester).xOfTime(lines('BTCUSDT').single.time)));
    });

    testWidgets('sub-pane gestures away from a line stay as before (F5)',
        (tester) async {
      final x = await openWithLine(tester, 280);
      final offset = painter(tester).offset;
      await tester.dragFrom(
        onScreen(tester, Offset(x - 200, subY(tester))),
        const Offset(150, 0),
      );
      await tester.pumpAndSettle();
      expect(painter(tester).offset, isNot(offset), reason: 'a pan');
      expect(lines('BTCUSDT').single.time, painter(tester).candles[280].time);

      final gesture = await tester.startGesture(
        onScreen(tester, Offset(x - 120, subY(tester))),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(painter(tester).selected, isNotNull, reason: 'the crosshair');
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('style, the remembered style and delete (F6)', (tester) async {
      final x = await openWithLine(tester, 280);
      await tester.tapAt(onScreen(tester, Offset(x, priceY(tester))));
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('drawing-style'));
      for (var i = 0; i < lineWidths.length; i++) {
        expect(find.byKey(Key('style-size-$i')), findsOneWidget);
      }
      await tapKey(tester, const Key('style-color-2'));
      await tapKey(tester, const Key('style-size-3'));
      final chosen = DrawingStyle(color: drawingColors[2], size: 3);
      expect(lines('BTCUSDT').single.style, chosen);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // The next vertical line starts with that style.
      await place(tester, frame(tester).xOfIndex(270));
      expect(lines('BTCUSDT').map((l) => l.style), [chosen, chosen]);

      // Delete the first for good.
      await tester.tapAt(onScreen(tester, Offset(x, priceY(tester))));
      await tester.pumpAndSettle();
      await tapKey(tester, const Key('drawing-delete'));
      expect(lines('BTCUSDT').map((l) => l.id), ['d2']);
      state = AppState(SettingsStore());
      await state.load();
      expect(lines('BTCUSDT').map((l) => l.id), ['d2']);
    });
  });
}
