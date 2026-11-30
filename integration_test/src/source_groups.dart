// Groups `bybit`, `hyperliquid` and `coinbase` (018 research D15, quickstart
// "Automated" 2): the real services through the app's repositories, with
// plausibility checks (never exact values) and a negative control per source
// (an unknown symbol is left out and the good symbols still arrive).
import 'dart:async';

import 'package:fin_chart/data/bybit_repository.dart';
import 'package:fin_chart/data/coinbase_repository.dart';
import 'package:fin_chart/data/hyperliquid_repository.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'integration_case.dart';
import 'service_checks.dart';

const Timeout _serviceTimeout = Timeout(Duration(minutes: 2));
const Duration _liveWait = Duration(seconds: 60);

/// SC-001: a source's catalog with prices answers within this.
const Duration _catalogBudget = Duration(seconds: 5);

const List<String> _intervals = ['15m', '1h', '4h', '1d', '1w'];

/// Fetches the catalog with prices, checks [symbol]'s price and the budget,
/// and prints the time taken.
Future<void> _catalogWithin(
  String name,
  Future<Map<String, double>> Function() fetch,
  String symbol,
) async {
  final watch = Stopwatch()..start();
  final prices = await fromService(fetch);
  watch.stop();
  debugPrint('[time] $name catalog with prices: ${watch.elapsedMilliseconds} '
      'ms (${prices.length} symbols)');
  expect(prices[symbol], greaterThan(0), reason: symbol);
  expect(prices.values.where((p) => p < 0), isEmpty);
  expect(watch.elapsed, lessThan(_catalogBudget),
      reason: 'SC-001: ${watch.elapsedMilliseconds} ms');
}

/// Candles oldest first, at least one, each with low ≤ open, close ≤ high.
void _plausible(List<Candle> candles, String reason) {
  expect(candles, isNotEmpty, reason: reason);
  for (var i = 0; i < candles.length; i++) {
    final c = candles[i];
    if (i > 0) {
      expect(c.time.isAfter(candles[i - 1].time), isTrue, reason: '$reason $i');
    }
    expect(c.low, lessThanOrEqualTo(c.open < c.close ? c.open : c.close),
        reason: '$reason $i');
    expect(c.high, greaterThanOrEqualTo(c.open > c.close ? c.open : c.close),
        reason: '$reason $i');
  }
}

/// Day opens of [good] and [unknown]: only [good] answers, at 00:00 UTC of
/// the current day.
Future<void> _dayOpens(
  MarketRepository repo,
  String good,
  String unknown,
) async {
  final opens = await fromService(() => repo.fetchDayOpens({good, unknown}));
  expect(opens.keys.toSet(), {good});
  final open = opens[good]!;
  expect(open.open, greaterThan(0));
  final start = open.start.toUtc();
  expect([start.hour, start.minute, start.second], [0, 0, 0]);
  expect(DateTime.now().toUtc().difference(start).inHours,
      inInclusiveRange(0, 24));
}

/// Whether [stream] delivers an update [matching] within [within]; the
/// subscription is cancelled either way (not awaited, see CLAUDE.md "Async
/// loading and live data").
Future<bool> _receives<T>(
  Stream<LiveEvent<T>> stream,
  bool Function(T value) matching,
) async {
  final got = Completer<bool>();
  final sub = stream.listen(
    (event) {
      if (event is LiveUpdate<T> && matching(event.value) && !got.isCompleted) {
        got.complete(true);
      }
    },
    onError: (Object _) {},
  );
  final result = await got.future.timeout(_liveWait, onTimeout: () => false);
  unawaited(sub.cancel());
  return result;
}

/// The checks every source shares: candles of all intervals, day opens with
/// an unknown symbol left out, a live price of [live] while an unknown
/// symbol is watched too, and a live candle.
void _sourceCases(
  String name,
  MarketRepository repo, {
  required String candles,
  required String live,
  required String unknown,
}) {
  integrationTest('$name candles of $candles on all five intervals', () async {
    for (final interval in _intervals) {
      _plausible(
        await fromService(() => repo.fetchCandles(candles, interval)),
        '$candles $interval',
      );
    }
  }, timeout: _serviceTimeout);

  integrationTest('$name day open of $live; $unknown left out', () async {
    await _dayOpens(repo, live, unknown);
  }, timeout: _serviceTimeout);

  integrationTest(
      '$name live price of $live within a minute while $unknown is watched',
      () async {
    expect(
      await _receives<PriceUpdate>(
        repo.watchPrices({live, unknown}),
        (p) => p.symbol == live && p.price > 0,
      ),
      isTrue,
    );
  }, timeout: _serviceTimeout);

  integrationTest('$name live candle of $live within a minute', () async {
    expect(
      await _receives<CandleUpdate>(
        repo.watchCandles(live, '15m'),
        (c) => c.symbol == live && c.interval == '15m' && c.candle.close > 0,
      ),
      isTrue,
    );
  }, timeout: _serviceTimeout);
}

void bybitGroups() {
  group('bybit', () {
    final spot = BybitRepository('spot');
    final linear = BybitRepository('linear');

    integrationTest('spot catalog with prices within 5 s (KASUSDT)', () async {
      await _catalogWithin('bybit spot', spot.fetchPrices, 'KASUSDT');
    }, timeout: _serviceTimeout);

    integrationTest('perpetual catalog with prices within 5 s (BTCUSDT)',
        () async {
      await _catalogWithin('bybit perpetual', linear.fetchPrices, 'BTCUSDT');
      final prices = await fromService(linear.fetchPrices);
      expect(prices.keys.where((s) => s.contains('-')), isEmpty,
          reason: 'dated futures left out');
    }, timeout: _serviceTimeout);

    _sourceCases('spot', spot,
        candles: 'KASUSDT', live: 'BTCUSDT', unknown: 'NOSUCHUSDT');
    _sourceCases('perpetual', linear,
        candles: 'BTCUSDT', live: 'BTCUSDT', unknown: 'NOSUCHUSDT');

    integrationTest(
        'negative control: a rejected symbol is a status error, not network',
        () async {
      Object? error;
      try {
        await linear.fetchCandles('NOSUCHUSDT', '1d');
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<MarketDataException>());
      expect((error! as MarketDataException).kind, MarketDataErrorKind.status);
    }, timeout: _serviceTimeout);
  });
}

void hyperliquidGroups() {
  group('hyperliquid', () {
    final perp = HyperliquidRepository(MarketKind.perpetual);
    final spot = HyperliquidRepository(MarketKind.spot);

    integrationTest('perpetual catalog with prices within 5 s (BTC)', () async {
      await _catalogWithin('hyperliquid perpetual', perp.fetchPrices, 'BTC');
    }, timeout: _serviceTimeout);

    integrationTest('spot catalog with prices within 5 s (HYPE/USDC)',
        () async {
      await _catalogWithin('hyperliquid spot', spot.fetchPrices, 'HYPE/USDC');
    }, timeout: _serviceTimeout);

    _sourceCases('perpetual', perp,
        candles: 'BTC', live: 'BTC', unknown: 'NOSUCH');

    integrationTest('spot candles of HYPE/USDC on 1d', () async {
      _plausible(
        await fromService(() => spot.fetchCandles('HYPE/USDC', '1d')),
        'HYPE/USDC 1d',
      );
    }, timeout: _serviceTimeout);

    integrationTest(
        'negative control: an unknown coin\'s candles are a status error',
        () async {
      Object? error;
      try {
        await perp.fetchCandles('NOSUCH', '1d');
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<MarketDataException>());
      expect((error! as MarketDataException).kind, MarketDataErrorKind.status);
    }, timeout: _serviceTimeout);
  });
}

void coinbaseGroups() {
  group('coinbase', () {
    final repo = CoinbaseRepository();

    integrationTest('catalog with prices within 5 s (BTC-USD)', () async {
      await _catalogWithin('coinbase', repo.fetchPrices, 'BTC-USD');
    }, timeout: _serviceTimeout);

    integrationTest('1 000 candles of BTC-USD 4h built from hours', () async {
      final candles =
          await fromService(() => repo.fetchCandles('BTC-USD', '4h'));
      _plausible(candles, 'BTC-USD 4h');
      expect(candles.length, greaterThan(CoinbaseRepository.candlesPerRequest),
          reason: 'windows of hours joined');
      for (var i = 0; i < candles.length; i++) {
        expect(candles[i].time.toUtc().hour % 4, 0,
            reason: 'periods of 4 h from 00:00 UTC');
        if (i > 0) {
          expect(candles[i].time.difference(candles[i - 1].time),
              greaterThanOrEqualTo(const Duration(hours: 4)),
              reason: 'no duplicates');
        }
      }
    }, timeout: _serviceTimeout);

    _sourceCases('spot', repo,
        candles: 'BTC-USD', live: 'BTC-USD', unknown: 'NOSUCH-USD');

    integrationTest(
        'negative control: an unknown product\'s candles are a status error',
        () async {
      Object? error;
      try {
        await repo.fetchCandles('NOSUCH-USD', '1d', limit: 10);
      } on Object catch (e) {
        error = e;
      }
      expect(error, isA<MarketDataException>());
      expect((error! as MarketDataException).kind, MarketDataErrorKind.status);
    }, timeout: _serviceTimeout);
  });
}
