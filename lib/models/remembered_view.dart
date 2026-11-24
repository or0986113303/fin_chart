/// A chart: one symbol and one interval, e.g. BTCUSDT and 4h. Identifies a
/// remembered view.
final class ChartKey {
  const ChartKey(this.symbol, this.interval);

  /// Prefix of the SharedPreferences keys of remembered views.
  static const String storagePrefix = 'view.';

  /// Upper case, as in the watchlist.
  final String symbol;
  final String interval;

  /// The SharedPreferences key of this chart's view.
  String get storageKey => '$storagePrefix$symbol.$interval';

  /// The chart of a key written by [storageKey], or null when [key] does not
  /// have the form `view.<symbol>.<interval>` with both parts non-empty. The
  /// interval is the part after the last dot.
  static ChartKey? parseStorageKey(String key) {
    if (!key.startsWith(storagePrefix)) {
      return null;
    }
    final rest = key.substring(storagePrefix.length);
    final dot = rest.lastIndexOf('.');
    if (dot <= 0 || dot == rest.length - 1) {
      return null;
    }
    return ChartKey(rest.substring(0, dot), rest.substring(dot + 1));
  }

  @override
  bool operator ==(Object other) =>
      other is ChartKey && other.symbol == symbol && other.interval == interval;

  @override
  int get hashCode => Object.hash(symbol, interval);

  @override
  String toString() => 'ChartKey($symbol, $interval)';
}

/// The view of one chart: how many candles are shown and where it ends.
///
/// [lastTime] is the start time of the last candle in view, or null when the
/// view is at the newest candle; then [rightGap] is the empty area right of
/// the newest candle, in candles. Pure; no Flutter.
final class RememberedView {
  const RememberedView({
    required this.visible,
    this.lastTime,
    this.rightGap = 0,
  });

  /// The fewest candles in view; equal to `ChartViewport.minVisible`.
  static const double minVisible = 10;

  /// The default view: 120 candles at the newest candle.
  static const RememberedView atNewest = RememberedView(visible: 120);

  static const int _version = 1;

  final double visible;
  final DateTime? lastTime;
  final double rightGap;

  /// Version 1 JSON (data-model.md "RememberedView"); `lastTime` is written
  /// as milliseconds since the epoch, only when set.
  Map<String, Object?> toJson() => {
        'v': _version,
        'visible': visible,
        'rightGap': lastTime == null ? rightGap : 0.0,
        if (lastTime case final time?) 'lastTime': time.millisecondsSinceEpoch,
      };

  /// The view stored by [toJson], or null when [json] is unreadable: another
  /// version, a missing or invalid `visible`, a negative or non-finite
  /// `rightGap`, or a `lastTime` that is not an integer. A `rightGap` next to
  /// a `lastTime` is ignored.
  static RememberedView? fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['v'] != _version) {
      return null;
    }
    final visible = json['visible'];
    final rightGap = json['rightGap'] ?? 0;
    final lastTime = json['lastTime'];
    if (visible is! num ||
        !visible.isFinite ||
        visible < minVisible ||
        rightGap is! num ||
        !rightGap.isFinite ||
        rightGap < 0 ||
        (lastTime != null && lastTime is! int)) {
      return null;
    }
    return RememberedView(
      visible: visible.toDouble(),
      lastTime: lastTime is int
          ? DateTime.fromMillisecondsSinceEpoch(lastTime, isUtc: true)
          : null,
      rightGap: lastTime == null ? rightGap.toDouble() : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RememberedView &&
      other.visible == visible &&
      other.lastTime == lastTime &&
      other.rightGap == rightGap;

  @override
  int get hashCode => Object.hash(visible, lastTime, rightGap);

  @override
  String toString() => 'RememberedView(visible: $visible, lastTime: $lastTime, '
      'rightGap: $rightGap)';
}
