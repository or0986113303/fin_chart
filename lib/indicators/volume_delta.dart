/// When the cumulative volume delta starts again from zero.
enum CvdReset {
  /// Accumulate over all loaded candles.
  none,

  /// Start again at every new UTC date.
  daily,

  /// Start again every Monday 00:00 UTC.
  weekly,
}

/// Per-candle volume delta: taker buy volume minus taker sell volume,
/// i.e. `2 * takerBuy - volume`. Positions without taker data are null.
///
/// This is a bar-level approximation built from the exchange's aggregated
/// taker volume, not a tick-by-tick footprint.
List<double?> volumeDelta(
  List<double> volumes,
  List<double?> takerBuyVolumes,
) {
  if (volumes.length != takerBuyVolumes.length) {
    throw ArgumentError('volumes and takerBuyVolumes must have equal length');
  }
  return [
    for (var i = 0; i < volumes.length; i++)
      if (takerBuyVolumes[i] case final buy?) 2 * buy - volumes[i] else null,
  ];
}

/// Cumulative volume delta: the running sum of [deltas] after each candle.
/// With a [reset] other than [CvdReset.none], [times] (same length as
/// [deltas]) decides where a new session starts from zero.
/// Null deltas produce null values and leave the running total unchanged.
List<double?> cumulativeDelta(
  List<double?> deltas, {
  List<DateTime>? times,
  CvdReset reset = CvdReset.none,
}) {
  if (reset != CvdReset.none &&
      (times == null || times.length != deltas.length)) {
    throw ArgumentError('times must match deltas when resetting');
  }
  final out = List<double?>.filled(deltas.length, null);
  var total = 0.0;
  for (var i = 0; i < deltas.length; i++) {
    if (i > 0 &&
        times != null &&
        _sessionStart(times[i], reset) != _sessionStart(times[i - 1], reset)) {
      total = 0;
    }
    final delta = deltas[i];
    if (delta == null) {
      continue;
    }
    total += delta;
    out[i] = total;
  }
  return out;
}

/// Start of the session containing [time], in UTC.
DateTime? _sessionStart(DateTime time, CvdReset reset) {
  final t = time.toUtc();
  final day = DateTime.utc(t.year, t.month, t.day);
  return switch (reset) {
    CvdReset.none => null,
    CvdReset.daily => day,
    CvdReset.weekly => day.subtract(Duration(days: t.weekday - 1)),
  };
}
