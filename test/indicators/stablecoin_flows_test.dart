import 'package:fin_chart/indicators/stablecoin_flows.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/stablecoin.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_onchain_repository.dart';

/// Alignment, latest day, bars and axis range of 024 (contract A1-A3, P3,
/// P5).
void main() {
  Candle candle(DateTime time) => Candle(
        time: time,
        open: 1,
        high: 1,
        low: 1,
        close: 1,
        volume: 1,
      );

  StablecoinFlow flow(double issued, double redeemed) =>
      StablecoinFlow(issued: issued, redeemed: redeemed);

  /// USDT issues 10 x day and redeems 1 a day; USDC issues 2 and redeems
  /// 5 a day; 2026-11-01 to 2026-11-20.
  final series = stablecoinSeriesOf(
    DateTime.utc(2026, 11),
    20,
    flowOf: (coin, i) => switch (coin) {
      Stablecoin.usdt => flow(10.0 * (i + 1), 1),
      Stablecoin.usdc => flow(2, 5),
    },
  );

  group('stablecoinForCandles (A1, A2)', () {
    for (final (name, step) in [
      ('15m', const Duration(minutes: 15)),
      ('1h', const Duration(hours: 1)),
      ('4h', const Duration(hours: 4)),
      ('1d', const Duration(days: 1)),
    ]) {
      test('$name candles get the flow of their UTC day', () {
        final start = DateTime.utc(2026, 11, 3);
        final candles = [
          for (var i = 0; i < 8; i++) candle(start.add(step * i))
        ];
        final values = stablecoinForCandles(candles, step, series);
        for (var i = 0; i < candles.length; i++) {
          final t = candles[i].time;
          final day = DateTime.utc(t.year, t.month, t.day);
          expect(values[Stablecoin.usdt]![i], series[Stablecoin.usdt]![day]);
          expect(values[Stablecoin.usdc]![i], series[Stablecoin.usdc]![day]);
        }
      });
    }

    test('a candle on a day without a flow gets null; lists match candles', () {
      final candles = [
        candle(DateTime.utc(2026, 10, 31)),
        candle(DateTime.utc(2026, 11, 2)),
        candle(DateTime.utc(2026, 11, 21)),
      ];
      final values =
          stablecoinForCandles(candles, const Duration(days: 1), series);
      expect(values.keys, Stablecoin.values);
      expect(values[Stablecoin.usdt], [null, flow(20, 1), null]);
      expect(values[Stablecoin.usdc], [null, flow(2, 5), null]);
    });

    test('a local-time candle counts by its UTC day', () {
      final local = DateTime.utc(2026, 11, 2, 23, 30).toLocal();
      final values = stablecoinForCandles(
          [candle(local)], const Duration(minutes: 15), series);
      expect(values[Stablecoin.usdt]!.single, flow(20, 1));
    });

    test('weekly candles sum the published days of their week', () {
      final candles = [
        candle(DateTime.utc(2026, 10, 26)), // 2026-11-01 only
        candle(DateTime.utc(2026, 11, 2)), // 2026-11-02 to 08
        candle(DateTime.utc(2026, 11, 16)), // 16 to 20 published so far
        candle(DateTime.utc(2026, 11, 23)), // nothing published
      ];
      final values =
          stablecoinForCandles(candles, const Duration(days: 7), series);
      expect(values[Stablecoin.usdt], [
        flow(10, 1),
        flow(20.0 + 30 + 40 + 50 + 60 + 70 + 80, 7),
        flow(160.0 + 170 + 180 + 190 + 200, 5),
        null,
      ]);
      expect(values[Stablecoin.usdc]![1], flow(14, 35));
    });

    test('an empty series gives null everywhere', () {
      final values = stablecoinForCandles(
        [candle(DateTime.utc(2026, 11, 2))],
        const Duration(days: 1),
        stablecoinFlows(const {}),
      );
      expect(values[Stablecoin.usdt], [null]);
      expect(values[Stablecoin.usdc], [null]);
    });
  });

  group('stablecoinLatest (A3)', () {
    test('the latest day of both coins', () {
      final latest = stablecoinLatest(series)!;
      expect(latest.day, DateTime.utc(2026, 11, 20));
      expect(latest.flows, {
        Stablecoin.usdt: flow(200, 1),
        Stablecoin.usdc: flow(2, 5),
      });
    });

    test('a coin a day ahead does not move the latest day', () {
      final ahead = {
        ...series,
        Stablecoin.usdc: {
          ...series[Stablecoin.usdc]!,
          DateTime.utc(2026, 11, 21): flow(9, 9),
        },
      };
      expect(stablecoinLatest(ahead)!.day, DateTime.utc(2026, 11, 20));
      final behind = {
        ...series,
        Stablecoin.usdt: {
          for (final MapEntry(:key, :value) in series[Stablecoin.usdt]!.entries)
            if (key.isBefore(DateTime.utc(2026, 11, 19))) key: value,
        },
      };
      expect(stablecoinLatest(behind)!.day, DateTime.utc(2026, 11, 18));
    });

    test('no common day gives null', () {
      expect(stablecoinLatest(stablecoinFlows(const {})), isNull);
      expect(
        stablecoinLatest({
          Stablecoin.usdt: {DateTime.utc(2026, 11): flow(1, 1)},
          Stablecoin.usdc: {DateTime.utc(2026, 11, 2): flow(1, 1)},
        }),
        isNull,
      );
    });
  });

  group('stablecoinBars (P3)', () {
    final values = {
      Stablecoin.usdt: [flow(100, 40), null, flow(0, 0)],
      Stablecoin.usdc: [flow(30, 80), flow(10, 0), flow(0, 0)],
    };

    test('issued / redeemed: issuance up (USDT first), redemption down', () {
      expect(stablecoinBars(values, StablecoinForm.issuedRedeemed, 0), [
        (coin: Stablecoin.usdt, from: 0.0, to: 100.0),
        (coin: Stablecoin.usdc, from: 100.0, to: 130.0),
        (coin: Stablecoin.usdt, from: 0.0, to: -40.0),
        (coin: Stablecoin.usdc, from: -40.0, to: -120.0),
      ]);
    });

    test('net: positive nets up, negative down, in coin order', () {
      expect(stablecoinBars(values, StablecoinForm.net, 0), [
        (coin: Stablecoin.usdt, from: 0.0, to: 60.0),
        (coin: Stablecoin.usdc, from: 0.0, to: -50.0),
      ]);
    });

    test('missing coins, zero days and indexes out of range give no bar', () {
      expect(stablecoinBars(values, StablecoinForm.issuedRedeemed, 1), [
        (coin: Stablecoin.usdc, from: 0.0, to: 10.0),
      ]);
      expect(stablecoinBars(values, StablecoinForm.issuedRedeemed, 2), isEmpty);
      expect(stablecoinBars(values, StablecoinForm.net, 2), isEmpty);
      expect(stablecoinBars(values, StablecoinForm.net, 9), isEmpty);
      expect(stablecoinBars(const {}, StablecoinForm.net, 0), isEmpty);
    });
  });

  group('stablecoinAxisRange (P5)', () {
    final values = {
      Stablecoin.usdt: [flow(100, 40), flow(50, 0), flow(1000, 0)],
      Stablecoin.usdc: [flow(30, 80), flow(0, 0), flow(0, 0)],
    };

    test('stacked extremes of the visible candles and zero, 8 % padding', () {
      final (lo, hi) =
          stablecoinAxisRange(values, StablecoinForm.issuedRedeemed, 0, 1);
      // Data from -120 to 130: a span of 250, padded by 20.
      expect(lo, closeTo(-140, 1e-9));
      expect(hi, closeTo(150, 1e-9));
    });

    test('the net form uses the nets', () {
      final (lo, hi) = stablecoinAxisRange(values, StablecoinForm.net, 0, 1);
      // Nets: 60 and -50 on candle 0, 50 on candle 1: -50 to 60.
      expect(lo, closeTo(-50 - 110 * 0.08, 1e-9));
      expect(hi, closeTo(60 + 110 * 0.08, 1e-9));
    });

    test('zero is always inside', () {
      final (lo, hi) = stablecoinAxisRange(values, StablecoinForm.net, 1, 2);
      expect(lo, lessThan(0));
      expect(hi, closeTo(1000 * 1.08, 1e-9));
    });

    test('without any amount (-1, 1)', () {
      expect(stablecoinAxisRange(const {}, StablecoinForm.net, 0, 5), (-1, 1));
      expect(
        stablecoinAxisRange({
          Stablecoin.usdt: [flow(0, 0)],
        }, StablecoinForm.issuedRedeemed, 0, 0),
        (-1, 1),
      );
    });
  });
}
