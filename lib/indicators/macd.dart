import 'moving_average.dart';

/// Output of [macd]. Every list has the same length as the input series;
/// positions without enough data are null.
class MacdResult {
  const MacdResult({
    required this.macd,
    required this.signal,
    required this.histogram,
  });

  /// EMA(fast) - EMA(slow).
  final List<double?> macd;

  /// EMA(signal) of the MACD line.
  final List<double?> signal;

  /// MACD - signal.
  final List<double?> histogram;
}

/// Moving Average Convergence Divergence.
///
/// Uses [ema], which seeds each EMA with the SMA of its first window, so the
/// MACD line starts at index `slow - 1` and the signal line at
/// `slow + signal - 2`.
MacdResult macd(
  List<double> values, {
  int fast = 12,
  int slow = 26,
  int signal = 9,
}) {
  if (fast <= 0) {
    throw ArgumentError.value(fast, 'fast', 'must be greater than 0');
  }
  if (signal <= 0) {
    throw ArgumentError.value(signal, 'signal', 'must be greater than 0');
  }
  if (fast >= slow) {
    throw ArgumentError.value(slow, 'slow', 'must be greater than fast');
  }

  final n = values.length;
  final fastEma = ema(values, fast);
  final slowEma = ema(values, slow);
  final macdLine = List<double?>.filled(n, null);
  for (var i = 0; i < n; i++) {
    final f = fastEma[i];
    final s = slowEma[i];
    if (f != null && s != null) {
      macdLine[i] = f - s;
    }
  }

  final signalLine = List<double?>.filled(n, null);
  final histogram = List<double?>.filled(n, null);
  final start = slow - 1;
  if (start < n) {
    // The MACD line is contiguous from `start`, so smooth that tail directly.
    final tail = [for (var i = start; i < n; i++) macdLine[i]!];
    final smoothed = ema(tail, signal);
    for (var j = 0; j < smoothed.length; j++) {
      final sig = smoothed[j];
      if (sig != null) {
        signalLine[start + j] = sig;
        histogram[start + j] = tail[j] - sig;
      }
    }
  }

  return MacdResult(
    macd: macdLine,
    signal: signalLine,
    histogram: histogram,
  );
}
