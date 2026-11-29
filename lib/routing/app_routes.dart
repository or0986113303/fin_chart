import '../models/listing.dart';

/// App pages addressable by a route name, which on the web is also the URL
/// (after the `#`). Reloading the page restarts the app with the same name,
/// so parsing it rebuilds the page the user was on.
sealed class AppRoute {
  const AppRoute();

  /// Route name / URL path for this page.
  String get location;

  /// Parses a route name. Anything that is not a valid chart route maps to
  /// [HomeRoute]; an unknown chart interval falls back to the default.
  ///
  /// Chart routes (018 research D12): `/chart/<SYMBOL>` is Binance spot, as
  /// in earlier versions; `/chart/<market id>/<symbol>` is another market.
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
    if (segments.isEmpty || segments[0] != 'chart') {
      return const HomeRoute();
    }
    final String key;
    if (segments.length == 2) {
      final symbol = segments[1].toUpperCase();
      if (!_symbolPattern.hasMatch(symbol)) {
        return const HomeRoute();
      }
      key = symbol;
    } else if (segments.length == 3) {
      final market = Market.fromId(segments[1]);
      final listing = market == null || market == Market.binanceSpot
          ? null
          : Listing.of(market, segments[2]);
      if (listing == null) {
        return const HomeRoute();
      }
      key = listing.key;
    } else {
      return const HomeRoute();
    }
    final interval = uri.queryParameters['interval'];
    return ChartRoute(
      key,
      ChartRoute.intervals.contains(interval)
          ? interval!
          : ChartRoute.defaultInterval,
    );
  }

  /// The Binance spot symbols an earlier version's chart URL could carry.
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

/// The chart of one listing at one interval.
class ChartRoute extends AppRoute {
  const ChartRoute(this.symbol, [this.interval = defaultInterval]);

  /// Intervals offered by the chart screen, in display order.
  static const List<String> intervals = ['15m', '1h', '4h', '1d', '1w'];

  static const String defaultInterval = '1d';

  /// The listing key (a bare symbol for Binance spot, 018 research D1).
  final String symbol;
  final String interval;

  @override
  String get location {
    final listing = Listing.parse(symbol);
    final path = listing == null || listing.market == Market.binanceSpot
        ? Uri.encodeComponent(symbol)
        : '${listing.market.id}/${Uri.encodeComponent(listing.symbol)}';
    return '/chart/$path?interval=$interval';
  }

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
