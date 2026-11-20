import '../models/candle.dart';

/// Fetching market data failed.
class MarketDataException implements Exception {
  const MarketDataException(this.message);

  final String message;

  @override
  String toString() => message;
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
