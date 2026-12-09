import 'dart:math' as math;

/// The US dollar stablecoins of the stablecoin sub-pane (024 data-model.md
/// "Stablecoin"). The declaration order is the stacking and legend order.
enum Stablecoin {
  usdt('usdt', 'USDT', 0xFF4CAF50),
  usdc('usdc', 'USDC', 0xFF2196F3);

  const Stablecoin(this.asset, this.symbol, this.color);

  /// The Coin Metrics asset id.
  final String asset;

  /// Shown as is; not translated.
  final String symbol;

  /// Colour of the coin's bars and legend part (ARGB).
  final int color;

  /// The coin of the Coin Metrics [asset] id (case ignored), or null.
  static Stablecoin? fromAsset(String asset) {
    final lower = asset.toLowerCase();
    for (final coin in values) {
      if (coin.asset == lower) {
        return coin;
      }
    }
    return null;
  }
}

/// One published day of one coin as the source gives it (024 research D1):
/// the coins created that UTC day and the supply at its end.
final class StablecoinSupplyRow {
  const StablecoinSupplyRow({
    required this.day,
    required this.issued,
    required this.supply,
  });

  /// UTC midnight.
  final DateTime day;

  /// Coins created that day (`IssTotNtv`).
  final double issued;

  /// Supply at the end of the day (`SplyCur`).
  final double supply;

  /// Whether [value] can be an amount: finite and not negative.
  static bool isValidValue(double value) => value.isFinite && value >= 0;

  @override
  bool operator ==(Object other) =>
      other is StablecoinSupplyRow &&
      other.day == day &&
      other.issued == issued &&
      other.supply == supply;

  @override
  int get hashCode => Object.hash(day, issued, supply);

  @override
  String toString() =>
      'StablecoinSupplyRow($day, issued: $issued, supply: $supply)';
}

/// The coins created and destroyed of one coin over one day, or summed over
/// several days (024 data-model.md "StablecoinFlow"); one coin is one US
/// dollar.
final class StablecoinFlow {
  const StablecoinFlow({required this.issued, required this.redeemed});

  /// No issuance and no redemption.
  static const StablecoinFlow zero = StablecoinFlow(issued: 0, redeemed: 0);

  /// Coins created, at least 0.
  final double issued;

  /// Coins destroyed, at least 0.
  final double redeemed;

  /// Issued minus redeemed.
  double get net => issued - redeemed;

  /// The flow of two periods together (weekly sums).
  StablecoinFlow operator +(StablecoinFlow other) => StablecoinFlow(
        issued: issued + other.issued,
        redeemed: redeemed + other.redeemed,
      );

  @override
  bool operator ==(Object other) =>
      other is StablecoinFlow &&
      other.issued == issued &&
      other.redeemed == redeemed;

  @override
  int get hashCode => Object.hash(issued, redeemed);

  @override
  String toString() => 'StablecoinFlow(issued: $issued, redeemed: $redeemed)';
}

/// Per coin, the flow of every UTC day that has one, in ascending order.
/// Every coin has an entry (possibly empty); the maps are unmodifiable.
typedef StablecoinSeries = Map<Stablecoin, Map<DateTime, StablecoinFlow>>;

/// The flows of [rows] per coin (024 research D2): for a day whose previous
/// day also has a row, `issued` is the day's creation and `redeemed` is
/// `max(0, issued − (supply − previous supply))`; the first row and a row
/// after a gap give no flow. Pure.
StablecoinSeries stablecoinFlows(
  Map<Stablecoin, List<StablecoinSupplyRow>> rows,
) =>
    Map.unmodifiable({
      for (final coin in Stablecoin.values)
        coin: Map<DateTime, StablecoinFlow>.unmodifiable(
          _flowsOf(rows[coin] ?? const []),
        ),
    });

Map<DateTime, StablecoinFlow> _flowsOf(List<StablecoinSupplyRow> rows) {
  final sorted = [...rows]..sort((a, b) => a.day.compareTo(b.day));
  final out = <DateTime, StablecoinFlow>{};
  for (var i = 1; i < sorted.length; i++) {
    final previous = sorted[i - 1];
    final row = sorted[i];
    if (row.day.difference(previous.day) != const Duration(days: 1)) {
      continue;
    }
    final change = row.supply - previous.supply;
    out[row.day] = StablecoinFlow(
      issued: row.issued,
      redeemed: math.max(0, row.issued - change),
    );
  }
  return out;
}
