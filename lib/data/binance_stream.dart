import 'dart:convert';

import '../models/candle.dart';
import 'market_repository.dart';

/// Base address of the Binance public market data streams (no key).
const binanceStreamBase = 'wss://data-stream.binance.vision';

/// Combined-stream URI for [streams] (e.g. `btcusdt@kline_1h`):
/// `<base>/stream?streams=<s1>/<s2>/...`, with the symbol part (before `@`)
/// of each name in lower case.
Uri binanceStreamUri(
  Iterable<String> streams, {
  String base = binanceStreamBase,
}) {
  final names = streams.map((name) {
    final at = name.indexOf('@');
    if (at < 0) {
      return name.toLowerCase();
    }
    return name.substring(0, at).toLowerCase() + name.substring(at);
  });
  return Uri.parse('$base/stream?streams=${names.join('/')}');
}

/// Parses one combined-stream kline message; `null` when the message is not
/// a valid kline payload.
CandleUpdate? parseKlineMessage(String message) {
  final data = _payload(message, 'kline');
  if (data == null) {
    return null;
  }
  final symbol = data['s'];
  final k = data['k'];
  if (symbol is! String || k is! Map<String, dynamic>) {
    return null;
  }
  final interval = k['i'];
  final start = k['t'];
  final closed = k['x'];
  final open = _decimal(k['o']);
  final high = _decimal(k['h']);
  final low = _decimal(k['l']);
  final close = _decimal(k['c']);
  final volume = _decimal(k['v']);
  if (interval is! String ||
      start is! int ||
      closed is! bool ||
      open == null ||
      high == null ||
      low == null ||
      close == null ||
      volume == null) {
    return null;
  }
  return CandleUpdate(
    symbol: symbol.toUpperCase(),
    interval: interval,
    candle: Candle(
      time: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
      takerBuyVolume: _decimal(k['V']),
    ),
    closed: closed,
  );
}

/// Parses one combined-stream miniTicker message; `null` when the message is
/// not a valid miniTicker payload.
PriceUpdate? parseMiniTickerMessage(String message) {
  final data = _payload(message, '24hrMiniTicker');
  if (data == null) {
    return null;
  }
  final symbol = data['s'];
  final price = _decimal(data['c']);
  if (symbol is! String || price == null) {
    return null;
  }
  return PriceUpdate(symbol: symbol.toUpperCase(), price: price);
}

/// The `data` object of a combined-stream [message] whose event type is
/// [event], or `null`. Never throws.
Map<String, dynamic>? _payload(String message, String event) {
  final Object? decoded;
  try {
    decoded = jsonDecode(message);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) {
    return null;
  }
  final data = decoded['data'];
  if (data is! Map<String, dynamic> || data['e'] != event) {
    return null;
  }
  return data;
}

/// A decimal string as Binance sends it; `null` for anything else (a field of
/// the wrong type skips the message).
double? _decimal(Object? value) =>
    value is String ? double.tryParse(value) : null;
