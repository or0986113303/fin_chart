/// The open price of one symbol for one UTC day. Pure; no Flutter.
final class DayOpen {
  const DayOpen({required this.open, required this.start});

  /// Open price of the day; positive.
  final double open;

  /// 00:00 UTC of the day.
  final DateTime start;

  /// Whether this is the open of the UTC day that contains [now].
  bool isFor(DateTime now) {
    final utc = now.toUtc();
    final day = start.toUtc();
    return utc.year == day.year && utc.month == day.month && utc.day == day.day;
  }

  @override
  bool operator ==(Object other) =>
      other is DayOpen && other.open == open && other.start == start;

  @override
  int get hashCode => Object.hash(open, start);

  @override
  String toString() => 'DayOpen($open @ ${start.toIso8601String()})';
}

/// The change of [price] against [open] in percent, or null when either is
/// missing or the open is not positive.
double? dayChangePercent(double? price, DayOpen? open) {
  if (price == null || open == null || open.open <= 0) {
    return null;
  }
  return (price / open.open - 1) * 100;
}
