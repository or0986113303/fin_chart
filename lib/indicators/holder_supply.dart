import 'dart:math' as math;

import '../models/candle.dart';
import '../models/holder_supply.dart';

/// The group values of each candle (029 data-model.md "Alignment", research
/// D7), as long as [candles]: up to one-day candles the values of the
/// candle's UTC day, weekly candles those of the newest published day of
/// their seven days (holdings are levels, never summed); null where no day
/// applies or [series] is null. Pure.
List<List<double>?> holderSupplyForCandles(
  List<Candle> candles,
  Duration interval,
  HolderSeries? series,
) {
  if (series == null) {
    return List<List<double>?>.filled(candles.length, null);
  }
  final byDay = {for (final d in series.days) d.day: d.values};
  if (interval == const Duration(days: 7)) {
    return [for (final c in candles) _newestInWeek(_utcDay(c.time), byDay)];
  }
  if (interval > const Duration(days: 1)) {
    return List<List<double>?>.filled(candles.length, null);
  }
  return [for (final c in candles) byDay[_utcDay(c.time)]];
}

DateTime _utcDay(DateTime t) {
  final u = t.toUtc();
  return DateTime.utc(u.year, u.month, u.day);
}

/// The values of the newest day of [byDay] in `[start, start + 7 days)`.
List<double>? _newestInWeek(
  DateTime start,
  Map<DateTime, List<double>> byDay,
) {
  for (var k = 6; k >= 0; k--) {
    // Calendar days, not 24-hour steps: UTC has no daylight saving time.
    final values = byDay[DateTime.utc(start.year, start.month, start.day + k)];
    if (values != null) {
      return values;
    }
  }
  return null;
}

/// Fraction of the value range added above and below by [holderAxisRange],
/// the same as the other sub-panes.
const double holderRangePad = 0.08;

/// The vertical range (lo, hi) of the values of candles [first]..[last]
/// (inclusive) of [values], with [holderRangePad] padding; zero is not
/// included, as the groups move far from it (research D6). Null when none
/// of them has values. Pure.
(double, double)? holderAxisRange(
  List<List<double>?> values,
  int first,
  int last,
) {
  var lo = double.infinity;
  var hi = double.negativeInfinity;
  for (var i = math.max(0, first); i <= last && i < values.length; i++) {
    for (final v in values[i] ?? const <double>[]) {
      lo = math.min(lo, v);
      hi = math.max(hi, v);
    }
  }
  if (lo > hi) {
    return null;
  }
  if (hi - lo < 1e-12) {
    final half = math.max(1.0, hi.abs() * 0.01);
    lo -= half;
    hi += half;
  }
  final pad = (hi - lo) * holderRangePad;
  return (lo - pad, hi + pad);
}
