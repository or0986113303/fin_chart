import 'package:fin_chart/models/stablecoin.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coins, flows and the flow computation of 024 (contract S3, research D2).
void main() {
  DateTime day(int d) => DateTime.utc(2026, 11, d);

  StablecoinSupplyRow row(int d, double issued, double supply) =>
      StablecoinSupplyRow(day: day(d), issued: issued, supply: supply);

  group('Stablecoin', () {
    test('USDT then USDC, with their asset ids, symbols and colours', () {
      expect(Stablecoin.values, [Stablecoin.usdt, Stablecoin.usdc]);
      expect(Stablecoin.usdt.asset, 'usdt');
      expect(Stablecoin.usdc.asset, 'usdc');
      expect(Stablecoin.usdt.symbol, 'USDT');
      expect(Stablecoin.usdc.symbol, 'USDC');
      expect(Stablecoin.usdt.color, 0xFF4CAF50);
      expect(Stablecoin.usdc.color, 0xFF2196F3);
    });

    test('fromAsset ignores case and rejects other assets', () {
      expect(Stablecoin.fromAsset('usdt'), Stablecoin.usdt);
      expect(Stablecoin.fromAsset('USDC'), Stablecoin.usdc);
      expect(Stablecoin.fromAsset('usdt_eth'), isNull);
      expect(Stablecoin.fromAsset('btc'), isNull);
    });
  });

  group('StablecoinFlow', () {
    test('net, sum and value equality', () {
      const a = StablecoinFlow(issued: 10, redeemed: 4);
      const b = StablecoinFlow(issued: 1, redeemed: 8);
      expect(a.net, 6);
      expect(b.net, -7);
      expect(a + b, const StablecoinFlow(issued: 11, redeemed: 12));
      expect(a, const StablecoinFlow(issued: 10, redeemed: 4));
      expect(
          a.hashCode, const StablecoinFlow(issued: 10, redeemed: 4).hashCode);
      expect(a, isNot(b));
      expect(StablecoinFlow.zero.net, 0);
    });

    test('row validity: finite and not negative', () {
      expect(StablecoinSupplyRow.isValidValue(0), isTrue);
      expect(StablecoinSupplyRow.isValidValue(1e11), isTrue);
      expect(StablecoinSupplyRow.isValidValue(-1), isFalse);
      expect(StablecoinSupplyRow.isValidValue(double.nan), isFalse);
      expect(StablecoinSupplyRow.isValidValue(double.infinity), isFalse);
    });
  });

  group('stablecoinFlows (S3)', () {
    test('issued is the day creation, redeemed what the supply lost beside it',
        () {
      final series = stablecoinFlows({
        Stablecoin.usdc: [
          row(1, 50, 1000),
          row(2, 100, 1060), // +60 with 100 created: 40 destroyed
          row(3, 0, 1000), // -60 with nothing created: 60 destroyed
          row(4, 30, 1030), // +30 with 30 created: nothing destroyed
        ],
      });
      expect(series[Stablecoin.usdc], {
        day(2): const StablecoinFlow(issued: 100, redeemed: 40),
        day(3): const StablecoinFlow(issued: 0, redeemed: 60),
        day(4): const StablecoinFlow(issued: 30, redeemed: 0),
      });
      expect(series[Stablecoin.usdc]![day(2)]!.net, 60);
      expect(series[Stablecoin.usdc]![day(3)]!.net, -60);
    });

    test('the first row and a row after a gap give no flow', () {
      final series = stablecoinFlows({
        Stablecoin.usdt: [row(1, 5, 100), row(2, 5, 105), row(4, 7, 112)],
      });
      expect(series[Stablecoin.usdt]!.keys, [day(2)]);
    });

    test('a supply rising by more than the creation clamps redeemed at zero',
        () {
      // Rounding in the source (research D1: 2021-03-18).
      final series = stablecoinFlows({
        Stablecoin.usdt: [row(1, 0, 100), row(2, 10, 130)],
      });
      final flow = series[Stablecoin.usdt]![day(2)]!;
      expect(flow, const StablecoinFlow(issued: 10, redeemed: 0));
      expect(flow.net, flow.issued - flow.redeemed);
    });

    test('rows out of order are sorted; every coin has an entry', () {
      final series = stablecoinFlows({
        Stablecoin.usdt: [row(3, 0, 90), row(1, 0, 100), row(2, 0, 100)],
      });
      expect(series[Stablecoin.usdt]!.keys, [day(2), day(3)]);
      expect(series[Stablecoin.usdt]![day(3)]!.redeemed, 10);
      expect(series[Stablecoin.usdc], isEmpty);
      expect(series.keys, Stablecoin.values);
    });

    test('the result is unmodifiable', () {
      final series = stablecoinFlows({
        Stablecoin.usdt: [row(1, 0, 100), row(2, 0, 100)],
      });
      expect(() => series[Stablecoin.usdt]![day(9)] = StablecoinFlow.zero,
          throwsUnsupportedError);
      expect(() => series.remove(Stablecoin.usdt), throwsUnsupportedError);
    });
  });
}
