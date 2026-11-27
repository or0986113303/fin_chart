import 'dart:math' as math;

import '../models/candle.dart';
import '../models/mvrv_day.dart';

/// The MVRV Z-Score of each of [days] (ascending): `(market value − realized
/// value) / σ`, with σ the population standard deviation of the market values
/// of every day up to and including that day (012 research D2), kept with
/// Welford's method so 1e12-sized values stay exact enough over thousands of
/// days. Days where σ is zero (the first day, a constant series) are left
/// out. Keys are the days' UTC midnights. Pure.
Map<DateTime, double> mvrvZScore(List<MvrvDay> days) {
  final out = <DateTime, double>{};
  var n = 0;
  var mean = 0.0;
  var m2 = 0.0;
  for (final day in days) {
    n++;
    final x = day.marketValue;
    final delta = x - mean;
    mean += delta / n;
    m2 += delta * (x - mean);
    final sd = math.sqrt(m2 / n);
    if (sd > 0) {
      out[day.day] = (x - day.realizedValue) / sd;
    }
  }
  return out;
}

/// The Z-Score of [z] for each of [candles] (012 research D6): for an
/// [interval] of one day or less, the value of the candle's UTC day; null
/// where that day has no published value (never estimated, FR-009) and for
/// other intervals. Pure; O(candles).
List<double?> mvrvForCandles(
  List<Candle> candles,
  Duration interval,
  Map<DateTime, double> z,
) {
  if (interval == const Duration(days: 7)) {
    return [for (final c in candles) _latestInWeek(_utcDay(c.time), z)];
  }
  if (interval > const Duration(days: 1)) {
    return List<double?>.filled(candles.length, null);
  }
  return [for (final c in candles) z[_utcDay(c.time)]];
}

/// The value of the latest day of [z] in `[start, start + 7 days)`, or null.
double? _latestInWeek(DateTime start, Map<DateTime, double> z) {
  for (var k = 6; k >= 0; k--) {
    // Calendar days, not 24-hour steps: UTC has no daylight saving time.
    final value = z[DateTime.utc(start.year, start.month, start.day + k)];
    if (value != null) {
      return value;
    }
  }
  return null;
}

/// The latest published day of a Z-Score series and its value.
typedef MvrvLatest = ({DateTime day, double value});

/// The latest key of [z] and its value; null when [z] is empty (FR-011).
/// Pure.
MvrvLatest? mvrvLatest(Map<DateTime, double> z) {
  MvrvLatest? latest;
  for (final MapEntry(:key, :value) in z.entries) {
    if (latest == null || key.isAfter(latest.day)) {
      latest = (day: key, value: value);
    }
  }
  return latest;
}

/// UTC midnight of the day [time] falls on.
DateTime _utcDay(DateTime time) {
  final t = time.toUtc();
  return DateTime.utc(t.year, t.month, t.day);
}

/// Fraction of the value range added above and below by [mvrvAxisRange],
/// the same as the other sub-panes.
const double mvrvRangePad = 0.08;

/// The vertical range of the MVRV sub-pane for the [visible] values, as
/// (lo, hi): the non-null values and zero, with [mvrvRangePad] padding on
/// both sides. Never raised to the upper zone; the zone is drawn only where
/// it falls inside. No values give (-1, 1). Pure.
(double, double) mvrvAxisRange(Iterable<double?> visible) {
  var lo = 0.0;
  var hi = 0.0;
  var any = false;
  for (final v in visible) {
    if (v == null) {
      continue;
    }
    any = true;
    lo = math.min(lo, v);
    hi = math.max(hi, v);
  }
  if (!any) {
    return (-1, 1);
  }
  if (hi - lo < 1e-12) {
    lo -= 1;
    hi += 1;
  }
  final pad = (hi - lo) * mvrvRangePad;
  return (lo - pad, hi + pad);
}
