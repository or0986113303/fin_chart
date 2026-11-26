import 'dart:math' as math;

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
