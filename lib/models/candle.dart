/// One candle (OHLCV).
class Candle {
  const Candle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    required this.volume,
    this.takerBuyVolume,
  });

  /// Creates a candle from one row of the Binance `/api/v3/klines` response.
  /// Format: [openTime, open, high, low, close, volume, closeTime,
  /// quoteVolume, trades, takerBuyBaseVolume, takerBuyQuoteVolume, ignore]
  factory Candle.fromBinance(List<dynamic> row) {
    double parse(dynamic v) {
      if (v is num) {
        return v.toDouble();
      }
      return double.parse(v as String);
    }

    return Candle(
      time: DateTime.fromMillisecondsSinceEpoch(
        (row[0] as num).toInt(),
        isUtc: true,
      ),
      open: parse(row[1]),
      high: parse(row[2]),
      low: parse(row[3]),
      close: parse(row[4]),
      volume: parse(row[5]),
      takerBuyVolume: row.length > 9 ? parse(row[9]) : null,
    );
  }

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;
  final double volume;

  /// Base-asset volume bought by takers (market buys); null when the data
  /// source does not provide it.
  final double? takerBuyVolume;

  bool get isBull => close >= open;
}
