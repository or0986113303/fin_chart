import 'package:fin_chart/routing/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppRoute.parse', () {
    test('root, empty and unknown paths go home', () {
      for (final name in [null, '', '/', '/foo', '/chart', '/chart/A/B']) {
        expect(AppRoute.parse(name), const HomeRoute(), reason: '$name');
      }
    });

    test('chart route defaults to the 1d interval', () {
      expect(
        AppRoute.parse('/chart/BTCUSDT'),
        const ChartRoute('BTCUSDT', '1d'),
      );
    });

    test('reads a known interval from the query', () {
      expect(
        AppRoute.parse('/chart/ETHUSDT?interval=4h'),
        const ChartRoute('ETHUSDT', '4h'),
      );
    });

    test('unknown interval falls back to 1d; symbol is upper-cased', () {
      expect(
        AppRoute.parse('/chart/btcusdt?interval=9x'),
        const ChartRoute('BTCUSDT', '1d'),
      );
    });

    test('a trailing slash is ignored', () {
      expect(
        AppRoute.parse('/chart/SOLUSDT/'),
        const ChartRoute('SOLUSDT', '1d'),
      );
    });

    test('invalid symbols go home', () {
      for (final name in [
        '/chart/BTC%2FUSDT',
        '/chart/BTC-USDT',
        '/chart/%20',
        '/chart/${'A' * 21}',
      ]) {
        expect(AppRoute.parse(name), const HomeRoute(), reason: name);
      }
    });

    test('the alert list', () {
      expect(AppRoute.parse('/alerts'), const AlertsRoute());
      expect(AppRoute.parse('/alerts/'), const AlertsRoute());
      expect(const AlertsRoute().location, '/alerts');
      for (final name in ['/alert', '/alerts/x', '/alertsx']) {
        expect(AppRoute.parse(name), const HomeRoute(), reason: name);
      }
    });
  });

  group('location', () {
    test('home is the root', () {
      expect(const HomeRoute().location, '/');
    });

    test('chart location carries symbol and interval', () {
      expect(
        const ChartRoute('BTCUSDT', '4h').location,
        '/chart/BTCUSDT?interval=4h',
      );
    });

    test('parse(location) round-trips every interval', () {
      for (final interval in ChartRoute.intervals) {
        final route = ChartRoute('ADAUSDT', interval);
        expect(AppRoute.parse(route.location), route);
      }
    });
  });

  // 018 research D12: ChartRoute holds a listing key; Binance spot keeps the
  // old form, the other markets use /chart/<market id>/<encoded symbol>.
  group('chart routes of other markets', () {
    test('the location names the market and encodes the symbol', () {
      expect(const ChartRoute('bybit-spot:KASUSDT', '4h').location,
          '/chart/bybit-spot/KASUSDT?interval=4h');
      expect(const ChartRoute('hyperliquid-spot:HYPE/USDC').location,
          '/chart/hyperliquid-spot/HYPE%2FUSDC?interval=1d');
      expect(const ChartRoute('hyperliquid-perpetual:kPEPE', '15m').location,
          '/chart/hyperliquid-perpetual/kPEPE?interval=15m');
      expect(const ChartRoute('coinbase-spot:BTC-USD', '1w').location,
          '/chart/coinbase-spot/BTC-USD?interval=1w');
    });

    test('parse reads the market form back to the listing key', () {
      expect(AppRoute.parse('/chart/bybit-perpetual/BTCUSDT?interval=1h'),
          const ChartRoute('bybit-perpetual:BTCUSDT', '1h'));
      expect(AppRoute.parse('/chart/hyperliquid-spot/HYPE%2FUSDC'),
          const ChartRoute('hyperliquid-spot:HYPE/USDC', '1d'));
      expect(AppRoute.parse('/chart/coinbase-spot/BTC-USD/'),
          const ChartRoute('coinbase-spot:BTC-USD', '1d'));
    });

    test('a Hyperliquid symbol keeps its case', () {
      expect(AppRoute.parse('/chart/hyperliquid-perpetual/kPEPE'),
          const ChartRoute('hyperliquid-perpetual:kPEPE', '1d'));
    });

    test('an unknown interval falls back to 1d', () {
      expect(AppRoute.parse('/chart/bybit-spot/KASUSDT?interval=2h'),
          const ChartRoute('bybit-spot:KASUSDT', '1d'));
    });

    test('an invalid market or symbol goes home', () {
      for (final name in [
        '/chart/nope/BTCUSDT',
        '/chart/binance-spot/BTCUSDT',
        '/chart/bybit-spot/kasusdt',
        '/chart/bybit-spot/%20',
        '/chart/coinbase-spot/BTCUSD',
        '/chart/hyperliquid-spot/HYPE',
        '/chart/hyperliquid-spot/HYPE/USDC',
        '/chart/bybit-spot/KASUSDT/X',
      ]) {
        expect(AppRoute.parse(name), const HomeRoute(), reason: name);
      }
    });

    test('parse(location) round-trips every market and interval', () {
      for (final key in [
        'BTCUSDT',
        'bybit-spot:KASUSDT',
        'bybit-perpetual:AAVEPERP',
        'hyperliquid-spot:HYPE/USDC',
        'hyperliquid-perpetual:kPEPE',
        'coinbase-spot:BTC-USD',
      ]) {
        for (final interval in ChartRoute.intervals) {
          final route = ChartRoute(key, interval);
          expect(AppRoute.parse(route.location), route, reason: route.location);
        }
      }
    });
  });
}
