/// 依價格大小決定小數位數。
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

String _two(int v) => v.toString().padLeft(2, '0');

/// 時間軸標籤。[withTime] 為 false 時只顯示日期。
String formatTime(DateTime time, {required bool withTime}) {
  final t = time.toLocal();
  if (withTime) {
    return '${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
  }
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}
