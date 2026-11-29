/// The repositories of the offered markets (018 research D2).
library;

import '../models/candle.dart';
import '../models/day_open.dart';
import '../models/listing.dart';
import 'market_repository.dart';

/// One [MarketRepository] per offered market; a new market is a repository
/// plus a [Market] value, without changing screens.
class MarketHub {
  MarketHub(Map<Market, MarketRepository> repositories)
      : _repositories = Map.unmodifiable(repositories);

  final Map<Market, MarketRepository> _repositories;

  /// The repository of [market], or null when it is not offered (tests).
  MarketRepository? repositoryFor(Market market) => _repositories[market];

  /// The repository of [market]; an [UnavailableMarketRepository] when it is
  /// not offered, so a listing of such a market fails like an unreachable
  /// source instead of reading another market's data.
  MarketRepository repositoryOf(Market market) =>
      _repositories[market] ?? const UnavailableMarketRepository();

  /// The offered markets in [Market] order.
  List<Market> get markets => [
        for (final m in Market.values)
          if (_repositories.containsKey(m)) m,
      ];
}

/// The repository of a market the app does not offer: every fetch fails as a
/// network error, the live streams are empty.
class UnavailableMarketRepository implements MarketRepository {
  const UnavailableMarketRepository();

  static const MarketDataException _error =
      MarketDataException.network('market not offered');

  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) =>
      Future.error(_error);

  @override
  Future<Map<String, double>> fetchPrices() => Future.error(_error);

  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) =>
      Future.error(_error);

  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(
    String symbol,
    String interval,
  ) =>
      const Stream.empty();

  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) =>
      const Stream.empty();
}
