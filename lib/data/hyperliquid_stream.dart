/// Hyperliquid info answers and WebSocket messages (018 research D4,
/// contract §3 Hyperliquid). Pure Dart: no Flutter import.
library;

import 'dart:convert';

import '../models/candle.dart';

/// The app's intervals, named the same at Hyperliquid, and their lengths.
const Map<String, Duration> hyperliquidIntervals = {
  '15m': Duration(minutes: 15),
  '1h': Duration(hours: 1),
  '4h': Duration(hours: 4),
  '1d': Duration(days: 1),
  '1w': Duration(days: 7),
};

String _subscribe(Map<String, Object> subscription) => jsonEncode({
      'method': 'subscribe',
      'subscription': subscription,
    });

/// The one subscription that carries the mid prices of every coin.
final String hyperliquidAllMidsSubscription = _subscribe({'type': 'allMids'});

/// The candle subscription of the API [coin] at the app's [interval].
String hyperliquidCandleSubscription(String coin, String interval) =>
    _subscribe({'type': 'candle', 'coin': coin, 'interval': interval});

/// The keep-alive message (every 30 s).
const String hyperliquidPing = '{"method":"ping"}';

double? _number(Object? value) => switch (value) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

/// A candle of an info `candleSnapshot` answer or a `candle` message
/// (`{t, o, h, l, c, v, ...}`), or null when a value is missing.
Candle? hyperliquidCandle(Object? json) {
  if (json is! Map<String, dynamic>) {
    return null;
  }
  final start = json['t'];
  final open = _number(json['o']);
  final high = _number(json['h']);
  final low = _number(json['l']);
  final close = _number(json['c']);
  final volume = _number(json['v']);
  if (start is! num ||
      open == null ||
      high == null ||
      low == null ||
      close == null ||
      volume == null) {
    return null;
  }
  return Candle(
    time: DateTime.fromMillisecondsSinceEpoch(start.toInt(), isUtc: true),
    open: open,
    high: high,
    low: low,
    close: close,
    volume: volume,
  );
}

/// The mid price per API coin of an `allMids` map; unreadable values are
/// left out.
Map<String, double> hyperliquidMids(Object? json) {
  if (json is! Map<String, dynamic>) {
    return const {};
  }
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (_number(value) case final price?) key: price,
  };
}

({String channel, Object? data})? _message(String message) {
  try {
    final value = jsonDecode(message);
    if (value is Map<String, dynamic> && value['channel'] is String) {
      return (channel: value['channel'] as String, data: value['data']);
    }
  } on FormatException {
    // Not JSON: skipped.
  }
  return null;
}

/// The mids of an `allMids` message per API coin, or null for anything else
/// (subscription responses, pongs, candles).
Map<String, double>? parseHyperliquidMidsMessage(String message) {
  final m = _message(message);
  final data = m?.data;
  if (m == null || m.channel != 'allMids' || data is! Map<String, dynamic>) {
    return null;
  }
  return hyperliquidMids(data['mids']);
}

/// The candle of a `candle` message with its API coin and interval, or null
/// for anything else.
({String coin, String interval, Candle candle})? parseHyperliquidCandleMessage(
    String message) {
  final m = _message(message);
  final data = m?.data;
  if (m == null || m.channel != 'candle' || data is! Map<String, dynamic>) {
    return null;
  }
  final coin = data['s'];
  final interval = data['i'];
  final candle = hyperliquidCandle(data);
  if (coin is! String || interval is! String || candle == null) {
    return null;
  }
  return (coin: coin, interval: interval, candle: candle);
}
