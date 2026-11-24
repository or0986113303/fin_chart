import 'dart:math' as math;

import '../models/candle.dart';
import '../models/remembered_view.dart';

/// The visible part of the candles: [visible] candles wide, ending [offset]
/// candles left of the newest one. A negative [offset] leaves an empty area of
/// `-offset` candles to the right of the newest candle. Pure; no Flutter.
class ChartViewport {
  const ChartViewport({this.visible = 120, this.offset = 0});

  /// The fewest candles in view.
  static const double minVisible = 10;

  final double visible;
  final double offset;

  /// The lowest offset for [visible] candles in view: an empty area of at
  /// most half of the chart width to the right of the newest candle.
  static double minOffset(double visible) => -visible / 2;

  /// The highest offset for [count] candles.
  static double maxOffset(int count) => math.max(0, count - minVisible);

  /// This view with [visible] and [offset] clamped for [count] candles.
  ChartViewport clamp(int count) {
    final v = visible
        .clamp(minVisible, math.max(minVisible, count.toDouble()))
        .toDouble();
    final o = offset.clamp(minOffset(v), maxOffset(count)).toDouble();
    return ChartViewport(visible: v, offset: o);
  }

  /// Moved by [dxInCandles] (positive = towards older candles), clamped.
  ChartViewport pan(double dxInCandles, int count) =>
      ChartViewport(visible: visible, offset: offset + dxInCandles)
          .clamp(count);

  /// With [visible] candles in view, clamped.
  ChartViewport zoom(double visible, int count) =>
      ChartViewport(visible: visible, offset: offset).clamp(count);

  /// The view and crosshair index after the candle list changed from
  /// [oldCandles] to [newCandles] without a reset.
  ///
  /// Anchored by the old newest candle's start time: an aligned view
  /// (offset ≤ 0) keeps its offset, so it stays with the newest candle; a
  /// scrolled-back view moves by the candles added after the anchor, so the
  /// same candles stay in view; the crosshair stays on its candle. A new list
  /// without the anchor resets the view.
  ({ChartViewport view, int? selected}) follow(
    List<Candle> oldCandles,
    List<Candle> newCandles,
    int? selected,
  ) {
    final newCount = newCandles.length;
    final j = oldCandles.isEmpty
        ? -1
        : _lastIndexOfTime(newCandles, oldCandles.last.time);
    if (j < 0) {
      return (
        view: ChartViewport(visible: visible).clamp(newCount),
        selected: null,
      );
    }
    final shift = newCount - 1 - j;
    final o = offset <= 0 ? offset : offset + shift;
    int? s;
    if (selected != null) {
      final moved = selected + (j - (oldCandles.length - 1));
      s = moved >= 0 && moved < newCount ? moved : null;
    }
    return (
      view: ChartViewport(visible: visible, offset: o).clamp(newCount),
      selected: s,
    );
  }

  /// This view as a [RememberedView] for [candles] (data-model.md
  /// "Conversions").
  ///
  /// A view whose last candle at least partly in view is the newest one is
  /// "at the newest candle"; a negative offset becomes the empty area on the right.
  RememberedView remember(List<Candle> candles) {
    final count = candles.length;
    if (offset <= 0 || count == 0) {
      return RememberedView(
        visible: visible,
        rightGap: math.max(0.0, -offset),
      );
    }
    // The last candle at least partly in view, as the price legend shows it.
    final last = (count - 1 - offset.floor()).clamp(0, count - 1);
    if (last == count - 1) {
      return RememberedView(visible: visible);
    }
    return RememberedView(visible: visible, lastTime: candles[last].time);
  }

  /// The view for [candles] that [view] describes, clamped; the default view
  /// when [view] is null.
  ///
  /// A view at the newest candle ends at the newest candle of [candles]; a
  /// scrolled-back one ends at the last candle starting at or before its
  /// time, or at the oldest candle when every candle is later.
  static ChartViewport restore(RememberedView? view, List<Candle> candles) {
    final count = candles.length;
    if (view == null) {
      return const ChartViewport().clamp(count);
    }
    final time = view.lastTime;
    if (time == null || count == 0) {
      return ChartViewport(visible: view.visible, offset: -view.rightGap)
          .clamp(count);
    }
    var last = count - 1;
    while (last > 0 && candles[last].time.isAfter(time)) {
      last--;
    }
    return ChartViewport(
      visible: view.visible,
      offset: (count - 1 - last).toDouble(),
    ).clamp(count);
  }

  /// The candle index under [dx] (from the left of the chart area,
  /// [chartWidth] wide), or `null` when there is none: in the empty area to
  /// the right of the newest candle. Left of the oldest candle it is 0.
  int? indexAt(double dx, double chartWidth, int count) {
    if (count == 0) {
      return null;
    }
    final candleWidth = chartWidth / visible;
    final end = count - offset;
    final index = (end - (chartWidth - dx) / candleWidth).floor();
    if (index >= count) {
      return null;
    }
    return math.max(0, index);
  }

  /// Index of the candle starting at [time], searched from the newest end.
  static int _lastIndexOfTime(List<Candle> candles, DateTime time) {
    for (var i = candles.length - 1; i >= 0; i--) {
      final t = candles[i].time;
      if (t == time) {
        return i;
      }
      if (t.isBefore(time)) {
        return -1;
      }
    }
    return -1;
  }
}
