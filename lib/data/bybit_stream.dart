/// Bybit public WebSocket messages (018 research D3, contract §3 Bybit).
library;

import 'dart:convert';

import '../models/candle.dart';
import 'market_repository.dart';

/// The app's intervals and Bybit's codes for them (REST and topics).
const Map<String, String> bybitIntervals = {
  '15m': '15',
  '1h': '60',
  '4h': '240',
  '1d': 'D',
  '1w': 'W',
};

/// The ticker topic of [symbol].
String bybitTickerTopic(String symbol) => 'tickers.$symbol';

/// The kline topic of [symbol] at the app's [interval].
String bybitKlineTopic(String symbol, String interval) =>
    'kline.${bybitIntervals[interval]}.$symbol';

/// The message that subscribes one [topic]: one topic per message, because a
/// single unknown topic makes Bybit reject the whole request.
String bybitSubscribe(String topic) => jsonEncode({
      'op': 'subscribe',
      'args': [topic],
    });

/// The keep-alive message (every 20 s).
const String bybitPing = '{"op":"ping"}';

Map<String, dynamic>? _object(String message) {
  try {
    final value = jsonDecode(message);
    return value is Map<String, dynamic> ? value : null;
  } on FormatException {
    return null;
  }
}

double? _number(Object? value) => switch (value) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

/// A `tickers.<S>` message with a last price, or null for anything else
/// (acknowledgements, pongs, other topics, and linear deltas that carry no
/// `lastPrice`).
PriceUpdate? parseBybitTickerMessage(String message) {
  final map = _object(message);
  final topic = map?['topic'];
  if (topic is! String || !topic.startsWith('tickers.')) {
    return null;
  }
  final data = map!['data'];
  if (data is! Map<String, dynamic>) {
    return null;
  }
  final symbol = data['symbol'];
  final price = _number(data['lastPrice']);
  if (symbol is! String || price == null) {
    return null;
  }
  return PriceUpdate(symbol: symbol, price: price);
}

/// A `kline.<code>.<S>` message: its newest candle, `closed` when Bybit
/// confirms it; null for anything else or an interval the app does not
/// offer.
CandleUpdate? parseBybitKlineMessage(String message) {
  final map = _object(message);
  final topic = map?['topic'];
  if (topic is! String || !topic.startsWith('kline.')) {
    return null;
  }
  final parts = topic.split('.');
  if (parts.length != 3) {
    return null;
  }
  final interval = [
    for (final MapEntry(key: app, value: code) in bybitIntervals.entries)
      if (code == parts[1]) app,
  ].firstOrNull;
  final data = map!['data'];
  if (interval == null || data is! List || data.isEmpty) {
    return null;
  }
  final last = data.last;
  if (last is! Map<String, dynamic>) {
    return null;
  }
  final start = last['start'];
  final open = _number(last['open']);
  final high = _number(last['high']);
  final low = _number(last['low']);
  final close = _number(last['close']);
  final volume = _number(last['volume']);
  if (start is! num ||
      open == null ||
      high == null ||
      low == null ||
      close == null ||
      volume == null) {
    return null;
  }
  return CandleUpdate(
    symbol: parts[2],
    interval: interval,
    candle: Candle(
      time: DateTime.fromMillisecondsSinceEpoch(start.toInt(), isUtc: true),
      open: open,
      high: high,
      low: low,
      close: close,
      volume: volume,
    ),
    closed: last['confirm'] == true,
  );
}
