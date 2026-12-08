import '../models/mvrv_day.dart';
import '../models/stablecoin.dart';

/// On-chain values of crypto assets, from a source other than the market
/// (012 research D5). Screens never call HTTP directly; tests use a fake.
///
/// Errors are thrown as `MarketDataException` (`network` / `status`).
abstract interface class OnChainRepository {
  /// The ids (lower case, e.g. `btc`) of the assets with daily MVRV values.
  Future<Set<String>> fetchMvrvAssets();

  /// Every published day of [asset], in ascending order.
  Future<List<MvrvDay>> fetchMvrvDays(String asset);

  /// The daily issuance and redemption of every [Stablecoin] over the whole
  /// published history (024 research D1–D3).
  Future<StablecoinSeries> fetchStablecoinDays();
}
