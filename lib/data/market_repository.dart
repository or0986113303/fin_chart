import '../models/candle.dart';

/// Why fetching market data failed.
enum MarketDataErrorKind {
  /// The server could not be reached.
  network,

  /// The server answered with a status other than 200.
  status,
}

/// Fetching market data failed.
///
/// Carries no user-facing message: screens keep the error and build the text
/// in the current language with `AppStrings.errorText()`.
class MarketDataException implements Exception {
  const MarketDataException.network(this.detail)
      : kind = MarketDataErrorKind.network,
        statusCode = null;

  const MarketDataException.status(int this.statusCode, this.detail)
      : kind = MarketDataErrorKind.status;

  final MarketDataErrorKind kind;

  /// The network library message or the server body, unmodified.
  final String detail;

  /// The HTTP status for [MarketDataErrorKind.status], otherwise null.
  final int? statusCode;

  /// English description for logs and debugging only.
  @override
  String toString() => switch (kind) {
        MarketDataErrorKind.network =>
          'MarketDataException: network error: $detail',
        MarketDataErrorKind.status =>
          'MarketDataException: status $statusCode: $detail',
      };
}

/// Market data source. Implement this interface to replace or add a market.
abstract class MarketRepository {
  /// Fetches the candles of [symbol] for [interval] (e.g. `1h`, `1d`), oldest first.
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  });

  /// Fetches the latest price of every tradable symbol (symbol → price).
  Future<Map<String, double>> fetchPrices();
}
