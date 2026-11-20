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

String _two(int v) => v.toString().padLeft(2, '0');

/// Time axis label. Shows only the date when [withTime] is false.
String formatTime(DateTime time, {required bool withTime}) {
  final t = time.toLocal();
  if (withTime) {
    return '${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
  }
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}
