/// Relative Strength Index with Wilder's smoothing.
///
/// Returns a list the same length as [values]. The first [period] positions
/// are null because [period] price changes are needed for the first average.
/// When there are no gains and no losses the result is the neutral 50.
List<double?> rsi(List<double> values, {int period = 14}) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', 'must be greater than 0');
  }
  final out = List<double?>.filled(values.length, null);
  if (values.length <= period) {
    return out;
  }

  var avgGain = 0.0;
  var avgLoss = 0.0;
  for (var i = 1; i <= period; i++) {
    final change = values[i] - values[i - 1];
    if (change > 0) {
      avgGain += change;
    } else {
      avgLoss -= change;
    }
  }
  avgGain /= period;
  avgLoss /= period;
  out[period] = _rsiFrom(avgGain, avgLoss);

  for (var i = period + 1; i < values.length; i++) {
    final change = values[i] - values[i - 1];
    final gain = change > 0 ? change : 0.0;
    final loss = change < 0 ? -change : 0.0;
    avgGain = (avgGain * (period - 1) + gain) / period;
    avgLoss = (avgLoss * (period - 1) + loss) / period;
    out[i] = _rsiFrom(avgGain, avgLoss);
  }
  return out;
}

double _rsiFrom(double avgGain, double avgLoss) {
  if (avgLoss == 0) {
    return avgGain == 0 ? 50 : 100;
  }
  return 100 - 100 / (1 + avgGain / avgLoss);
}
