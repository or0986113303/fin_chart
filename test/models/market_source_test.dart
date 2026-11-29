import 'dart:io';

import 'package:fin_chart/data/coin_icon_repository.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/models/listing.dart';
import 'package:fin_chart/models/market_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MarketSource', () {
    test('binance has a stable id, its display name and its icon asset', () {
      expect(MarketSource.binance.id, 'binance');
      expect(MarketSource.binance.displayName, 'Binance');
      expect(MarketSource.binance.iconAsset, 'assets/sources/binance.svg');
    });

    test('market kinds are spot and perpetual', () {
      expect(MarketKind.values, [MarketKind.spot, MarketKind.perpetual]);
    });

    test('018 adds Bybit, Hyperliquid and Coinbase with their icons', () {
      expect(MarketSource.values, [
        MarketSource.binance,
        MarketSource.bybit,
        MarketSource.hyperliquid,
        MarketSource.coinbase,
      ]);
      expect([for (final s in MarketSource.values) s.id],
          ['binance', 'bybit', 'hyperliquid', 'coinbase']);
      expect([for (final s in MarketSource.values) s.displayName],
          ['Binance', 'Bybit', 'Hyperliquid', 'Coinbase']);
      for (final s in MarketSource.values) {
        expect(s.iconAsset, 'assets/sources/${s.id}.svg');
        final file = File(s.iconAsset);
        expect(file.existsSync(), isTrue, reason: s.iconAsset);
        expect(isSvg(file.readAsStringSync()), isTrue, reason: s.iconAsset);
      }
    });

    test('a bare symbol is Binance spot (Listing.parse replaces listingOf)',
        () {
      for (final symbol in ['BTCUSDT', 'ETHBTC', 'ABC']) {
        final listing = Listing.parse(symbol)!;
        expect(listing.market.source, MarketSource.binance, reason: symbol);
        expect(listing.market.kind, MarketKind.spot, reason: symbol);
      }
    });
  });

  group('coinOf', () {
    test('removes the known quote suffix and upper-cases the rest', () {
      expect(coinOf('BTCUSDT'), 'BTC');
      expect(coinOf('ethusdt'), 'ETH');
      expect(coinOf('1000PEPEUSDT'), '1000PEPE');
    });

    test('is null without a known quote suffix', () {
      expect(coinOf('ABC'), isNull);
      expect(coinOf('USDT'), isNull);
    });
  });

  group('badgeLetters', () {
    test('takes the first three letters of the coin', () {
      expect(badgeLetters('BTCUSDT'), 'BTC');
      expect(badgeLetters('DOGEUSDT'), 'DOG');
      expect(badgeLetters('OPUSDT'), 'OP');
    });

    test('takes the symbol when there is no coin', () {
      expect(badgeLetters('abcdef'), 'ABC');
    });

    test('counts a combined emoji as one character', () {
      expect(badgeLetters('\u{1F44D}\u{1F3FD}abUSDT'), '\u{1F44D}\u{1F3FD}AB');
    });
  });

  group('badgeColor', () {
    test('pins the FNV-1a 32-bit values', () {
      expect(fnv1a32(''), 0x811c9dc5);
      expect(fnv1a32('BTC'), 0x948e42c0);
      expect(fnv1a32('ETH'), 0x0753271c);
      expect(fnv1a32('KAS'), 0x9ec1d466);
    });

    test('picks the palette entry of the hash', () {
      expect(badgeColor('BTC'), IndicatorConfig.palette[0]);
      expect(badgeColor('ETH'), IndicatorConfig.palette[4]);
      expect(badgeColor('KAS'), IndicatorConfig.palette[6]);
    });

    test('gives the same colour for the same key on every call', () {
      expect(badgeColor('SOL'), badgeColor('SOL'));
      expect(IndicatorConfig.palette, contains(badgeColor('SOL')));
    });
  });
}
