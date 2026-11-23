import 'dart:convert';

import 'package:fin_chart/data/binance_stream.dart';
import 'package:flutter_test/flutter_test.dart';

// Recorded from wss://data-stream.binance.vision/stream (combined form),
// shortened to the fields of the payload.
const _kline = '{"stream":"btcusdt@kline_1h","data":{"e":"kline",'
    '"E":1700000123456,"s":"BTCUSDT","k":{"t":1700000000000,'
    '"T":1700003599999,"s":"BTCUSDT","i":"1h","f":100,"L":200,'
    '"o":"100.00","c":"105.50","h":"110.00","l":"90.25","v":"12.5",'
    '"n":101,"x":false,"q":"1300.0","V":"7.5","Q":"780.0","B":"0"}}}';

const _miniTicker = '{"stream":"btcusdt@miniTicker","data":'
    '{"e":"24hrMiniTicker","E":1700000123456,"s":"BTCUSDT","c":"50000.10",'
    '"o":"49000.00","h":"51000.00","l":"48000.00","v":"1000.0",'
    '"q":"50000000.0"}}';

/// [_kline] with `data` changed by [edit].
String _klineWith(void Function(Map<String, dynamic> data) edit) {
  final message = jsonDecode(_kline) as Map<String, dynamic>;
  edit(message['data'] as Map<String, dynamic>);
  return jsonEncode(message);
}

void main() {
  group('parseKlineMessage', () {
    test('parses every candle field', () {
      final update = parseKlineMessage(_kline)!;
      expect(update.symbol, 'BTCUSDT');
      expect(update.interval, '1h');
      expect(update.closed, isFalse);
      final c = update.candle;
      expect(c.time,
          DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true));
      expect(c.time.isUtc, isTrue);
      expect(c.open, 100.0);
      expect(c.high, 110.0);
      expect(c.low, 90.25);
      expect(c.close, 105.5);
      expect(c.volume, 12.5);
      expect(c.takerBuyVolume, 7.5);
    });

    test('reads the finished flag', () {
      final message = _klineWith(
        (d) => (d['k'] as Map<String, dynamic>)['x'] = true,
      );
      expect(parseKlineMessage(message)!.closed, isTrue);
    });

    test('symbols come out in upper case', () {
      final message = _klineWith((d) => d['s'] = 'btcusdt');
      expect(parseKlineMessage(message)!.symbol, 'BTCUSDT');
    });

    test('invalid JSON is skipped', () {
      expect(parseKlineMessage('not json'), isNull);
      expect(parseKlineMessage('[1,2]'), isNull);
    });

    test('another event type is skipped', () {
      expect(parseKlineMessage(_miniTicker), isNull);
    });

    test('a missing field is skipped', () {
      final message = _klineWith(
        (d) => (d['k'] as Map<String, dynamic>).remove('c'),
      );
      expect(parseKlineMessage(message), isNull);
    });

    test('a field of the wrong type is skipped', () {
      expect(
        parseKlineMessage(
          _klineWith((d) => (d['k'] as Map<String, dynamic>)['t'] = 'soon'),
        ),
        isNull,
      );
      expect(
        parseKlineMessage(
          _klineWith((d) => (d['k'] as Map<String, dynamic>)['o'] = 'abc'),
        ),
        isNull,
      );
      expect(parseKlineMessage(_klineWith((d) => d['k'] = 'x')), isNull);
    });
  });

  group('parseMiniTickerMessage', () {
    test('parses the last price', () {
      final update = parseMiniTickerMessage(_miniTicker)!;
      expect(update.symbol, 'BTCUSDT');
      expect(update.price, 50000.10);
    });

    test('symbols come out in upper case', () {
      final message =
          _miniTicker.replaceFirst('"s":"BTCUSDT"', '"s":"btcusdt"');
      expect(parseMiniTickerMessage(message)!.symbol, 'BTCUSDT');
    });

    test('invalid or other messages are skipped', () {
      expect(parseMiniTickerMessage('{'), isNull);
      expect(parseMiniTickerMessage(_kline), isNull);
      expect(
        parseMiniTickerMessage(
            _miniTicker.replaceFirst('"c":"50000.10"', '"c":5')),
        isNull,
      );
      expect(parseMiniTickerMessage('{"data":{"e":"24hrMiniTicker"}}'), isNull);
    });
  });

  group('binanceStreamUri', () {
    test('lowercases the symbols and joins the names under /stream', () {
      final uri =
          binanceStreamUri(['BTCUSDT@miniTicker', 'ethusdt@miniTicker']);
      expect(
        uri.toString(),
        'wss://data-stream.binance.vision/stream'
        '?streams=btcusdt@miniTicker/ethusdt@miniTicker',
      );
    });

    test('a single stream', () {
      expect(
        binanceStreamUri(['btcusdt@kline_1h']).toString(),
        'wss://data-stream.binance.vision/stream?streams=btcusdt@kline_1h',
      );
    });

    test('another base', () {
      expect(
        binanceStreamUri(['a@b'], base: 'ws://localhost:1').toString(),
        'ws://localhost:1/stream?streams=a@b',
      );
    });
  });
}
