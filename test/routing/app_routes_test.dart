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
}
