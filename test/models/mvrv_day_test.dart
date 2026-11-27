import 'package:fin_chart/models/mvrv_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MvrvDay', () {
    test('realized value is market value over MVRV', () {
      final day = MvrvDay(
        day: DateTime.utc(2024, 11, 25),
        marketValue: 1200,
        mvrv: 1.5,
      );
      expect(day.realizedValue, 800);
    });

    test('valid values are finite and above zero', () {
      expect(MvrvDay.isValidValue(1), isTrue);
      expect(MvrvDay.isValidValue(0), isFalse);
      expect(MvrvDay.isValidValue(-1), isFalse);
      expect(MvrvDay.isValidValue(double.nan), isFalse);
      expect(MvrvDay.isValidValue(double.infinity), isFalse);
    });
  });

  group('baseAssetOf', () {
    test('removes the longest quote currency and lower-cases the rest', () {
      expect(baseAssetOf('BTCUSDT'), 'btc');
      expect(baseAssetOf('ETHBTC'), 'eth');
      expect(baseAssetOf('BTCFDUSD'), 'btc');
      expect(baseAssetOf('WBTCBTC'), 'wbtc');
      expect(baseAssetOf('ETHUSDC'), 'eth');
      expect(baseAssetOf('btcusdt'), 'btc');
    });

    test('nothing left or no known quote currency gives null', () {
      expect(baseAssetOf('USDT'), isNull);
      expect(baseAssetOf('BTCXYZ'), isNull);
      expect(baseAssetOf(''), isNull);
    });

    test('BTC is the only asset with the upper zone', () {
      expect(mvrvUpperZoneAsset, 'btc');
      expect(baseAssetOf('BTCUSDT'), mvrvUpperZoneAsset);
    });
  });
}
