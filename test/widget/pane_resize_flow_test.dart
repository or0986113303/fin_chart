import 'package:fin_chart/app.dart';
import 'package:fin_chart/data/settings_store.dart';
import 'package:fin_chart/models/drawing.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/models/pane_heights.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:fin_chart/state/app_state.dart';
import 'package:fin_chart/widgets/candle_chart.dart';
import 'package:fin_chart/widgets/chart_frame.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_onchain_repository.dart';
import '../support/fake_repository.dart';

/// Adjustable pane heights in the app (028, contracts/pane-resize.md).
void main() {
  late AppState state;
  late FakeRepository repository;
  late FakeOnChainRepository onChain;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(SettingsStore());
    await state.load();
    repository = FakeRepository()..enableLive();
    onChain = FakeOnChainRepository();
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

  /// The sub-pane shares the chart paints with.
  List<double> subShares(WidgetTester tester) => painter(tester).subShares!;

  /// The price pane's share of the plot height.
  double priceShare(WidgetTester tester) {
    final layout = frame(tester).layout;
    return layout.priceHeight / layout.plotHeight;
  }

  /// Separator [i] at [x] (chart coordinates), on the screen, moved by [dy].
  Offset border(WidgetTester tester, int i, {double x = 150, double dy = 0}) =>
      onScreen(tester, Offset(x, frame(tester).layout.separators[i] + dy));

  /// A 360 px wide phone (SC-001), the app on BTCUSDT with [setup] applied
  /// first.
  Future<void> openChart(
    WidgetTester tester, {
    bool volume = true,
    bool rsi = true,
  }) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    state.openSymbol('BTCUSDT');
    await state.setVolume('BTCUSDT', VolumeConfig(enabled: volume));
    await state.setRsi('BTCUSDT', RsiConfig(enabled: rsi));
    await tester.pumpWidget(
      FinChartApp(state: state, repository: repository, onChain: onChain),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('row-BTCUSDT')),
        matching: find.text('BTCUSDT'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dragBy(WidgetTester tester, Offset from, Offset by) async {
    await tester.dragFrom(from, by);
    await tester.pumpAndSettle();
  }

  group('nothing stored (S1, FR-010)', () {
    testWidgets('the layout from before 028', (tester) async {
      await openChart(tester);
      expect(subShares(tester), [
        closeTo(defaultSubShare(2), 1e-12),
        closeTo(defaultSubShare(2), 1e-12),
      ]);
      expect(priceShare(tester), closeTo(1 - subPaneShare(2), 1e-9));
      expect(state.paneHeights, PaneHeights.empty);
    });

    testWidgets('no sub-pane, no border (B8)', (tester) async {
      await openChart(tester, volume: false, rsi: false);
      expect(frame(tester).layout.separators, isEmpty);
      expect(subShares(tester), isEmpty);
      // A vertical drag in the middle moves prices as before (022).
      final f = frame(tester);
      await dragBy(
        tester,
        onScreen(tester, Offset(150, f.layout.plotHeight / 2)),
        const Offset(0, -60),
      );
      expect(painter(tester).priceRange, isNotNull);
      expect(state.paneHeights, PaneHeights.empty);
    });
  });

  group('dragging a border (B1-B3, L1-L3)', () {
    testWidgets('the price / volume border: only its neighbours (B1, SC-001)',
        (tester) async {
      await openChart(tester);
      final before = frame(tester).layout;
      final plot = before.plotHeight;

      await dragBy(tester, border(tester, 0), const Offset(0, -40));

      final after = frame(tester).layout;
      expect(after.priceHeight, closeTo(before.priceHeight - 40, 1e-6));
      expect(
          after.subPaneHeight(0), closeTo(before.subPaneHeight(0) + 40, 1e-6));
      expect(after.subPaneHeight(1), closeTo(before.subPaneHeight(1), 1e-6));
      // The panes fill the plot (SC-002, L2).
      expect(
        after.priceHeight + after.subPaneHeight(0) + after.subPaneHeight(1),
        closeTo(plot, 1),
      );
      // The shown shares are kept app-wide (B3, S6).
      expect(state.paneHeights.shares[ChartPane.volume],
          closeTo(subShares(tester)[0], 1e-12));
      expect(state.paneHeights.shares[ChartPane.rsi],
          closeTo(subShares(tester)[1], 1e-12));
    });

    testWidgets('the volume / RSI border (B1, L3)', (tester) async {
      await openChart(tester);
      final before = frame(tester).layout;
      await dragBy(tester, border(tester, 1), const Offset(0, 30));
      final after = frame(tester).layout;
      expect(after.priceHeight, closeTo(before.priceHeight, 1e-6));
      expect(
          after.subPaneHeight(0), closeTo(before.subPaneHeight(0) + 30, 1e-6));
      expect(
          after.subPaneHeight(1), closeTo(before.subPaneHeight(1) - 30, 1e-6));
    });

    testWidgets('a border above the price pane (pane order)', (tester) async {
      state.openSymbol('BTCUSDT');
      // Volume above the price pane.
      await state.movePaneBy('BTCUSDT', ChartPane.price, 1);
      await openChart(tester);
      final before = frame(tester).layout;
      expect(before.subPaneTop(0), 0);
      await dragBy(tester, border(tester, 0), const Offset(0, 20));
      final after = frame(tester).layout;
      expect(
          after.subPaneHeight(0), closeTo(before.subPaneHeight(0) + 20, 1e-6));
      expect(after.priceHeight, closeTo(before.priceHeight - 20, 1e-6));
      expect(after.subPaneHeight(1), closeTo(before.subPaneHeight(1), 1e-6));
    });

    testWidgets('a drag stops at the limits (B2, L1)', (tester) async {
      await openChart(tester);
      await dragBy(tester, border(tester, 0), const Offset(0, -1000));
      // The price pane reaches 30 % before volume reaches 50 %.
      expect(priceShare(tester), closeTo(PaneHeights.priceMin, 1e-9));
      expect(subShares(tester)[0], closeTo(0.45, 1e-9));

      await dragBy(tester, border(tester, 0), const Offset(0, 1000));
      expect(subShares(tester)[0], closeTo(PaneHeights.subMin, 1e-9));
      expect(subShares(tester)[1], closeTo(0.25, 1e-9));
      expect(priceShare(tester), closeTo(0.67, 1e-9));
    });
  });

  group('the border zone (FR-003, B5-B7)', () {
    testWidgets('11 px from the border resizes, 13 px does not',
        (tester) async {
      await openChart(tester);
      final shares = subShares(tester);
      final offset = painter(tester).offset;

      // 13 px below: a sideways drag pans as before, no resize.
      await dragBy(tester, border(tester, 0, dy: 13), const Offset(-80, -30));
      expect(subShares(tester), shares);
      expect(painter(tester).offset, isNot(offset));

      // 11 px below: the same drag resizes and pans nothing (B5).
      final panned = painter(tester).offset;
      await dragBy(tester, border(tester, 0, dy: 11), const Offset(-80, -30));
      expect(subShares(tester)[0],
          closeTo(shares[0] + 30 / frame(tester).layout.plotHeight, 1e-6));
      expect(painter(tester).offset, panned);
    });

    testWidgets('a drag in the zone above the border moves no prices (B5)',
        (tester) async {
      await openChart(tester);
      await dragBy(tester, border(tester, 0, dy: -6), const Offset(0, -40));
      expect(painter(tester).priceRange, isNull);
      expect(state.paneHeights, isNot(PaneHeights.empty));
    });

    testWidgets('a tap and a long press on the zone do nothing else (B5, B6)',
        (tester) async {
      await openChart(tester);
      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();

      await tester.tapAt(border(tester, 0, dy: -4));
      await tester.pumpAndSettle();
      expect(state.drawingsFor('BTCUSDT'), isEmpty, reason: 'nothing placed');
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('tool-hline')))
            .isSelected,
        isTrue,
        reason: 'the tool stays chosen',
      );

      await tester.longPressAt(border(tester, 0, dy: 4));
      await tester.pumpAndSettle();
      expect(painter(tester).selected, isNull, reason: 'no crosshair');
      expect(state.paneHeights, PaneHeights.empty);
    });

    testWidgets('with a selected vertical line the border resizes (B6)',
        (tester) async {
      await openChart(tester);
      final time = painter(tester).candles[280].time;
      await state.addDrawing('BTCUSDT', VerticalLine(time: time));
      await tester.pumpAndSettle();
      final x = frame(tester).xOfTime(time);
      await tester.tapAt(
          onScreen(tester, Offset(x, frame(tester).layout.priceTop + 40)));
      await tester.pumpAndSettle();
      expect(painter(tester).selectedDrawingId, 'd1');

      final shares = subShares(tester);
      await dragBy(tester, border(tester, 0, x: x), const Offset(60, -30));
      expect(subShares(tester)[0], greaterThan(shares[0]));
      final line = state.drawingsFor('BTCUSDT').single as VerticalLine;
      expect(line.time, time, reason: 'the line did not move');
      expect(painter(tester).selectedDrawingId, 'd1');
    });

    testWidgets('a second finger starts no zoom (B4)', (tester) async {
      await openChart(tester);
      final visible = painter(tester).visible;
      final shares = subShares(tester);
      final plot = frame(tester).layout.plotHeight;

      final first = await tester.startGesture(border(tester, 0));
      await first.moveBy(const Offset(0, -20));
      await tester.pump();
      final second =
          await tester.startGesture(onScreen(tester, const Offset(100, 100)));
      await second.moveBy(const Offset(-60, -60));
      await tester.pump();
      await first.moveBy(const Offset(0, -20));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pumpAndSettle();

      expect(painter(tester).visible, visible, reason: 'no zoom');
      expect(subShares(tester)[0], closeTo(shares[0] + 40 / plot, 1e-6));
    });

    testWidgets('the pressed border is highlighted (B11)', (tester) async {
      await openChart(tester);
      expect(painter(tester).activeBorder, isNull);
      final gesture = await tester.startGesture(border(tester, 1));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      expect(painter(tester).activeBorder, 1);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(painter(tester).activeBorder, isNull);
    });

    testWidgets('a mouse over a border shows the resize cursor (B10)',
        (tester) async {
      await openChart(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: border(tester, 0, dy: 60));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(border(tester, 0, dy: 3));
      await tester.pump();
      // A test mouse is device 1 whatever its pointer number.
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.resizeRow,
      );
      await mouse.moveTo(border(tester, 0, dy: 60));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
    });

    testWidgets('a retry legend below a border keeps its taps (B12)',
        (tester) async {
      onChain.daysError = StateError('offline');
      state.openSymbol('BTCUSDT');
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await openChart(tester, volume: false, rsi: false);
      final retry = find.byKey(const Key('mvrv-retry'));
      expect(retry, findsOneWidget);
      final retryAt = tester.getCenter(retry);
      final borderY = border(tester, 0).dy;
      expect(retryAt.dy - borderY, inExclusiveRange(0, PaneLayout.borderZone),
          reason: 'the legend sits in the lower half of the zone');

      final requests = onChain.dayRequests('btc');
      await tester.tapAt(retryAt);
      await tester.pumpAndSettle();
      expect(onChain.dayRequests('btc'), requests + 1, reason: 'retried');

      await dragBy(tester, retryAt, const Offset(0, -30));
      expect(state.paneHeights, PaneHeights.empty, reason: 'no resize below');

      await dragBy(tester, border(tester, 0, dy: -6), const Offset(0, -30));
      expect(state.paneHeights, isNot(PaneHeights.empty), reason: 'above');
    });
  });

  group('other gestures leave the heights (FR-006, S5)', () {
    testWidgets(
        'pan, zoom, price move, live candle, interval, crosshair, '
        'drawings', (tester) async {
      await openChart(tester);
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      final shares = subShares(tester);
      final heights = state.paneHeights;
      void unchanged(String reason) {
        expect(subShares(tester), shares, reason: reason);
        expect(state.paneHeights, heights, reason: reason);
      }

      final f = frame(tester);
      final priceMiddle = onScreen(
        tester,
        Offset(f.chartWidth / 2, f.layout.priceTop + f.layout.priceHeight / 2),
      );
      await dragBy(tester, priceMiddle, const Offset(-80, 0));
      unchanged('pan');
      tester.binding.handlePointerEvent(PointerScrollEvent(
        position: priceMiddle,
        scrollDelta: const Offset(0, 20),
      ));
      await tester.pumpAndSettle();
      unchanged('wheel zoom');
      await dragBy(tester, priceMiddle, const Offset(0, 60));
      expect(painter(tester).priceRange, isNotNull);
      unchanged('price move');
      repository.pushCandle(FakeRepository.candleAt(299, close: 400));
      await tester.pumpAndSettle();
      unchanged('live candle');
      await tester.longPressAt(priceMiddle);
      await tester.pumpAndSettle();
      unchanged('crosshair');

      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      await tester.tapAt(priceMiddle);
      await tester.pumpAndSettle();
      expect(state.drawingsFor('BTCUSDT'), hasLength(1));
      unchanged('drawing placed');
      final line = state.drawingsFor('BTCUSDT').single as HorizontalLine;
      final y = frame(tester).yOf(line.price);
      await tester.tapAt(onScreen(tester, Offset(100, y)));
      await tester.pumpAndSettle();
      await dragBy(
          tester, onScreen(tester, Offset(100, y)), const Offset(0, 30));
      expect(
        (state.drawingsFor('BTCUSDT').single as HorizontalLine).price,
        isNot(line.price),
      );
      unchanged('drawing moved');

      await tester.tap(find.widgetWithText(ChoiceChip, '1h'));
      await tester.pumpAndSettle();
      unchanged('interval switch');
    });
  });

  group('kept for the whole app (US2)', () {
    const bybit = 'bybit-spot:BTCUSDT';

    Future<void> pumpApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(FinChartApp(
        state: state,
        repository: repository,
        onChain: onChain,
        markets: {Market.bybitSpot: FakeRepository()},
      ));
      await tester.pumpAndSettle();
    }

    Future<void> openRow(WidgetTester tester, String key) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('row-$key')),
          matching: find.text(key.split(':').last),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> back(WidgetTester tester) async {
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }

    Future<void> show(
      String key, {
      bool volume = false,
      bool rsi = false,
      bool macd = false,
    }) async {
      state.openSymbol(key);
      await state.setVolume(key, VolumeConfig(enabled: volume));
      await state.setRsi(key, RsiConfig(enabled: rsi));
      await state.setMacd(key, MacdConfig(enabled: macd));
    }

    testWidgets(
        'each kind keeps its share on other symbols and markets '
        '(P1, S2)', (tester) async {
      await state.addSymbol(bybit);
      await show('BTCUSDT', volume: true, rsi: true);
      await show('ETHUSDT', rsi: true);
      await show(bybit, volume: true, rsi: true, macd: true);
      await pumpApp(tester);

      await openRow(tester, 'BTCUSDT');
      await dragBy(tester, border(tester, 1), const Offset(0, 30));
      final volume = subShares(tester)[0];
      final rsi = subShares(tester)[1];
      expect(rsi, lessThan(defaultSubShare(2)));
      await back(tester);

      await openRow(tester, 'ETHUSDT');
      expect(subShares(tester), [closeTo(rsi, 1e-12)]);
      await back(tester);

      await openRow(tester, bybit);
      expect(subShares(tester), [
        closeTo(volume, 1e-12),
        closeTo(rsi, 1e-12),
        closeTo(defaultSubShare(3), 1e-12),
      ]);
      expect(priceShare(tester),
          closeTo(1 - volume - rsi - defaultSubShare(3), 1e-9));
    });

    testWidgets('reordering and switching sub-panes keep each kind (S4)',
        (tester) async {
      await show('BTCUSDT', volume: true, rsi: true);
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      final volume = subShares(tester)[0];
      final rsi = subShares(tester)[1];

      // RSI above volume: price, delta, rsi, volume -> rsi first.
      await state.movePaneBy('BTCUSDT', ChartPane.rsi, -2);
      await tester.pumpAndSettle();
      expect(subShares(tester), [closeTo(rsi, 1e-12), closeTo(volume, 1e-12)]);

      await state.setVolume('BTCUSDT', const VolumeConfig());
      await tester.pumpAndSettle();
      expect(subShares(tester), [closeTo(rsi, 1e-12)]);
      await state.setVolume('BTCUSDT', const VolumeConfig(enabled: true));
      await tester.pumpAndSettle();
      expect(subShares(tester), [closeTo(rsi, 1e-12), closeTo(volume, 1e-12)]);
    });

    testWidgets(
        'shares that do not fit are scaled; a drag stores what is '
        'shown (S3, S6, FR-011)', (tester) async {
      final stored = PaneHeights({
        ChartPane.volume: 0.5,
        ChartPane.rsi: 0.5,
        ChartPane.macd: 0.3,
      });
      await state.setPaneHeights(stored);
      await show('BTCUSDT', volume: true, rsi: true, macd: true);
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');

      final shares = subShares(tester);
      expect(shares.fold(0.0, (a, b) => a + b), closeTo(0.70, 1e-9));
      expect(priceShare(tester), closeTo(PaneHeights.priceMin, 1e-9));
      expect(state.paneHeights, stored, reason: 'stored value unchanged');

      await dragBy(tester, border(tester, 1), const Offset(0, 30));
      final shown = subShares(tester);
      expect(
          state.paneHeights.shares[ChartPane.volume], closeTo(shown[0], 1e-12));
      expect(state.paneHeights.shares[ChartPane.rsi], closeTo(shown[1], 1e-12));
      expect(
          state.paneHeights.shares[ChartPane.macd], closeTo(shown[2], 1e-12));
    });

    testWidgets('a new screen height keeps the shares (FR-005)',
        (tester) async {
      await show('BTCUSDT', volume: true, rsi: true);
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      final shares = subShares(tester);

      tester.view.physicalSize = const Size(360, 560);
      await tester.pumpAndSettle();
      expect(subShares(tester), shares);
      final layout = frame(tester).layout;
      expect(layout.subPaneHeight(0) / layout.plotHeight,
          closeTo(shares[0], 1e-9));
    });

    testWidgets('reset this chart and make default leave the heights',
        (tester) async {
      await show('BTCUSDT', volume: true, rsi: true);
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      final heights = state.paneHeights;

      await state.makeDefault('BTCUSDT');
      await state.resetSymbol('BTCUSDT');
      await tester.pumpAndSettle();
      expect(state.paneHeights, heights);
    });

    testWidgets('a restart shows the chosen heights (P2)', (tester) async {
      await show('BTCUSDT', volume: true, rsi: true);
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      final shares = subShares(tester);
      await back(tester);

      // A restart: a new state on the same preferences.
      state = AppState(SettingsStore());
      await state.load();
      await pumpApp(tester);
      await openRow(tester, 'BTCUSDT');
      expect(subShares(tester), [
        closeTo(shares[0], 1e-12),
        closeTo(shares[1], 1e-12),
      ]);
    });
  });

  group('double tap to reset (US3, B9)', () {
    /// A tap at [at] (screen) lifting at [time], with a pointer of its own.
    Future<void> tapAt(WidgetTester tester, Offset at, Duration time) async {
      final gesture = await tester.createGesture();
      await gesture.down(at, timeStamp: time);
      await gesture.up(timeStamp: time + const Duration(milliseconds: 40));
      await tester.pump();
    }

    /// Opens the chart and resizes the panes; returns the resized shares.
    Future<List<double>> resized(WidgetTester tester) async {
      await openChart(tester);
      await dragBy(tester, border(tester, 0), const Offset(0, -40));
      expect(state.paneHeights, isNot(PaneHeights.empty));
      return subShares(tester);
    }

    testWidgets('two taps on borders within 300 ms reset every chart',
        (tester) async {
      await resized(tester);
      await tapAt(tester, border(tester, 0), const Duration(seconds: 10));
      await tapAt(
        tester,
        border(tester, 0, dy: 4),
        const Duration(seconds: 10, milliseconds: 250),
      );
      await tester.pumpAndSettle();
      expect(state.paneHeights, PaneHeights.empty);
      expect(subShares(tester), [
        closeTo(defaultSubShare(2), 1e-12),
        closeTo(defaultSubShare(2), 1e-12),
      ]);
    });

    testWidgets('taps 400 ms apart do not reset', (tester) async {
      final shares = await resized(tester);
      await tapAt(tester, border(tester, 0), const Duration(seconds: 10));
      await tapAt(
        tester,
        border(tester, 0),
        const Duration(seconds: 10, milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(subShares(tester), shares);
      expect(state.paneHeights, isNot(PaneHeights.empty));
    });

    testWidgets('taps 150 px apart do not reset', (tester) async {
      final shares = await resized(tester);
      await tapAt(
          tester, border(tester, 0, x: 20), const Duration(seconds: 10));
      await tapAt(
        tester,
        border(tester, 0, x: 170),
        const Duration(seconds: 10, milliseconds: 100),
      );
      await tester.pumpAndSettle();
      expect(subShares(tester), shares);
    });

    testWidgets('a drag between the taps breaks the pair', (tester) async {
      await resized(tester);
      await tapAt(tester, border(tester, 0), const Duration(seconds: 10));
      final drag = await tester.createGesture();
      await drag.down(border(tester, 0),
          timeStamp: const Duration(seconds: 10, milliseconds: 60));
      await drag.moveBy(const Offset(0, -30),
          timeStamp: const Duration(seconds: 10, milliseconds: 80));
      await drag.up(timeStamp: const Duration(seconds: 10, milliseconds: 100));
      await tester.pump();
      final shares = subShares(tester);
      await tapAt(
        tester,
        border(tester, 0),
        const Duration(seconds: 10, milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(subShares(tester), shares);
    });

    testWidgets('a jittering tap changes no height', (tester) async {
      final shares = await resized(tester);
      final gesture = await tester.createGesture();
      await gesture.down(border(tester, 0));
      await gesture.moveBy(const Offset(0, 6));
      await tester.pump();
      expect(subShares(tester), shares);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(subShares(tester), shares);
    });

    testWidgets('a single tap outside the zones is not delayed',
        (tester) async {
      await openChart(tester);
      await tester.tap(find.byKey(const Key('tool-hline')));
      await tester.pumpAndSettle();
      final f = frame(tester);
      await tester.tapAt(onScreen(
        tester,
        Offset(f.chartWidth / 2, f.layout.priceTop + f.layout.priceHeight / 2),
      ));
      await tester.pump();
      await tester.pump();
      expect(state.drawingsFor('BTCUSDT'), hasLength(1));
    });

    testWidgets('two taps on a retry legend never reset (B12)', (tester) async {
      onChain.daysError = StateError('offline');
      state.openSymbol('BTCUSDT');
      await state.setMvrv('BTCUSDT', const MvrvConfig(enabled: true));
      await openChart(tester, volume: false, rsi: false);
      await dragBy(tester, border(tester, 0, dy: -6), const Offset(0, -30));
      final heights = state.paneHeights;
      expect(heights, isNot(PaneHeights.empty));

      final retryAt = tester.getCenter(find.byKey(const Key('mvrv-retry')));
      final requests = onChain.dayRequests('btc');
      await tapAt(tester, retryAt, const Duration(seconds: 10));
      await tapAt(
          tester, retryAt, const Duration(seconds: 10, milliseconds: 100));
      await tester.pumpAndSettle();
      expect(onChain.dayRequests('btc'), greaterThan(requests));
      expect(state.paneHeights, heights);
    });
  });
}
