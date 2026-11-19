import 'dart:math' as math;

/// Output of [bollinger]. Every list has the same length as the input series;
/// positions without a full window are null.
class BollingerResult {
  const BollingerResult({
    required this.middle,
    required this.upper,
    required this.lower,
  });

  /// SMA of the window.
  final List<double?> middle;

  /// middle + multiplier * standard deviation.
  final List<double?> upper;

  /// middle - multiplier * standard deviation.
  final List<double?> lower;
}

/// Bollinger Bands using the population standard deviation of each window.
///
/// The first value appears at index `period - 1`.
BollingerResult bollinger(
  List<double> values, {
  int period = 20,
  double multiplier = 2,
}) {
  if (period <= 0) {
    throw ArgumentError.value(period, 'period', 'must be greater than 0');
  }
  if (multiplier <= 0) {
    throw ArgumentError.value(
      multiplier,
      'multiplier',
      'must be greater than 0',
    );
  }

  final n = values.length;
  final middle = List<double?>.filled(n, null);
  final upper = List<double?>.filled(n, null);
  final lower = List<double?>.filled(n, null);
  for (var i = period - 1; i < n; i++) {
    // Two passes per window keep the variance exact for flat series.
    var sum = 0.0;
    for (var j = i - period + 1; j <= i; j++) {
      sum += values[j];
    }
    final mean = sum / period;
    var squares = 0.0;
    for (var j = i - period + 1; j <= i; j++) {
      final d = values[j] - mean;
      squares += d * d;
    }
    final width = multiplier * math.sqrt(squares / period);
    middle[i] = mean;
    upper[i] = mean + width;
    lower[i] = mean - width;
  }
  return BollingerResult(middle: middle, upper: upper, lower: lower);
}
