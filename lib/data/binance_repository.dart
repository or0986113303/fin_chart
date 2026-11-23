import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/candle.dart';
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
