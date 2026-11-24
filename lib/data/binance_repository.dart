import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/candle.dart';
import '../models/day_open.dart';
import 'binance_stream.dart';
import 'live_connection.dart';
import 'market_repository.dart';

/// Binance public market data (no API key).
/// Docs: https://developers.binance.com/docs/binance-spot-api-docs/faqs/market_data_only
class BinanceRepository implements MarketRepository {
  BinanceRepository({
    http.Client? client,
    this.baseUrl = 'https://data-api.binance.vision',
    this.streamBaseUrl = binanceStreamBase,
    Future<LiveSocket> Function(Uri uri)? connect,
  })  : _client = client ?? http.Client(),
        _connect = connect ?? connectWebSocket;

  final http.Client _client;
  final String baseUrl;

  /// Base address of the live streams.
  final String streamBaseUrl;

  /// Opens one live connection (replaced in tests).
  final Future<LiveSocket> Function(Uri uri) _connect;

  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v3/klines').replace(
      queryParameters: {
        'symbol': symbol,
        'interval': interval,
        'limit': '$limit',
      },
    );
    final body = await _get(uri);
    return parseKlines(body);
  }

  @override
  Future<Map<String, double>> fetchPrices() async {
    final body = await _get(Uri.parse('$baseUrl/api/v3/ticker/price'));
    return parsePrices(body);
  }

  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(
    String symbol,
    String interval,
  ) {
    final uri = binanceStreamUri(
      ['$symbol@kline_$interval'],
      base: streamBaseUrl,
    );
    return LiveConnection<CandleUpdate>(
      connect: () => _connect(uri),
      parse: parseKlineMessage,
    ).stream;
  }

  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) {
    if (symbols.isEmpty) {
      return const Stream.empty();
    }
    final uri = binanceStreamUri(
      [for (final symbol in symbols) '$symbol@miniTicker'],
      base: streamBaseUrl,
    );
    return LiveConnection<PriceUpdate>(
      connect: () => _connect(uri),
      parse: parseMiniTickerMessage,
    ).stream;
  }

  /// Most symbols Binance accepts in one `ticker/tradingDay` request.
  static const int dayOpenChunk = 100;

  /// One request per [dayOpenChunk] symbols. A chunk rejected with a status
  /// error (for example because one symbol is unknown) is asked again symbol
  /// by symbol, and symbols that still fail are left out. A network error is
  /// thrown; so is the last status error when no symbol could be fetched.
  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) async {
    final all = symbols.toList();
    final out = <String, DayOpen>{};
    MarketDataException? lastStatusError;
    for (var i = 0; i < all.length; i += dayOpenChunk) {
      final end = i + dayOpenChunk < all.length ? i + dayOpenChunk : all.length;
      final chunk = all.sublist(i, end);
      try {
        out.addAll(await _fetchTradingDay({'symbols': jsonEncode(chunk)}));
      } on MarketDataException catch (e) {
        if (e.kind != MarketDataErrorKind.status) {
          rethrow;
        }
        for (final symbol in chunk) {
          try {
            out.addAll(await _fetchTradingDay({'symbol': symbol}));
          } on MarketDataException catch (e) {
            if (e.kind != MarketDataErrorKind.status) {
              rethrow;
            }
            lastStatusError = e;
          }
        }
      }
    }
    final error = lastStatusError;
    if (out.isEmpty && error != null) {
      throw error;
    }
    return out;
  }

  Future<Map<String, DayOpen>> _fetchTradingDay(
    Map<String, String> query,
  ) async {
    final uri = Uri.parse('$baseUrl/api/v3/ticker/tradingDay')
        .replace(queryParameters: {...query, 'type': 'MINI'});
    return parseDayOpens(await _get(uri));
  }

  Future<String> _get(Uri uri) async {
    final http.Response res;
    try {
      res = await _client.get(uri);
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return res.body;
  }
}

/// Parses the body of a `/api/v3/klines` response.
List<Candle> parseKlines(String body) {
  final data = jsonDecode(body) as List<dynamic>;
  return [for (final row in data) Candle.fromBinance(row as List<dynamic>)];
}

/// Parses the body of a `/api/v3/ticker/tradingDay` response (an array, or
/// one object for a single symbol); invalid entries are skipped.
Map<String, DayOpen> parseDayOpens(String body) {
  final data = jsonDecode(body);
  final items = data is List<dynamic> ? data : [data];
  final out = <String, DayOpen>{};
  for (final item in items) {
    if (item is! Map<String, dynamic>) {
      continue;
    }
    final symbol = item['symbol'];
    final openText = item['openPrice'];
    final openTime = item['openTime'];
    if (symbol is! String || openText is! String || openTime is! int) {
      continue;
    }
    final open = double.tryParse(openText);
    if (open == null || !open.isFinite || open <= 0) {
      continue;
    }
    out[symbol.toUpperCase()] = DayOpen(
      open: open,
      start: DateTime.fromMillisecondsSinceEpoch(openTime, isUtc: true),
    );
  }
  return out;
}

/// Parses the body of a `/api/v3/ticker/price` response.
Map<String, double> parsePrices(String body) {
  final data = jsonDecode(body) as List<dynamic>;
  final out = <String, double>{};
  for (final item in data) {
    final map = item as Map<String, dynamic>;
    final price = double.tryParse(map['price'] as String);
    if (price != null) {
      out[map['symbol'] as String] = price;
    }
  }
  return out;
}
