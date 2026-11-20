import '../models/indicator_config.dart';

/// Simple moving average. Returns a list as long as [values]; positions with
/// fewer than [period] values are null.
List<double?> sma(List<double> values, int period) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', 'must be greater than 0');
  }
  final out = List<double?>.filled(values.length, null);
  var sum = 0.0;
  for (var i = 0; i < values.length; i++) {
    sum += values[i];
    if (i >= period) {
      sum -= values[i - period];
    }
    if (i >= period - 1) {
      out[i] = sum / period;
    }
  }
  return out;
}

/// Exponential moving average. Seeded with the SMA of the first [period]
/// values, smoothing factor 2 / (period + 1).
List<double?> ema(List<double> values, int period) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', 'must be greater than 0');
  }
  final out = List<double?>.filled(values.length, null);
  if (values.length < period) {
    return out;
  }
  var seed = 0.0;
  for (var i = 0; i < period; i++) {
    seed += values[i];
  }
  var prev = seed / period;
  out[period - 1] = prev;
  final k = 2 / (period + 1);
  for (var i = period; i < values.length; i++) {
    prev = values[i] * k + prev * (1 - k);
    out[i] = prev;
  }
  return out;
}

/// Computes the moving average selected by [config].
List<double?> movingAverage(List<double> values, IndicatorConfig config) {
  switch (config.type) {
    case MaType.sma:
      return sma(values, config.period);
    case MaType.ema:
      return ema(values, config.period);
  }
}
