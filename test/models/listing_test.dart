import 'dart:convert';
import 'dart:io';

import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// The recorded catalogs of 018 (research D3–D5) as (symbol, base coin)
/// pairs, read here directly so the rules are checked against the sources'
/// own base coins, not against the app's parsers.
Map<String, String> bybitCatalog(String category, {String? contractType}) {
  final body = jsonDecode(
    File('test/data/fixtures/bybit_${category}_instruments.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;
  final list = (body['result'] as Map<String, dynamic>)['list'] as List;
  return {
    for (final e in list.cast<Map<String, dynamic>>())
      if (contractType == null || e['contractType'] == contractType)
        e['symbol'] as String: e['baseCoin'] as String,
  };
}

Map<String, String> hyperliquidPerpCatalog() {
  final body = jsonDecode(
    File('test/data/fixtures/hyperliquid_meta.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return {
    for (final e in (body['universe'] as List).cast<Map<String, dynamic>>())
      if (e['isDelisted'] != true) e['name'] as String: e['name'] as String,
  };
}

Map<String, String> hyperliquidSpotCatalog() {
  final body = jsonDecode(
    File('test/data/fixtures/hyperliquid_spot_meta.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final tokens = {
    for (final t in (body['tokens'] as List).cast<Map<String, dynamic>>())
      t['index'] as int: t['name'] as String,
  };
  return {
    for (final u in (body['universe'] as List).cast<Map<String, dynamic>>())
      '${tokens[(u['tokens'] as List)[0] as int]}/'
              '${tokens[(u['tokens'] as List)[1] as int]}':
          tokens[(u['tokens'] as List)[0] as int]!,
  };
}

Map<String, String> coinbaseCatalog() {
  // The Exchange API's products (018: the Advanced Trade REST API is not
  // reachable from browsers).
  final body = jsonDecode(
    File('test/data/fixtures/coinbase_products.json').readAsStringSync(),
  ) as List<dynamic>;
  return {
    for (final p in body.cast<Map<String, dynamic>>())
      if (p['status'] == 'online' && p['trading_disabled'] != true)
        p['id'] as String: p['base_currency'] as String,
  };
}

void main() {
  final catalogs = <Market, Map<String, String>>{
    Market.bybitSpot: bybitCatalog('spot'),
    Market.bybitPerpetual:
        bybitCatalog('linear', contractType: 'LinearPerpetual'),
    Market.hyperliquidPerpetual: hyperliquidPerpCatalog(),
    Market.hyperliquidSpot: hyperliquidSpotCatalog(),
    Market.coinbaseSpot: coinbaseCatalog(),
  };

  group('Market', () {
    test('has the six markets with their ids, sources and kinds', () {
      expect([
        for (final m in Market.values) m.id
      ], [
        'binance-spot',
        'bybit-spot',
        'bybit-perpetual',
        'hyperliquid-spot',
        'hyperliquid-perpetual',
        'coinbase-spot',
      ]);
      expect(Market.binanceSpot.source, MarketSource.binance);
      expect(Market.bybitSpot.source, MarketSource.bybit);
      expect(Market.bybitPerpetual.source, MarketSource.bybit);
      expect(Market.hyperliquidSpot.source, MarketSource.hyperliquid);
      expect(Market.hyperliquidPerpetual.source, MarketSource.hyperliquid);
      expect(Market.coinbaseSpot.source, MarketSource.coinbase);
      expect(
        [for (final m in Market.values) m.kind],
        [
          MarketKind.spot,
          MarketKind.spot,
          MarketKind.perpetual,
          MarketKind.spot,
          MarketKind.perpetual,
          MarketKind.spot,
        ],
      );
    });

    test('fromId finds every market and nothing else', () {
      for (final m in Market.values) {
        expect(Market.fromId(m.id), m);
      }
      expect(Market.fromId('binance'), isNull);
      expect(Market.fromId(''), isNull);
      expect(Market.fromId('BYBIT-SPOT'), isNull);
    });
  });

  group('Listing keys', () {
    test('a Binance spot key is the bare symbol', () {
      final l = Listing.of(Market.binanceSpot, 'BTCUSDT')!;
      expect(l.key, 'BTCUSDT');
      expect(l.symbol, 'BTCUSDT');
    });

    test('every other key is <market id>:<symbol>', () {
      expect(
          Listing.of(Market.bybitSpot, 'KASUSDT')!.key, 'bybit-spot:KASUSDT');
      expect(Listing.of(Market.bybitPerpetual, 'AAVEPERP')!.key,
          'bybit-perpetual:AAVEPERP');
      expect(Listing.of(Market.hyperliquidPerpetual, 'kPEPE')!.key,
          'hyperliquid-perpetual:kPEPE');
      expect(Listing.of(Market.hyperliquidSpot, 'HYPE/USDC')!.key,
          'hyperliquid-spot:HYPE/USDC');
      expect(Listing.of(Market.coinbaseSpot, 'BTC-USD')!.key,
          'coinbase-spot:BTC-USD');
    });

    test('parse reads both forms', () {
      expect(
          Listing.parse('ETHUSDT'), Listing.of(Market.binanceSpot, 'ETHUSDT'));
      expect(Listing.parse('bybit-spot:KASUSDT'),
          Listing.of(Market.bybitSpot, 'KASUSDT'));
      expect(Listing.parse('hyperliquid-perpetual:kPEPE')!.symbol, 'kPEPE');
      expect(Listing.parse('hyperliquid-spot:HYPE/USDC')!.symbol, 'HYPE/USDC');
      expect(
          Listing.parse('coinbase-spot:BTC-USD')!.market, Market.coinbaseSpot);
    });

    test('a bare key is upper-cased as AppState.addSymbol() does', () {
      final l = Listing.parse('btcusdt')!;
      expect(l.market, Market.binanceSpot);
      expect(l.key, 'BTCUSDT');
    });

    test('every form an earlier version stored is a Binance spot key as is',
        () {
      // Earlier versions stored any non-empty upper-cased text.
      for (final stored in [
        'BTCUSDT',
        'ETHBTC',
        '1000SATSUSDT',
        'ABC',
        'BTC-USD',
        'X/Y',
        'A' * 40,
      ]) {
        final l = Listing.parse(stored);
        expect(l, isNotNull, reason: stored);
        expect(l!.market, Market.binanceSpot, reason: stored);
        expect(l.key, stored, reason: stored);
      }
    });

    test('invalid keys give null', () {
      for (final key in [
        '',
        ' ',
        'BTC USDT',
        'A' * 41,
        'binance-spot:BTCUSDT',
        'nope:BTCUSDT',
        'bybit-spot:',
        'bybit-spot:kasusdt',
        'bybit-spot:KAS:USDT',
        'bybit-perpetual:BTC-26DEC25',
        'hyperliquid-perpetual:k-PEPE',
        'hyperliquid-spot:HYPE',
        'hyperliquid-spot:HYPE/USDC/X',
        'hyperliquid-spot:@107',
        'coinbase-spot:BTCUSD',
        'coinbase-spot:btc-usd',
        ':BTCUSDT',
      ]) {
        expect(Listing.parse(key), isNull, reason: key);
      }
      expect(Listing.of(Market.bybitSpot, 'kasusdt'), isNull);
      expect(Listing.of(Market.coinbaseSpot, 'BTCUSD'), isNull);
    });

    test('Listing.of upper-cases only Binance symbols', () {
      expect(Listing.of(Market.binanceSpot, 'ethusdt')!.symbol, 'ETHUSDT');
      expect(Listing.of(Market.hyperliquidPerpetual, 'kPEPE')!.symbol, 'kPEPE');
    });

    test('listings are equal by market and symbol', () {
      final a = Listing.of(Market.bybitSpot, 'BTCUSDT')!;
      final b = Listing.parse('bybit-spot:BTCUSDT')!;
      final c = Listing.of(Market.binanceSpot, 'BTCUSDT')!;
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });

    test('every symbol of every recorded catalog round-trips', () {
      for (final MapEntry(key: market, value: catalog) in catalogs.entries) {
        expect(catalog, isNotEmpty, reason: market.id);
        for (final symbol in catalog.keys) {
          final l = Listing.of(market, symbol);
          expect(l, isNotNull, reason: '${market.id} $symbol');
          expect(l!.symbol, symbol);
          expect(Listing.parse(l.key), l, reason: l.key);
        }
      }
    });
  });

  group('Listing.coin', () {
    test('Binance spot keeps the rule of coinOf()', () {
      expect(Listing.parse('BTCUSDT')!.coin, 'BTC');
      expect(Listing.parse('1000PEPEUSDT')!.coin, coinOf('1000PEPEUSDT'));
      expect(Listing.parse('ABC')!.coin, isNull);
    });

    test('equals the base coin of every recorded catalog entry', () {
      for (final MapEntry(key: market, value: catalog) in catalogs.entries) {
        for (final MapEntry(key: symbol, value: base) in catalog.entries) {
          expect(Listing.of(market, symbol)!.coin, base,
              reason: '${market.id} $symbol');
        }
      }
    });

    test('examples of each rule', () {
      expect(Listing.parse('bybit-spot:KASUSDT')!.coin, 'KAS');
      expect(Listing.parse('bybit-spot:BTCRLUSD')!.coin, 'BTC');
      expect(Listing.parse('bybit-perpetual:AAVEPERP')!.coin, 'AAVE');
      expect(Listing.parse('bybit-perpetual:BTCUSDT')!.coin, 'BTC');
      expect(Listing.parse('hyperliquid-perpetual:kPEPE')!.coin, 'kPEPE');
      expect(Listing.parse('hyperliquid-spot:HYPE/USDC')!.coin, 'HYPE');
      expect(Listing.parse('coinbase-spot:BTC-USD')!.coin, 'BTC');
    });

    test('is null when a Bybit symbol has no known quote', () {
      expect(Listing.parse('bybit-spot:ABC')!.coin, isNull);
      expect(Listing.parse('bybit-perpetual:USDT')!.coin, isNull);
    });
  });
}
