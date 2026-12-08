/// The calendar periods whose starts the chart marks with date lines (025).
/// All in UTC; weeks start on Monday.
enum DatePeriod { day, week, month, year }

/// The period marked on a chart of [interval]: up to one hour → [DatePeriod.day]
/// (15m, 1h); below one day → [DatePeriod.week] (4h); below one week →
/// [DatePeriod.month] (1d); otherwise [DatePeriod.year] (1w).
DatePeriod datePeriodFor(Duration interval) {
  if (interval <= const Duration(hours: 1)) {
    return DatePeriod.day;
  }
  if (interval < const Duration(days: 1)) {
    return DatePeriod.week;
  }
  if (interval < const Duration(days: 7)) {
    return DatePeriod.month;
  }
  return DatePeriod.year;
}

/// Every UTC start `t` of [period] with `from ≤ t < to`, ascending; empty when
/// [to] is not after [from]. Arguments in local time count by their moment.
List<DateTime> periodStarts(DateTime from, DateTime to, DatePeriod period) {
  if (!to.isAfter(from)) {
    return const [];
  }
  final start = from.toUtc();
  var t = _truncate(start, period);
  if (t.isBefore(start)) {
    t = _next(t, period);
  }
  final starts = <DateTime>[];
  while (t.isBefore(to)) {
    starts.add(t);
    t = _next(t, period);
  }
  return starts;
}

/// The start of the period holding the UTC moment [t].
DateTime _truncate(DateTime t, DatePeriod period) => switch (period) {
      DatePeriod.day => DateTime.utc(t.year, t.month, t.day),
      DatePeriod.week =>
        DateTime.utc(t.year, t.month, t.day - (t.weekday - DateTime.monday)),
      DatePeriod.month => DateTime.utc(t.year, t.month),
      DatePeriod.year => DateTime.utc(t.year),
    };

/// The start following the period start [t], by calendar arithmetic.
DateTime _next(DateTime t, DatePeriod period) => switch (period) {
      DatePeriod.day => DateTime.utc(t.year, t.month, t.day + 1),
      DatePeriod.week => DateTime.utc(t.year, t.month, t.day + 7),
      DatePeriod.month => DateTime.utc(t.year, t.month + 1),
      DatePeriod.year => DateTime.utc(t.year + 1),
    };
