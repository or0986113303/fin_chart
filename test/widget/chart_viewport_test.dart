import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/widgets/chart_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

/// Daily candles with indices [from] until [to] (exclusive).
List<Candle> _candles(int from, int to) => [
      for (var i = from; i < to; i++)
        Candle(
          time: DateTime.utc(2024).add(Duration(days: i)),
          open: 1,
          high: 2,
          low: 0,
          close: 1,
          volume: 1,
        ),
    ];

void main() {
  group('ChartViewport.follow', () {
    final old = _candles(0, 100);
    final appended = _candles(0, 101);

    test('an aligned view stays aligned after an append', () {
      const view = ChartViewport(visible: 50, offset: 0);
      final result = view.follow(old, appended, null);
      expect(result.view.offset, 0);
      expect(result.view.visible, 50);
      expect(result.selected, isNull);
    });

    test('a scrolled-back view keeps its candles after an append', () {
      const view = ChartViewport(visible: 50, offset: 30);
      expect(view.follow(old, appended, null).view.offset, 31);
    });

    test('a replaced newest candle moves nothing', () {
      const view = ChartViewport(visible: 50, offset: 30);
      final replaced = [..._candles(0, 99), ..._candles(99, 100)];
      final result = view.follow(old, replaced, 40);
      expect(result.view.offset, 30);
      expect(result.selected, 40);
    });

    test('a catch-up whose list starts later keeps the newest-anchored offset',
        () {
      // 103 candles after a catch-up that fetched a window starting at 5.
      final caughtUp = _candles(5, 108);
      const view = ChartViewport(visible: 50, offset: 30);
      final result = view.follow(old, caughtUp, 60);
      // The old newest (index 99) is now at 94, followed by 8 new candles.
      expect(result.view.offset, 38);
      // The crosshair stays on old index 60, now at 55.
      expect(result.selected, 55);
    });

    test('the crosshair moves with the old newest candle on an append', () {
      const view = ChartViewport(visible: 50, offset: 0);
      expect(view.follow(old, appended, 99).selected, 99);
    });

    test('a crosshair that falls outside the new list is cleared', () {
      const view = ChartViewport(visible: 50, offset: 0);
      final caughtUp = _candles(10, 101);
      expect(view.follow(old, caughtUp, 3).selected, isNull);
    });

    test('a list without the old newest candle resets the view', () {
      const view = ChartViewport(visible: 50, offset: 30);
      final other = _candles(200, 300);
      final result = view.follow(old, other, 10);
      expect(result.view.offset, 0);
      expect(result.view.visible, 50);
      expect(result.selected, isNull);
    });
  });

  group('ChartViewport limits (US1)', () {
    test('clamp keeps visible within the candle count and offset >= 0', () {
      const view = ChartViewport(visible: 500, offset: 1000);
      final clamped = view.clamp(100);
      expect(clamped.visible, 100);
      expect(clamped.offset, ChartViewport.maxOffset(100));
      expect(ChartViewport.maxOffset(100), 90);
      expect(ChartViewport.maxOffset(5), 0);
    });

    test('pan moves by candles and stops at the oldest limit', () {
      const view = ChartViewport(visible: 50, offset: 0);
      expect(view.pan(12, 100).offset, 12);
      expect(view.pan(500, 100).offset, 90);
    });

    test('zoom clamps to at least minVisible candles', () {
      const view = ChartViewport(visible: 50, offset: 0);
      expect(view.zoom(2, 100).visible, ChartViewport.minVisible);
      expect(view.zoom(80, 100).visible, 80);
    });

    test('indexAt maps a position to a candle index', () {
      const view = ChartViewport(visible: 10, offset: 0);
      // 100 px wide, 10 candles of 10 px: the right-most is index 99.
      expect(view.indexAt(95, 100, 100), 99);
      expect(view.indexAt(5, 100, 100), 90);
      const scrolled = ChartViewport(visible: 10, offset: 5);
      expect(scrolled.indexAt(95, 100, 100), 94);
    });
  });

  group('ChartViewport empty area (US4)', () {
    test('the empty area is at most half of the visible candles', () {
      expect(ChartViewport.minOffset(50), -25);
      expect(ChartViewport.minOffset(120), -60);
    });

    test('pan stops at the empty area limit', () {
      const view = ChartViewport(visible: 50, offset: 0);
      expect(view.pan(-10, 300).offset, -10);
      expect(view.pan(-100, 300).offset, -25);
      expect(view.pan(-100, 300).pan(-5, 300).offset, -25);
    });

    test('zooming in keeps the empty area within the new limit', () {
      const view = ChartViewport(visible: 100, offset: -50);
      final zoomed = view.zoom(40, 300);
      expect(zoomed.visible, 40);
      expect(zoomed.offset, -20);
      expect(view.zoom(200, 300).offset, -50, reason: 'zooming out keeps it');
    });

    test('the limit holds with fewer candles than minVisible', () {
      const view = ChartViewport(visible: 10, offset: 0);
      final panned = view.pan(-100, 5);
      expect(panned.visible, ChartViewport.minVisible);
      expect(panned.offset, -5);
    });

    test('indexAt is null in the empty area', () {
      // 100 px, 10 candles of 10 px; 5 empty candles on the right: the
      // newest candle (99) covers 40..50 px.
      const view = ChartViewport(visible: 10, offset: -5);
      expect(view.indexAt(95, 100, 100), isNull);
      expect(view.indexAt(50.1, 100, 100), isNull);
      expect(view.indexAt(49.9, 100, 100), 99);
      expect(view.indexAt(45, 100, 100), 99);
      expect(view.indexAt(5, 100, 100), 95);
    });

    test('follow keeps a negative offset after an append', () {
      const view = ChartViewport(visible: 50, offset: -12);
      final result = view.follow(_candles(0, 100), _candles(0, 101), null);
      expect(result.view.offset, -12);
    });
  });
}
