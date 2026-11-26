/// One published day of an asset's on-chain market value and MVRV ratio
/// (012 data-model.md "MvrvDay"). Pure.
final class MvrvDay {
  const MvrvDay({
    required this.day,
    required this.marketValue,
    required this.mvrv,
  });

  /// UTC midnight of the day.
  final DateTime day;

  /// Market value in USD (price × circulating supply); finite and above 0.
  final double marketValue;

  /// Market value over realized value; finite and above 0.
  final double mvrv;

  /// What the coins were worth when they last moved on chain.
  double get realizedValue => marketValue / mvrv;

  /// Whether both values can be used: finite and above zero.
  static bool isValidValue(double v) => v.isFinite && v > 0;

  @override
  bool operator ==(Object other) =>
      other is MvrvDay &&
      other.day == day &&
      other.marketValue == marketValue &&
      other.mvrv == mvrv;

  @override
  int get hashCode => Object.hash(day, marketValue, mvrv);

  @override
  String toString() => 'MvrvDay($day, $marketValue, $mvrv)';
}

/// Quote currencies removed from the end of a symbol to find its base asset.
const List<String> mvrvQuoteSuffixes = [
  'USDT',
  'USDC',
  'FDUSD',
  'TUSD',
  'BUSD',
  'USDP',
  'DAI',
  'USD',
  'BTC',
  'ETH',
  'BNB',
  'EUR',
  'TRY',
  'BRL',
  'JPY',
  'GBP',
  'AUD',
];

/// The only asset with the upper zone at 7 (spec FR-005): an empirical
/// Bitcoin level with no basis for other assets.
const String mvrvUpperZoneAsset = 'btc';

/// The base asset of [symbol] in lower case, as the on-chain source names
/// it: the symbol without the longest of [mvrvQuoteSuffixes] at its end;
/// null when none matches or nothing is left.
String? baseAssetOf(String symbol) {
  final upper = symbol.toUpperCase();
  String? best;
  for (final suffix in mvrvQuoteSuffixes) {
    if (upper.length > suffix.length &&
        upper.endsWith(suffix) &&
        (best == null || suffix.length > best.length)) {
      best = suffix;
    }
  }
  if (best == null) {
    return null;
  }
  return upper.substring(0, upper.length - best.length).toLowerCase();
}
