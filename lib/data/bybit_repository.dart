/// Bybit public market data, spot or linear perpetuals (018 research D3,
/// contract §3 Bybit). No API key.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/candle.dart';
import '../models/day_open.dart';
import 'bybit_stream.dart';
import 'live_connection.dart';
import 'market_repository.dart';

/// One Bybit market: [category] `spot` (Bybit spot) or `linear` (Bybit
/// perpetual futures).
class BybitRepository implements MarketRepository {
  BybitRepository(
    this.category, {
    http.Client? client,
    this.baseUrl = 'https://api.bybit.com',
    this.streamBaseUrl = 'wss://stream.bybit.com',
    Future<LiveSocket> Function(Uri uri)? connect,
  })  : _client = client ?? http.Client(),
        _connect = connect ?? connectWebSocket;

  /// `spot` or `linear`.
  final String category;
  final String baseUrl;
  final String streamBaseUrl;
  final http.Client _client;

  /// Opens one live connection (replaced in tests).
  final Future<LiveSocket> Function(Uri uri) _connect;

  /// The most day-open requests at once (one daily candle per symbol).
  static const int dayOpenConcurrency = 4;

  /// Keep-alive interval of Bybit's public streams.
  static const Duration pingEvery = Duration(seconds: 20);

  Uri get _streamUri => Uri.parse('$streamBaseUrl/v5/public/$category');

  @override
  Future<Map<String, double>> fetchPrices() async => parseBybitTickers(
        await _get('tickers', {'category': category}),
      );

  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) async {
    final code = bybitIntervals[interval];
    if (code == null) {
      throw ArgumentError.value(interval, 'interval', 'not offered');
    }
    return parseBybitKlines(await _get('kline', {
      'category': category,
      'symbol': symbol,
      'interval': code,
      'limit': '$limit',
    }));
  }

  /// The open of each symbol's current daily candle (Bybit's days start at
  /// 00:00 UTC), at most [dayOpenConcurrency] requests at once; a rejected or
  /// unreachable symbol is left out, and when no symbol could be fetched the
  /// last error is thrown.
  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) async {
    final all = symbols.toList();
    final out = <String, DayOpen>{};
    MarketDataException? lastError;
    for (var i = 0; i < all.length; i += dayOpenConcurrency) {
      final batch = all.skip(i).take(dayOpenConcurrency);
      await Future.wait([
        for (final symbol in batch)
          () async {
            try {
              final candles = parseBybitKlines(await _get('kline', {
                'category': category,
                'symbol': symbol,
                'interval': 'D',
                'limit': '1',
              }));
              if (candles.isNotEmpty && candles.last.open > 0) {
                out[symbol] =
                    DayOpen(open: candles.last.open, start: candles.last.time);
              }
            } on MarketDataException catch (e) {
              // An unknown symbol's rejection never hides an outage.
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

  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) {
    if (symbols.isEmpty) {
      return const Stream.empty();
    }
    final topics = [for (final s in symbols) bybitTickerTopic(s)];
    return LiveConnection<PriceUpdate>(
      connect: () => _connect(_streamUri),
      parse: parseBybitTickerMessage,
      subscribe: () => [for (final t in topics) bybitSubscribe(t)],
      keepAlive: (every: pingEvery, message: bybitPing),
    ).stream;
  }

  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(String symbol, String interval) {
    if (!bybitIntervals.containsKey(interval)) {
      return const Stream.empty();
    }
    final topic = bybitKlineTopic(symbol, interval);
    return LiveConnection<CandleUpdate>(
      connect: () => _connect(_streamUri),
      parse: parseBybitKlineMessage,
      subscribe: () => [bybitSubscribe(topic)],
      keepAlive: (every: pingEvery, message: bybitPing),
    ).stream;
  }

  Future<String> _get(String path, Map<String, String> query) async {
    final uri =
        Uri.parse('$baseUrl/v5/market/$path').replace(queryParameters: query);
    final http.Response res;
    try {
      res = await _client.get(uri);
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    _checkRetCode(res.body);
    return res.body;
  }
}

/// Throws a status error for a 200 answer whose `retCode` is not 0.
void _checkRetCode(String body) {
  final Object? data;
  try {
    data = jsonDecode(body);
  } on FormatException {
    throw MarketDataException.status(200, body);
  }
  if (data is! Map<String, dynamic> || data['retCode'] != 0) {
    throw MarketDataException.status(200, body);
  }
}

List<dynamic> _list(String body) {
  _checkRetCode(body);
  final result = (jsonDecode(body) as Map<String, dynamic>)['result'];
  final list = result is Map<String, dynamic> ? result['list'] : null;
  return list is List<dynamic> ? list : const [];
}

/// The last price of every listed symbol of a `tickers` answer; dated
/// futures (symbols with `-`) are left out.
Map<String, double> parseBybitTickers(String body) => {
      for (final item in _list(body))
        if (item is Map<String, dynamic> &&
            item['symbol'] is String &&
            !(item['symbol'] as String).contains('-') &&
            double.tryParse('${item['lastPrice']}') != null)
          item['symbol'] as String: double.parse('${item['lastPrice']}'),
    };

/// The candles of a `kline` answer (newest first there), oldest first.
List<Candle> parseBybitKlines(String body) {
  final out = <Candle>[];
  for (final row in _list(body).reversed) {
    if (row is! List<dynamic> || row.length < 6) {
      continue;
    }
    final values = [for (final v in row.take(6)) double.tryParse('$v')];
    if (values.contains(null)) {
      continue;
    }
    out.add(Candle(
      time:
          DateTime.fromMillisecondsSinceEpoch(values[0]!.toInt(), isUtc: true),
      open: values[1]!,
      high: values[2]!,
      low: values[3]!,
      close: values[4]!,
      volume: values[5]!,
    ));
  }
  return out;
}
