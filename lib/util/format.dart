/// Formats a price with the number of decimals chosen by its magnitude.
String formatPrice(double value) {
  final abs = value.abs();
  if (abs >= 100) {
    return value.toStringAsFixed(2);
  }
  if (abs >= 1) {
    return value.toStringAsFixed(4);
  }
  return value.toStringAsFixed(6);
}

/// [value] rounded to the decimals [formatPrice] shows for it (research.md
/// D11), so a stored price agrees with its axis label.
double snapPrice(double value) => double.parse(formatPrice(value));

/// Compact volume text: up to two decimals below 1000, then K / M / B.
String formatVolume(double value) {
  final abs = value.abs();
  if (abs >= 1e9) {
    return '${(value / 1e9).toStringAsFixed(2)}B';
  }
  if (abs >= 1e6) {
    return '${(value / 1e6).toStringAsFixed(2)}M';
  }
  if (abs >= 1e3) {
    return '${(value / 1e3).toStringAsFixed(2)}K';
  }
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// [formatVolume] with an explicit `+` for positive values, for deltas.
String formatSignedVolume(double value) =>
    value > 0 ? '+${formatVolume(value)}' : formatVolume(value);

/// A change in percent with two decimals and its sign: `+2.35%`, `-1.20%`;
/// a value that rounds to zero is `0.00%`.
String formatPercent(double value) {
  final sign = percentSign(value);
  final digits = value.abs().toStringAsFixed(2);
  return switch (sign) {
    1 => '+$digits%',
    -1 => '-$digits%',
    _ => '0.00%',
  };
}

/// The sign (1, -1 or 0) of [value] rounded to two decimals, so a colour
/// chosen by it always agrees with [formatPercent].
int percentSign(double value) {
  final rounded = double.parse(value.abs().toStringAsFixed(2));
  if (rounded == 0) {
    return 0;
  }
  return value > 0 ? 1 : -1;
}

/// A Fibonacci ratio in its shortest form: `0`, `0.236`, `1`, `4.618`.
String formatRatio(double ratio) => ratio == ratio.truncateToDouble()
    ? ratio.toInt().toString()
    : ratio.toString();

String _two(int v) => v.toString().padLeft(2, '0');

/// The UTC date of [time] as `yyyy-MM-dd` (daily on-chain values are UTC
/// days, whatever the device zone).
String formatUtcDate(DateTime time) {
  final t = time.toUtc();
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}

/// The UTC moment of [time] as `yyyy-MM-dd HH:mm`, rounded to the nearest
/// minute (moon phase moments in the legend, 023).
String formatUtcMoment(DateTime time) {
  const minute = 60000;
  final ms = time.millisecondsSinceEpoch;
  final t = DateTime.fromMillisecondsSinceEpoch(
    (ms + minute ~/ 2) ~/ minute * minute,
    isUtc: true,
  );
  return '${t.year}-${_two(t.month)}-${_two(t.day)} '
      '${_two(t.hour)}:${_two(t.minute)}';
}

/// Time axis label. Shows only the date when [withTime] is false.
String formatTime(DateTime time, {required bool withTime}) {
  final t = time.toLocal();
  if (withTime) {
    return '${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
  }
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}
