import '../models/candle.dart';
import '../models/day_open.dart';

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

  /// Whether the service rejected the request itself (400, 404, or a 200
  /// whose body says so), as it does for an unknown symbol.
  bool get isRejection =>
      kind == MarketDataErrorKind.status &&
      (statusCode == 200 || statusCode == 400 || statusCode == 404);

  /// Of two errors of one batch, the one that tells why the batch failed: a
  /// failure that is not a rejection (an unreachable service, a 5xx, a rate
  /// limit) wins over a rejection, so an unknown symbol never hides an
  /// outage (018); otherwise the first stays.
  static MarketDataException telling(
    MarketDataException? first,
    MarketDataException next,
  ) =>
      first == null || (first.isRejection && !next.isRejection) ? next : first;
}

/// State of a live connection as seen by a page.
enum LiveStatus {
  /// The first connection attempt is running.
  connecting,

  /// A connection is open.
  live,

  /// The connection was lost; waiting or retrying. The only state shown to
  /// the user (the not-live indication).
  reconnecting,
}

/// Element type of every live stream: an update, a status change, or the
/// notice that a new connection replaced a previous one.
sealed class LiveEvent<T> {
  const LiveEvent();
}

/// One parsed live message.
final class LiveUpdate<T> extends LiveEvent<T> {
  const LiveUpdate(this.value);

  final T value;

  @override
  bool operator ==(Object other) =>
      other is LiveUpdate<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'LiveUpdate($value)';
}

/// The connection status changed; emitted only on a change.
final class LiveStatusChanged<T> extends LiveEvent<T> {
  const LiveStatusChanged(this.status);

  final LiveStatus status;

  @override
  bool operator ==(Object other) =>
      other is LiveStatusChanged<T> && other.status == status;

  @override
  int get hashCode => status.hashCode;

  @override
  String toString() => 'LiveStatusChanged(${status.name})';
}

/// A connection other than the first one of the subscription is open:
/// messages may have been missed, so the receiver catches up.
final class LiveResumed<T> extends LiveEvent<T> {
  const LiveResumed();

  @override
  bool operator ==(Object other) => other is LiveResumed<T>;

  @override
  int get hashCode => (LiveResumed).hashCode;

  @override
  String toString() => 'LiveResumed()';
}

/// A live change of one candle of [symbol] / [interval].
class CandleUpdate {
  const CandleUpdate({
    required this.symbol,
    required this.interval,
    required this.candle,
    required this.closed,
  });

  /// Upper-case symbol, e.g. `BTCUSDT`.
  final String symbol;
  final String interval;
  final Candle candle;

  /// Whether the candle is finished.
  final bool closed;

  @override
  String toString() =>
      'CandleUpdate($symbol $interval ${candle.time.toIso8601String()} '
      'close ${candle.close}${closed ? ' closed' : ''})';
}

/// The latest price of one symbol.
class PriceUpdate {
  const PriceUpdate({required this.symbol, required this.price});

  /// Upper-case symbol, e.g. `BTCUSDT`.
  final String symbol;
  final double price;

  @override
  String toString() => 'PriceUpdate($symbol $price)';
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

  /// Live changes of the candles of [symbol] / [interval].
  ///
  /// Single-subscription; connects when listened to and disconnects when the
  /// subscription is cancelled. Never emits an error. A source without live
  /// data returns `Stream.empty()`.
  Stream<LiveEvent<CandleUpdate>> watchCandles(String symbol, String interval);

  /// Live last prices of [symbols]; same rules as [watchCandles]. An empty
  /// set returns `Stream.empty()`.
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols);

  /// The open of the current UTC day of each of [symbols]; symbols the source
  /// has no data for are left out. An empty set returns `{}` without a
  /// request.
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols);
}
