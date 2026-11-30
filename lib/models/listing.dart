/// Markets and listings: what a watchlist entry, a chart, an indicator setup,
/// a remembered view, a drawing and an alert belong to (018 research D1, D8).
///
/// Pure Dart: no Flutter import, so the rules are unit tested directly.
library;

import 'market_source.dart';

/// One market kind of one source: the unit that is reached, fails and
/// reconnects on its own.
enum Market {
  binanceSpot('binance-spot', MarketSource.binance, MarketKind.spot),
  bybitSpot('bybit-spot', MarketSource.bybit, MarketKind.spot),
  bybitPerpetual('bybit-perpetual', MarketSource.bybit, MarketKind.perpetual),
  hyperliquidSpot(
    'hyperliquid-spot',
    MarketSource.hyperliquid,
    MarketKind.spot,
  ),
  hyperliquidPerpetual(
    'hyperliquid-perpetual',
    MarketSource.hyperliquid,
    MarketKind.perpetual,
  ),
  coinbaseSpot('coinbase-spot', MarketSource.coinbase, MarketKind.spot);

  const Market(this.id, this.source, this.kind);

  /// Stable identifier: the prefix of a listing key and the route segment.
  final String id;

  final MarketSource source;

  final MarketKind kind;

  /// The market with [id], or null.
  static Market? fromId(String id) {
    for (final m in values) {
      if (m.id == id) {
        return m;
      }
    }
    return null;
  }
}

/// A bare (Binance spot) symbol: as wide as earlier versions stored (any
/// non-empty upper-cased text), so every stored entry parses (FR-003).
final RegExp _binanceSymbol = RegExp(r'^[^\s:]{1,40}$');

final Map<Market, RegExp> _patterns = {
  Market.binanceSpot: _binanceSymbol,
  Market.bybitSpot: RegExp(r'^[A-Z0-9]{1,30}$'),
  Market.bybitPerpetual: RegExp(r'^[A-Z0-9]{1,30}$'),
  Market.hyperliquidSpot: RegExp(r'^[A-Za-z0-9]{1,20}/[A-Za-z0-9]{1,20}$'),
  Market.hyperliquidPerpetual: RegExp(r'^[A-Za-z0-9]{1,20}$'),
  Market.coinbaseSpot: RegExp(r'^[A-Z0-9]{1,20}-[A-Z0-9]{1,20}$'),
};

/// The quote coins of Bybit's spot pairs, matched longest first (research D8).
const List<String> bybitSpotQuotes = [
  'RLUSD',
  'USDE',
  'XUSD',
  'USD1',
  'USDC',
  'USDT',
  'PLN',
  'ETH',
  'USD',
  'AED',
  'SOL',
  'BTC',
  'EUR',
];

/// The settlement suffixes of Bybit's linear perpetuals (research D8).
const List<String> bybitPerpetualQuotes = ['USDT', 'PERP'];

/// One tradable pair on one market.
class Listing {
  const Listing._(this.market, this.symbol);

  /// The listing of [symbol] on [market], or null when [symbol] does not
  /// match the market's pattern; Binance symbols are trimmed and upper-cased,
  /// the others are taken as the source names them.
  static Listing? of(Market market, String symbol) {
    final s =
        market == Market.binanceSpot ? symbol.trim().toUpperCase() : symbol;
    if (!_patterns[market]!.hasMatch(s)) {
      return null;
    }
    return Listing._(market, s);
  }

  /// The listing of a listing key: a key without `:` is Binance spot,
  /// otherwise `<market id>:<symbol>` for the other markets; null when the
  /// key is invalid.
  static Listing? parse(String key) {
    final colon = key.indexOf(':');
    if (colon < 0) {
      return of(Market.binanceSpot, key);
    }
    final market = Market.fromId(key.substring(0, colon));
    if (market == null || market == Market.binanceSpot) {
      return null;
    }
    return of(market, key.substring(colon + 1));
  }

  final Market market;

  /// The symbol as the source names it (Hyperliquid spot: `BASE/QUOTE` of
  /// token names).
  final String symbol;

  /// The listing key: the bare symbol for Binance spot, otherwise
  /// `<market id>:<symbol>`.
  String get key =>
      market == Market.binanceSpot ? symbol : '${market.id}:$symbol';

  /// The base coin as the source names it (upper case except Hyperliquid),
  /// or null without a known quote (research D8).
  String? get coin => switch (market) {
        Market.binanceSpot => coinOf(symbol),
        Market.bybitSpot => _withoutQuote(symbol, bybitSpotQuotes),
        Market.bybitPerpetual => _withoutQuote(symbol, bybitPerpetualQuotes),
        Market.hyperliquidPerpetual => symbol,
        Market.hyperliquidSpot => symbol.substring(0, symbol.indexOf('/')),
        Market.coinbaseSpot => symbol.substring(0, symbol.indexOf('-')),
      };

  @override
  bool operator ==(Object other) =>
      other is Listing && other.market == market && other.symbol == symbol;

  @override
  int get hashCode => Object.hash(market, symbol);

  @override
  String toString() => 'Listing($key)';
}

/// The coin of the listing key [key] for coin icons and badge colours: its
/// base coin in upper case (the icon set names tickers in upper case), or
/// null without one.
String? iconCoinOf(String key) => Listing.parse(key)?.coin?.toUpperCase();

/// [symbol] without the longest of [quotes] it ends with, or null.
String? _withoutQuote(String symbol, List<String> quotes) {
  String? best;
  for (final q in quotes) {
    if (symbol.length > q.length &&
        symbol.endsWith(q) &&
        (best == null || q.length > best.length)) {
      best = q;
    }
  }
  return best == null ? null : symbol.substring(0, symbol.length - best.length);
}
