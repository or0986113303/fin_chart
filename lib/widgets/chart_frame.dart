import 'dart:math' as math;
import 'dart:ui';

import '../models/candle.dart';
import '../models/drawing.dart';
import 'candle_chart.dart';
import 'chart_viewport.dart';
import 'price_pan.dart';

/// The geometry of the price pane for one layout (research.md D3): price ↔ y
/// and moment ↔ x, shared by painting and gestures so a drawing is hit
/// exactly where it is drawn. Pure; no canvas.
///
/// Positions in time are fractional slot numbers `u`: candle `i` covers
/// `i ≤ u < i + 1`, its start time at `u = i` (the slot's left edge).
class ChartFrame {
  ChartFrame({
    required this.candles,
    this.overlays = const [],
    this.bands = const [],
    required this.viewport,
    required this.size,
    required this.layout,
    this.interval = const Duration(days: 1),
    this.noteSize,
    this.priceRange,
  });

  /// The moved price range (022): when set, [lo] and [hi] are its prices
  /// whatever the candles in view; null fits the range to them.
  final PriceRange? priceRange;

  /// The size of a note's box as the painter lays it out (011 research D4);
  /// null: notes have no box and are hit at their anchor only.
  final Size Function(TextNote note)? noteSize;

  /// The box of [note]: its left edge at the anchor's x and its vertical
  /// centre at the anchor's y, shifted left to end at [chartWidth] when it
  /// would run under the price axis. Zero-sized at the anchor without
  /// [noteSize].
  Rect noteRect(TextNote note) {
    final x = xOfTime(note.at.time);
    final y = yOf(note.at.price);
    final s = noteSize?.call(note) ?? Size.zero;
    final left = x + s.width > chartWidth ? chartWidth - s.width : x;
    return Rect.fromLTWH(left, y - s.height / 2, s.width, s.height);
  }

  final List<Candle> candles;
  final List<ChartOverlay> overlays;
  final List<ChartBand> bands;

  /// Already clamped for [candles].
  final ChartViewport viewport;

  /// The whole chart, axes included.
  final Size size;
  final PaneLayout layout;

  /// The candle length, for moments before the first and after the newest
  /// candle.
  final Duration interval;

  /// Width of the plot area left of the price axis.
  double get chartWidth =>
      math.max(1.0, size.width - CandleChartPainter.priceAxisWidth);

  /// Width of one candle slot.
  double get candleWidth => chartWidth / viewport.visible;

  /// The slot position at the right edge of the plot area.
  double get _end => candles.length - viewport.offset;

  /// The first and last candle at least partly in view; `last < first` when
  /// none is.
  int get first => math.max(0, (_end - viewport.visible).floor());
  int get last => math.min(candles.length - 1, _end.ceil() - 1);

  /// Computed only when needed: never while [priceRange] is set.
  late final (double, double) _range = switch (priceRange) {
    final moved? => (moved.lo, moved.hi),
    null => _priceRange(),
  };

  /// The price range of the price pane: [priceRange] when the user moved it
  /// (022), else fitted to the visible candles, overlay lines and band edges
  /// with 6 % padding. Drawings never change it.
  double get lo => _range.$1;
  double get hi => _range.$2;

  (double, double) _priceRange() {
    final lines = [
      for (final overlay in overlays) overlay.values,
      for (final band in bands) ...[band.upper, band.lower],
    ];
    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (var i = first; i <= last; i++) {
      lo = math.min(lo, candles[i].low);
      hi = math.max(hi, candles[i].high);
      for (final values in lines) {
        final v = i < values.length ? values[i] : null;
        if (v != null) {
          lo = math.min(lo, v);
          hi = math.max(hi, v);
        }
      }
    }
    if (lo > hi) {
      // Nothing in view.
      return (0, 1);
    }
    if (hi - lo < 1e-12) {
      hi = lo + 1;
    }
    final pad = (hi - lo) * 0.06;
    return (lo - pad, hi + pad);
  }

  /// The y of [price] in the price pane.
  double yOf(double price) =>
      layout.priceTop + layout.priceHeight * (1 - (price - lo) / (hi - lo));

  /// The price at [y] in the price pane.
  double priceAt(double y) =>
      lo + (hi - lo) * (1 - (y - layout.priceTop) / layout.priceHeight);

  double _xOfSlot(double u) => chartWidth - (_end - u) * candleWidth;

  double _slotAt(double x) => _end - (chartWidth - x) / candleWidth;

  /// The centre x of candle [index].
  double xOfIndex(int index) => _xOfSlot(index + 0.5);

  /// The x of the moment [time]: a candle's start is its left edge; between
  /// starts it is interpolated, before the first and after the newest candle
  /// extrapolated by [interval].
  double xOfTime(DateTime time) => _xOfSlot(_slotOfTime(time));

  /// The end of candle [index]'s span on the time axis: the next candle's
  /// start, or the newest candle's start plus [interval] (023 research D6).
  DateTime slotEnd(int index) => index + 1 < candles.length
      ? candles[index + 1].time
      : candles[index].time.add(interval);

  /// The moment at [x], the inverse of [xOfTime], to the millisecond.
  DateTime timeAt(double x) => _timeOfSlot(_slotAt(x));

  /// Whether [p] lies in the plot area of the price pane.
  bool inPricePane(Offset p) =>
      p.dx >= 0 &&
      p.dx <= chartWidth &&
      p.dy >= layout.priceTop &&
      p.dy <= layout.priceBottom;

  /// Whether [p] lies in the plot area: every pane, left of the price axis
  /// and above the time axis (026).
  bool inPlot(Offset p) =>
      p.dx >= 0 && p.dx <= chartWidth && p.dy >= 0 && p.dy <= layout.plotHeight;

  /// The start of the candle slot under [x] (026 research D2): a candle's
  /// start, or left of the first and right of the newest candle the slot
  /// start extrapolated by [interval]. UTC.
  DateTime slotStartAt(double x) {
    final count = candles.length;
    if (count == 0) {
      return timeAt(x);
    }
    final i = _slotAt(x).floor();
    if (i < 0) {
      return candles.first.time.toUtc().add(interval * i);
    }
    if (i >= count) {
      return candles.last.time.toUtc().add(interval * (i - (count - 1)));
    }
    return candles[i].time.toUtc();
  }

  static int _us(DateTime t) => t.microsecondsSinceEpoch;

  double _slotOfTime(DateTime time) {
    final count = candles.length;
    final step = interval.inMicroseconds.toDouble();
    if (count == 0) {
      return 0;
    }
    final t = _us(time);
    final firstStart = _us(candles.first.time);
    if (t < firstStart) {
      return (t - firstStart) / step;
    }
    final lastStart = _us(candles.last.time);
    if (t >= lastStart) {
      return count - 1 + (t - lastStart) / step;
    }
    // The last candle starting at or before t; it is not the newest.
    var low = 0;
    var high = count - 1;
    while (high - low > 1) {
      final mid = (low + high) >> 1;
      if (_us(candles[mid].time) <= t) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final start = _us(candles[low].time);
    final next = _us(candles[low + 1].time);
    return low + (t - start) / (next - start);
  }

  DateTime _timeOfSlot(double u) {
    final count = candles.length;
    final step = interval.inMicroseconds.toDouble();
    double us;
    if (count == 0) {
      us = 0;
    } else if (u < 0) {
      us = _us(candles.first.time) + u * step;
    } else if (u >= count - 1) {
      us = _us(candles.last.time) + (u - (count - 1)) * step;
    } else {
      final i = u.floor();
      final start = _us(candles[i].time);
      final next = _us(candles[i + 1].time);
      us = start + (u - i) * (next - start);
    }
    return DateTime.fromMillisecondsSinceEpoch((us / 1000).round(),
        isUtc: true);
  }
}

/// The drawing under [p], the one drawn last first: within [tolerance] of a
/// horizontal line, of a trend line's or Fibonacci retracement's point (`end`
/// 0 or 1) or of its body (`end` null), or on a note's box or anchor (`end`
/// null). A vertical line (026) is hit within [tolerance] of its x anywhere
/// in the plot and before every other kind, as it is painted above them
/// (026 research D5); the other kinds only in the price pane. Null when none
/// is, or [p] is outside the plot.
({String id, int? end})? hitDrawing(
  List<Drawing> drawings,
  Offset p,
  ChartFrame f, {
  double tolerance = 12,
}) {
  if (!f.inPlot(p)) {
    return null;
  }
  for (var k = drawings.length - 1; k >= 0; k--) {
    final drawing = drawings[k];
    if (drawing is VerticalLine &&
        (p.dx - f.xOfTime(drawing.time)).abs() <= tolerance) {
      return (id: drawing.id, end: null);
    }
  }
  if (!f.inPricePane(p)) {
    return null;
  }
  for (var k = drawings.length - 1; k >= 0; k--) {
    final drawing = drawings[k];
    switch (drawing) {
      case VerticalLine():
        // Tested above, in every pane.
        break;
      case HorizontalLine(:final price):
        if ((p.dy - f.yOf(price)).abs() <= tolerance) {
          return (id: drawing.id, end: null);
        }
      case TrendLine(:final a, :final b):
        final pa = Offset(f.xOfTime(a.time), f.yOf(a.price));
        final pb = Offset(f.xOfTime(b.time), f.yOf(b.price));
        if ((p - pa).distance <= tolerance) {
          return (id: drawing.id, end: 0);
        }
        if ((p - pb).distance <= tolerance) {
          return (id: drawing.id, end: 1);
        }
        if (_segmentDistance(p, pa, pb) <= tolerance) {
          return (id: drawing.id, end: null);
        }
      case FibRetracement(:final first, :final second, :final levels):
        // Points first (011 research D3), then the levels within the time
        // span, then the line joining the points.
        final pf = Offset(f.xOfTime(first.time), f.yOf(first.price));
        final ps = Offset(f.xOfTime(second.time), f.yOf(second.price));
        if ((p - pf).distance <= tolerance) {
          return (id: drawing.id, end: 0);
        }
        if ((p - ps).distance <= tolerance) {
          return (id: drawing.id, end: 1);
        }
        final left = math.min(pf.dx, ps.dx);
        final right = math.max(pf.dx, ps.dx);
        if (p.dx >= left && p.dx <= right) {
          for (final level in levels) {
            if ((p.dy - f.yOf(level.price)).abs() <= tolerance) {
              return (id: drawing.id, end: null);
            }
          }
        }
        if (_segmentDistance(p, pf, ps) <= tolerance) {
          return (id: drawing.id, end: null);
        }
      case TextNote(:final at):
        // Inside the box (011 research D4) or near the anchor.
        final anchor = Offset(f.xOfTime(at.time), f.yOf(at.price));
        if (f.noteRect(drawing).inflate(4).contains(p) ||
            (p - anchor).distance <= tolerance) {
          return (id: drawing.id, end: null);
        }
    }
  }
  return null;
}

/// The distance from [p] to the segment [a]–[b].
double _segmentDistance(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (length2 == 0) {
    return (p - a).distance;
  }
  final ap = p - a;
  final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / length2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}
