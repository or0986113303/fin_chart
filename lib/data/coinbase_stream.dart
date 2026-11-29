/// Coinbase Advanced Trade WebSocket messages (018 research D5, D6, contract
/// §3 Coinbase). Pure Dart: no Flutter import.
library;

import 'dart:convert';

import 'market_repository.dart';
import 'trade_candle.dart';

/// The subscribe message of [channel] (`ticker`, `market_trades`) for the
/// product ids.
String coinbaseSubscribe(String channel, Iterable<String> products) =>
    jsonEncode({
      'type': 'subscribe',
      'product_ids': [...products],
      'channel': channel,
    });

/// The heartbeats subscription: a message every second, so the server keeps
/// quiet channels open and the connection's silence timer stays fed.
const String coinbaseHeartbeats = '{"type":"subscribe","channel":"heartbeats"}';

double? _number(Object? value) => switch (value) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

/// The events of a message of [channel], or empty for anything else.
List<Map<String, dynamic>> _events(String message, String channel) {
  final Object? value;
  try {
    value = jsonDecode(message);
  } on FormatException {
    return const [];
  }
  if (value is! Map<String, dynamic> || value['channel'] != channel) {
    return const [];
  }
  final events = value['events'];
  return events is List
      ? [...events.whereType<Map<String, dynamic>>()]
      : const [];
}

/// The prices of a `ticker` message (snapshot or update); empty for anything
/// else.
List<PriceUpdate> parseCoinbaseTickerMessage(String message) => [
      for (final event in _events(message, 'ticker'))
        if (event['tickers'] case final List tickers)
          for (final t in tickers.whereType<Map<String, dynamic>>())
            if ((t['product_id'], _number(t['price']))
                case (final String product, final double price))
              PriceUpdate(symbol: product, price: price),
    ];

/// The trades of a `market_trades` update with their product ids. The
/// snapshot sent on subscribing is left out: its trades came before the
/// subscription and are already in the candle fetched after it.
List<({String product, Trade trade})> parseCoinbaseTradeMessage(
        String message) =>
    [
      for (final event in _events(message, 'market_trades'))
        if (event['type'] == 'update' && event['trades'] is List)
          for (final t
              in (event['trades'] as List).whereType<Map<String, dynamic>>())
            if ((
              t['product_id'],
              _number(t['price']),
              _number(t['size']),
              DateTime.tryParse('${t['time']}'),
            )
                case (
                  final String product,
                  final double price,
                  final double size,
                  final DateTime time,
                ))
              (
                product: product,
                trade: Trade(time: time.toUtc(), price: price, size: size),
              ),
    ];
