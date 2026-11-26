import 'drawing.dart';

/// How often an alert fires (spec Q3).
enum AlertRepeat {
  /// Fires once, then becomes [AlertState.triggered].
  once,

  /// Fires at every crossing, at most once per [Alert.quietPeriod].
  everyTime;

  /// The stored form.
  String get storageForm => name;

  /// The value of a stored form, or null when [form] is unknown.
  static AlertRepeat? parse(String form) {
    for (final value in values) {
      if (value.storageForm == form) {
        return value;
      }
    }
    return null;
  }
}

/// Whether an alert is watching the price.
enum AlertState {
  waiting,

  /// A "once" alert that fired; it stays so until it is turned on again.
  triggered,
  off;

  /// The stored form.
  String get storageForm => name;

  /// The value of a stored form, or null when [form] is unknown.
  static AlertState? parse(String form) {
    for (final value in values) {
      if (value.storageForm == form) {
        return value;
      }
    }
    return null;
  }
}

/// The side an alert watches the level from.
enum AlertSide {
  /// The price was below the level; it fires when the price reaches it from
  /// below.
  rising,

  /// The price was above the level; it fires when the price reaches it from
  /// above.
  falling;

  /// The stored form.
  String get storageForm => name;

  /// The value of a stored form, or null when [form] is unknown.
  static AlertSide? parse(String form) {
    for (final value in values) {
      if (value.storageForm == form) {
        return value;
      }
    }
    return null;
  }
}

/// The price alert of one drawing (data-model.md "Alert"). Immutable; pure.
final class Alert {
  const Alert({
    required this.repeat,
    this.state = AlertState.waiting,
    this.watching,
    this.lastFired,
  });

  /// A newly turned on alert: waiting, the side not decided yet.
  const Alert.on(this.repeat)
      : state = AlertState.waiting,
        watching = null,
        lastFired = null;

  /// The shortest time between two firings of an "every time" alert.
  static const Duration quietPeriod = Duration(seconds: 60);

  final AlertRepeat repeat;
  final AlertState state;

  /// The side watched; null until the first price off the level.
  final AlertSide? watching;

  /// The last firing (UTC), or null.
  final DateTime? lastFired;

  /// A copy with the given fields replaced; [watching] and [lastFired] take a
  /// function so they can be set to null.
  Alert copyWith({
    AlertRepeat? repeat,
    AlertState? state,
    AlertSide? Function()? watching,
    DateTime? Function()? lastFired,
  }) =>
      Alert(
        repeat: repeat ?? this.repeat,
        state: state ?? this.state,
        watching: watching == null ? this.watching : watching(),
        lastFired: lastFired == null ? this.lastFired : lastFired(),
      );

  /// The stored form (data-model.md "Stored data"); `lastFired` in
  /// milliseconds since the epoch.
  Map<String, Object?> toJson() => {
        'repeat': repeat.storageForm,
        'state': state.storageForm,
        'watching': watching?.storageForm,
        'lastFired': lastFired?.millisecondsSinceEpoch,
      };

  /// The alert stored by [toJson], or null when [json] is unreadable: an
  /// unknown repeat, state or side, or a `lastFired` that is not an integer.
  static Alert? fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return null;
    }
    final repeat = json['repeat'];
    final state = json['state'];
    final watching = json['watching'];
    final lastFired = json['lastFired'];
    if (repeat is! String || state is! String) {
      return null;
    }
    final r = AlertRepeat.parse(repeat);
    final s = AlertState.parse(state);
    final w = watching is String ? AlertSide.parse(watching) : null;
    if (r == null ||
        s == null ||
        (watching != null && w == null) ||
        (lastFired != null && lastFired is! int)) {
      return null;
    }
    return Alert(
      repeat: r,
      state: s,
      watching: w,
      lastFired: lastFired is int
          ? DateTime.fromMillisecondsSinceEpoch(lastFired, isUtc: true)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Alert &&
      other.repeat == repeat &&
      other.state == state &&
      other.watching == watching &&
      other.lastFired == lastFired;

  @override
  int get hashCode => Object.hash(repeat, state, watching, lastFired);

  @override
  String toString() => 'Alert($repeat, $state, watching: $watching, '
      'lastFired: $lastFired)';
}

/// The price level of [drawing]'s alert at [at] (data-model.md "Alert"): a
/// horizontal line's price; along a trend line, continuing after its later
/// point; null before a trend line's earlier point.
double? alertLevel(LineDrawing drawing, DateTime at) {
  switch (drawing) {
    case HorizontalLine(:final price):
      return price;
    case TrendLine(:final a, :final b):
      if (at.isBefore(a.time)) {
        return null;
      }
      final span = b.time.difference(a.time).inMicroseconds;
      final since = at.difference(a.time).inMicroseconds;
      return a.price + (b.price - a.price) * since / span;
  }
}

/// [alert] after the price [price] at [now] against [level] (research.md
/// D6): whether it fired, and the alert to keep.
///
/// Off and triggered alerts never fire. Without a side, the first price off
/// the level decides it. Rising fires at `price >= level`, falling at
/// `price <= level`; "once" then becomes triggered, "every time" watches the
/// other side, ignoring prices within [Alert.quietPeriod] of its last firing.
({bool fired, Alert next}) evaluateAlert(
  Alert alert,
  double level,
  double price,
  DateTime now,
) {
  if (alert.state != AlertState.waiting) {
    return (fired: false, next: alert);
  }
  final watching = alert.watching;
  if (watching == null) {
    if (price == level) {
      return (fired: false, next: alert);
    }
    final side = price < level ? AlertSide.rising : AlertSide.falling;
    return (fired: false, next: alert.copyWith(watching: () => side));
  }
  final reached =
      watching == AlertSide.rising ? price >= level : price <= level;
  if (!reached) {
    return (fired: false, next: alert);
  }
  switch (alert.repeat) {
    case AlertRepeat.once:
      return (
        fired: true,
        next: alert.copyWith(
          state: AlertState.triggered,
          lastFired: () => now,
        ),
      );
    case AlertRepeat.everyTime:
      final last = alert.lastFired;
      if (last != null && now.difference(last) < Alert.quietPeriod) {
        return (fired: false, next: alert);
      }
      final other =
          watching == AlertSide.rising ? AlertSide.falling : AlertSide.rising;
      return (
        fired: true,
        next: alert.copyWith(watching: () => other, lastFired: () => now),
      );
  }
}
