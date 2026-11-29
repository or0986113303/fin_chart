/// Hyperliquid public market data, spot or perpetuals (018 research D4,
/// contract §3 Hyperliquid). No API key.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/candle.dart';
import '../models/day_open.dart';
import '../models/listing.dart';
import '../models/market_source.dart';
import 'hyperliquid_stream.dart';
import 'live_connection.dart';
import 'market_repository.dart';

/// The symbols of one Hyperliquid market and their API coins: perpetual
/// names as they are; spot `BASE/QUOTE` of token names ↔ the pair name
/// (`@107`, or `PURR/USDC`).
class HyperliquidCatalog {
  HyperliquidCatalog(Map<String, String> coins)
      : _coins = Map.unmodifiable(coins),
        _symbols = {for (final e in coins.entries) e.value: e.key};

  /// Symbol → API coin.
  final Map<String, String> _coins;

  /// API coin → symbol.
  final Map<String, String> _symbols;

  /// Every symbol of the market.
  Iterable<String> get symbols => _coins.keys;

  /// The API coin of [symbol], or null when it is not listed.
  String? coinOf(String symbol) => _coins[symbol];

  /// The symbol of the API [coin], or null when it is not listed.
  String? symbolOf(String coin) => _symbols[coin];
}

Map<String, dynamic> _object(String body) {
  try {
    final value = jsonDecode(body);
    if (value is Map<String, dynamic>) {
      return value;
    }
  } on FormatException {
    // Reported below.
  }
  throw MarketDataException.status(200, body);
}

/// The catalog of a `meta` answer: every perpetual not delisted, names kept
/// as they are (mixed case, `kPEPE`).
HyperliquidCatalog parseHyperliquidPerpCatalog(String body) {
  final universe = _object(body)['universe'];
  if (universe is! List) {
    throw MarketDataException.status(200, body);
  }
  return HyperliquidCatalog({
    for (final item in universe)
      if (item is Map<String, dynamic> &&
          item['isDelisted'] != true &&
          item['name'] is String &&
          Listing.of(Market.hyperliquidPerpetual, item['name'] as String) !=
              null)
        item['name'] as String: item['name'] as String,
  });
}

/// The catalog of a `spotMeta` answer: `BASE/QUOTE` of the token names per
/// pair, mapped to the pair name.
HyperliquidCatalog parseHyperliquidSpotCatalog(String body) {
  final json = _object(body);
  final universe = json['universe'];
  final tokens = json['tokens'];
  if (universe is! List || tokens is! List) {
    throw MarketDataException.status(200, body);
  }
  final names = <int, String>{
    for (final t in tokens)
      if (t is Map<String, dynamic> && t['index'] is int && t['name'] is String)
        t['index'] as int: t['name'] as String,
  };
  final coins = <String, String>{};
  for (final pair in universe) {
    if (pair is! Map<String, dynamic> || pair['name'] is! String) {
      continue;
    }
    final ids = pair['tokens'];
    if (ids is! List || ids.length != 2) {
      continue;
    }
    final base = names[ids[0]];
    final quote = names[ids[1]];
    final symbol = '$base/$quote';
    if (base != null &&
        quote != null &&
        Listing.of(Market.hyperliquidSpot, symbol) != null) {
      coins[symbol] = pair['name'] as String;
    }
  }
  return HyperliquidCatalog(coins);
}

/// The mid price per API coin of an `allMids` answer.
Map<String, double> parseHyperliquidMids(String body) =>
    hyperliquidMids(_object(body));

/// The candles of a `candleSnapshot` answer, oldest first; the unknown-coin
/// answer (`null`) has none.
List<Candle> parseHyperliquidCandles(String body) {
  final Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    throw MarketDataException.status(200, body);
  }
  if (json is! List) {
    return const [];
  }
  return [
    for (final item in json)
      if (hyperliquidCandle(item) case final candle?) candle,
  ]..sort((a, b) => a.time.compareTo(b.time));
}

/// One Hyperliquid market: spot or perpetual by [kind].
class HyperliquidRepository implements MarketRepository {
  HyperliquidRepository(
    this.kind, {
    http.Client? client,
    this.baseUrl = 'https://api.hyperliquid.xyz',
    this.streamUrl = 'wss://api.hyperliquid.xyz/ws',
    Future<LiveSocket> Function(Uri uri)? connect,
    DateTime Function()? now,
  })  : _client = client ?? http.Client(),
        _connect = connect ?? connectWebSocket,
        _now = now ?? DateTime.now;

  final MarketKind kind;
  final String baseUrl;
  final String streamUrl;
  final http.Client _client;

  /// Opens one live connection (replaced in tests).
  final Future<LiveSocket> Function(Uri uri) _connect;
  final DateTime Function() _now;

  /// The most day-open requests at once (about 20 of 1 200 weight per
  /// minute each).
  static const int dayOpenConcurrency = 2;

  /// Keep-alive interval (the server closes after 60 s without traffic).
  static const Duration pingEvery = Duration(seconds: 30);

  HyperliquidCatalog? _catalog;
  Future<HyperliquidCatalog>? _loading;

  /// The catalog, loaded once per run; a failed load is asked again on the
  /// next call.
  Future<HyperliquidCatalog> _loadCatalog() {
    final loaded = _catalog;
    if (loaded != null) {
      return Future.value(loaded);
    }
    return _loading ??= () async {
      try {
        final body = await _post(
            {'type': kind == MarketKind.spot ? 'spotMeta' : 'meta'});
        final catalog = kind == MarketKind.spot
            ? parseHyperliquidSpotCatalog(body)
            : parseHyperliquidPerpCatalog(body);
        _catalog = catalog;
        return catalog;
      } finally {
        _loading = null;
      }
    }();
  }

  /// The mid price of every catalog symbol (Hyperliquid publishes no last
  /// traded price for all pairs at once).
  @override
  Future<Map<String, double>> fetchPrices() async {
    final catalog = await _loadCatalog();
    final mids = parseHyperliquidMids(await _post({'type': 'allMids'}));
    return {
      for (final symbol in catalog.symbols)
        if (mids[catalog.coinOf(symbol)] case final price?) symbol: price,
    };
  }

  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) async {
    final step = hyperliquidIntervals[interval];
    if (step == null) {
      throw ArgumentError.value(interval, 'interval', 'not offered');
    }
    final catalog = await _loadCatalog();
    final now = _now().toUtc();
    final candles = await _candles(
      catalog.coinOf(symbol) ?? symbol,
      interval,
      now.subtract(step * limit),
      now,
    );
    return candles.length > limit
        ? candles.sublist(candles.length - limit)
        : candles;
  }

  /// The open of each symbol's daily candle of the current UTC day, at most
  /// [dayOpenConcurrency] requests at once; symbols outside the catalog are
  /// never asked, a rejected or unreachable one is left out, and when no
  /// symbol could be fetched the last error is thrown.
  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) async {
    final catalog = await _loadCatalog();
    final now = _now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final known = [
      for (final s in symbols)
        if (catalog.coinOf(s) != null) s,
    ];
    final out = <String, DayOpen>{};
    MarketDataException? lastError;
    for (var i = 0; i < known.length; i += dayOpenConcurrency) {
      final batch = known.skip(i).take(dayOpenConcurrency);
      await Future.wait([
        for (final symbol in batch)
          () async {
            try {
              final candles =
                  await _candles(catalog.coinOf(symbol)!, '1d', today, now);
              final open = candles.where((c) => c.time == today).firstOrNull;
              if (open != null && open.open > 0) {
                out[symbol] = DayOpen(open: open.open, start: today);
              }
            } on MarketDataException catch (e) {
              // An unknown coin's rejection never hides an outage.
              lastError = MarketDataException.telling(lastError, e);
            }
          }(),
      ]);
    }
    final error = lastError;
    if (out.isEmpty && error != null) {
      throw error;
    }
    return out;
  }

  /// Mid prices of the watched [symbols] from the one `allMids`
  /// subscription, subscribed only when one of them is in the catalog; a
  /// price equal to the last one sent is not repeated.
  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) {
    if (symbols.isEmpty) {
      return const Stream.empty();
    }
    final last = <String, double>{};
    List<LiveEvent<PriceUpdate>> prices(Map<String, double> mids) {
      final catalog = _catalog;
      final out = <LiveEvent<PriceUpdate>>[];
      for (final symbol in symbols) {
        final coin = catalog?.coinOf(symbol);
        final price = coin == null ? null : mids[coin];
        if (price != null && last[symbol] != price) {
          last[symbol] = price;
          out.add(LiveUpdate(PriceUpdate(symbol: symbol, price: price)));
        }
      }
      return out;
    }

    return LiveConnection<Map<String, double>>(
      connect: () => _connect(Uri.parse(streamUrl)),
      parse: parseHyperliquidMidsMessage,
      subscribe: () async {
        final catalog = await _loadCatalog();
        return symbols.any((s) => catalog.coinOf(s) != null)
            ? [hyperliquidAllMidsSubscription]
            : const <String>[];
      },
      keepAlive: (every: pingEvery, message: hyperliquidPing),
    ).stream.expand((event) => switch (event) {
          LiveUpdate(value: final mids) => prices(mids),
          LiveStatusChanged(:final status) => [
              LiveStatusChanged<PriceUpdate>(status),
            ],
          LiveResumed() => [const LiveResumed<PriceUpdate>()],
        });
  }

  /// The candles of [symbol] at [interval], subscribed only when it is in the
  /// catalog; a candle whose start is later than the previous one's emits
  /// the previous one `closed` first.
  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(String symbol, String interval) {
    if (!hyperliquidIntervals.containsKey(interval)) {
      return const Stream.empty();
    }
    String? coin;
    Candle? previous;
    CandleUpdate update(Candle candle, {bool closed = false}) => CandleUpdate(
          symbol: symbol,
          interval: interval,
          candle: candle,
          closed: closed,
        );
    List<LiveEvent<CandleUpdate>> candles(Candle candle) {
      final before = previous;
      previous = candle;
      return [
        if (before != null && candle.time.isAfter(before.time))
          LiveUpdate(update(before, closed: true)),
        LiveUpdate(update(candle)),
      ];
    }

    return LiveConnection<Candle>(
      connect: () => _connect(Uri.parse(streamUrl)),
      parse: (message) {
        final m = parseHyperliquidCandleMessage(message);
        return m != null && m.coin == coin && m.interval == interval
            ? m.candle
            : null;
      },
      subscribe: () async {
        final c = (await _loadCatalog()).coinOf(symbol);
        coin = c;
        return c == null
            ? const <String>[]
            : [hyperliquidCandleSubscription(c, interval)];
      },
      keepAlive: (every: pingEvery, message: hyperliquidPing),
    ).stream.expand((event) => switch (event) {
          LiveUpdate(value: final candle) => candles(candle),
          LiveStatusChanged(:final status) => [
              LiveStatusChanged<CandleUpdate>(status),
            ],
          LiveResumed() => [const LiveResumed<CandleUpdate>()],
        });
  }

  Future<List<Candle>> _candles(
    String coin,
    String interval,
    DateTime start,
    DateTime end,
  ) async =>
      parseHyperliquidCandles(await _post({
        'type': 'candleSnapshot',
        'req': {
          'coin': coin,
          'interval': interval,
          'startTime': start.millisecondsSinceEpoch,
          'endTime': end.millisecondsSinceEpoch,
        },
      }));

  Future<String> _post(Map<String, Object> body) async {
    final http.Response res;
    try {
      res = await _client.post(
        Uri.parse('$baseUrl/info'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return res.body;
  }
}
