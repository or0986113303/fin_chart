import '../models/candle.dart';

/// 行情資料取得失敗。
class MarketDataException implements Exception {
  const MarketDataException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 行情資料來源介面。更換或新增市場時實作此介面即可。
abstract class MarketRepository {
  /// 取得 [symbol] 在 [interval]（例如 `1h`、`1d`）週期的 K 線，由舊到新排序。
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  });

  /// 取得所有可交易商品的最新價格（商品代碼 → 價格）。
  Future<Map<String, double>> fetchPrices();
}
