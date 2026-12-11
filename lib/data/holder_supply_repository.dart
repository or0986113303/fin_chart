import '../models/holder_supply.dart';

/// Daily coins held by holder group (029 data-model.md
/// "HolderSupplyRepository"). Errors are `MarketDataException`s; a request
/// refused for its rate limit is `MarketDataException.status(429, ...)`.
abstract interface class HolderSupplyRepository {
  /// The days of [coin] in [form], ascending, from [from] (a UTC day) when
  /// given, else the whole history the source offers. Only forms the coin
  /// supports (`HolderCoin.supports`) are asked for.
  Future<List<HolderDay>> fetchDays(
    HolderCoin coin,
    HolderForm form, {
    DateTime? from,
  });

  /// The number of requests one `fetchDays()` of [coin] in [form] makes,
  /// counted by `HoldersFeed`'s budget (029 research D5).
  int requestCount(HolderCoin coin, HolderForm form);
}
