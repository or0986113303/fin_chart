/// App pages addressable by a route name, which on the web is also the URL
/// (after the `#`). Reloading the page restarts the app with the same name,
/// so parsing it rebuilds the page the user was on.
sealed class AppRoute {
  const AppRoute();

  /// Route name / URL path for this page.
  String get location;

  /// Parses a route name. Anything that is not a valid chart route maps to
  /// [HomeRoute]; an unknown chart interval falls back to the default.
  static AppRoute parse(String? name) {
    final uri = Uri.tryParse(name ?? '');
    if (uri == null) {
      return const HomeRoute();
    }
    final segments = [
      for (final s in uri.pathSegments)
        if (s.isNotEmpty) s,
    ];
    if (segments.length == 1 && segments[0] == 'alerts') {
      return const AlertsRoute();
    }
    if (segments.length != 2 || segments[0] != 'chart') {
      return const HomeRoute();
    }
    final symbol = segments[1].toUpperCase();
    if (!_symbolPattern.hasMatch(symbol)) {
      return const HomeRoute();
    }
    final interval = uri.queryParameters['interval'];
    return ChartRoute(
      symbol,
      ChartRoute.intervals.contains(interval)
          ? interval!
          : ChartRoute.defaultInterval,
    );
  }

  static final RegExp _symbolPattern = RegExp(r'^[A-Z0-9]{1,20}$');
}

/// The watchlist (start page).
class HomeRoute extends AppRoute {
  const HomeRoute();

  @override
  String get location => '/';

  @override
  bool operator ==(Object other) => other is HomeRoute;

  @override
  int get hashCode => (HomeRoute).hashCode;

  @override
  String toString() => 'HomeRoute()';
}

/// The chart of one symbol at one interval.
class ChartRoute extends AppRoute {
  const ChartRoute(this.symbol, [this.interval = defaultInterval]);

  /// Intervals offered by the chart screen, in display order.
  static const List<String> intervals = ['15m', '1h', '4h', '1d', '1w'];

  static const String defaultInterval = '1d';

  final String symbol;
  final String interval;

  @override
  String get location =>
      '/chart/${Uri.encodeComponent(symbol)}?interval=$interval';

  @override
  bool operator ==(Object other) =>
      other is ChartRoute &&
      other.symbol == symbol &&
      other.interval == interval;

  @override
  int get hashCode => Object.hash(symbol, interval);

  @override
  String toString() => 'ChartRoute($symbol, $interval)';
}

/// The list of every alert (research.md D10).
class AlertsRoute extends AppRoute {
  const AlertsRoute();

  @override
  String get location => '/alerts';

  @override
  bool operator ==(Object other) => other is AlertsRoute;

  @override
  int get hashCode => (AlertsRoute).hashCode;

  @override
  String toString() => 'AlertsRoute()';
}
