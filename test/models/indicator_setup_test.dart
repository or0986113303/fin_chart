import 'dart:convert';

import 'package:fin_chart/indicators/volume_delta.dart';
import 'package:fin_chart/models/bollinger_config.dart';
import 'package:fin_chart/models/cvd_config.dart';
import 'package:fin_chart/models/delta_config.dart';
import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/holder_supply_config.dart';
import 'package:fin_chart/models/indicator_config.dart';
import 'package:fin_chart/models/indicator_setup.dart';
import 'package:fin_chart/models/macd_config.dart';
import 'package:fin_chart/models/mvrv_config.dart';
import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:fin_chart/models/pane_order.dart';
import 'package:fin_chart/models/rsi_config.dart';
import 'package:fin_chart/models/volume_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// A setup that differs from the defaults in every member.
final IndicatorSetup custom = IndicatorSetup(
  indicators: const [
    IndicatorConfig(type: MaType.ema, period: 7, colorValue: 0xFF00BCD4),
    IndicatorConfig(type: MaType.sma, period: 60, colorValue: 0xFFE91E63),
  ],
  bollinger: const BollingerConfig(enabled: true, period: 30, multiplier: 1.5),
  volume: const VolumeConfig(enabled: true, maPeriod: 50),
  delta: const DeltaConfig(enabled: true),
  cvd: const CvdConfig(enabled: true, reset: CvdReset.weekly),
  rsi: const RsiConfig(enabled: true, period: 7),
  macd: const MacdConfig(enabled: true, fast: 8, slow: 21, signal: 5),
  mvrv: const MvrvConfig(enabled: true),
  paneOrder: const [
    ChartPane.macd,
    ChartPane.mvrv,
    ChartPane.price,
    ChartPane.volume,
    ChartPane.delta,
    ChartPane.rsi,
    ChartPane.stablecoins,
    ChartPane.holders,
  ],
);

/// [custom] through a JSON string, as SharedPreferences stores it.
Map<String, Object?> storedJson() =>
    jsonDecode(jsonEncode(custom.toJson())) as Map<String, Object?>;

void main() {
  test('defaults are the built-in settings of every indicator', () {
    final d = IndicatorSetup.defaults;
    expect(d.indicators, IndicatorConfig.defaults);
    expect(d.bollinger, BollingerConfig.defaults);
    expect(d.volume, VolumeConfig.defaults);
    expect(d.delta, DeltaConfig.defaults);
    expect(d.cvd, CvdConfig.defaults);
    expect(d.rsi, RsiConfig.defaults);
    expect(d.macd, MacdConfig.defaults);
    expect(d.paneOrder, ChartPane.defaultOrder);
  });

  test('a setup survives a JSON round trip', () {
    expect(custom.toJson()['v'], 1);
    expect(IndicatorSetup.fromJson(storedJson()), custom);
    expect(
      IndicatorSetup.fromJson(IndicatorSetup.defaults.toJson()),
      IndicatorSetup.defaults,
    );
  });

  test('a missing member takes its default', () {
    final json = storedJson()
      ..remove('rsi')
      ..remove('indicators');
    expect(
      IndicatorSetup.fromJson(json),
      custom.copyWith(
        rsi: RsiConfig.defaults,
        indicators: IndicatorConfig.defaults,
      ),
    );
    expect(IndicatorSetup.fromJson({'v': 1}), IndicatorSetup.defaults);
  });

  test('a pane order without a pane gets it appended', () {
    final json = storedJson()
      ..['paneOrder'] = ['macd', 'price', 'volume', 'rsi'];
    expect(IndicatorSetup.fromJson(json)!.paneOrder, [
      ChartPane.macd,
      ChartPane.price,
      ChartPane.volume,
      ChartPane.rsi,
      ChartPane.delta,
      ChartPane.mvrv,
      ChartPane.stablecoins,
      ChartPane.holders,
    ]);
  });

  group('MVRV Z-Score (012)', () {
    test('MvrvConfig is off by default and survives JSON', () {
      expect(MvrvConfig.defaults.enabled, isFalse);
      expect(IndicatorSetup.defaults.mvrv, MvrvConfig.defaults);
      expect(MvrvConfig.fromJson(const {'enabled': true}),
          const MvrvConfig(enabled: true));
      expect(MvrvConfig.fromJson(const {}), MvrvConfig.defaults);
      expect(const MvrvConfig(enabled: true).toJson(), {'enabled': true});
      expect(MvrvConfig.defaults.label, 'MVRV Z');
    });

    test('a stored setup without mvrv reads it as off, with the pane last', () {
      final json = storedJson()
        ..remove('mvrv')
        ..['paneOrder'] = ['macd', 'price', 'volume', 'delta', 'rsi'];
      final setup = IndicatorSetup.fromJson(json)!;
      expect(setup.mvrv, MvrvConfig.defaults);
      // MVRV Z is appended in the default order, before the later
      // stablecoin (024) and holder (029) panes.
      expect(setup.paneOrder.sublist(setup.paneOrder.length - 3),
          [ChartPane.mvrv, ChartPane.stablecoins, ChartPane.holders]);
    });

    test('an unreadable mvrv makes the setup unreadable', () {
      expect(IndicatorSetup.fromJson(storedJson()..['mvrv'] = 'on'), isNull);
    });

    test('copyWith and equality include mvrv', () {
      expect(custom.copyWith(mvrv: MvrvConfig.defaults), isNot(custom));
      expect(custom.toJson()['mvrv'], {'enabled': true});
    });
  });

  group('stablecoin issuance and redemption (024)', () {
    test('off by default and part of copyWith, equality and JSON', () {
      expect(IndicatorSetup.defaults.stablecoins, StablecoinConfig.defaults);
      const on = StablecoinConfig(enabled: true, form: StablecoinForm.net);
      final setup = custom.copyWith(stablecoins: on);
      expect(setup, isNot(custom));
      expect(setup.hashCode, isNot(custom.hashCode));
      expect(setup.stablecoins, on);
      expect(setup.toJson()['stablecoins'], {'enabled': true, 'form': 'net'});
      expect(
        IndicatorSetup.fromJson(
            jsonDecode(jsonEncode(setup.toJson())) as Map<String, Object?>),
        setup,
      );
    });

    test('a stored setup without it reads the default, with the pane last', () {
      final json = storedJson()
        ..remove('stablecoins')
        ..['paneOrder'] = ['macd', 'mvrv', 'price', 'volume', 'delta', 'rsi'];
      final setup = IndicatorSetup.fromJson(json)!;
      expect(setup.stablecoins, StablecoinConfig.defaults);
      // Appended before the later holder pane (029).
      expect(setup.paneOrder.sublist(setup.paneOrder.length - 2),
          [ChartPane.stablecoins, ChartPane.holders]);
    });

    test('an unreadable stablecoins makes the setup unreadable', () {
      expect(IndicatorSetup.fromJson(storedJson()..['stablecoins'] = 'on'),
          isNull);
      expect(
        IndicatorSetup.fromJson(
            storedJson()..['stablecoins'] = {'enabled': 'yes'}),
        isNull,
      );
    });
  });

  test('unreadable values give null', () {
    Map<String, Object?> withMember(String key, Object? value) =>
        storedJson()..[key] = value;
    final duplicate = custom.indicators.first.toJson();
    final cases = <Object?>[
      null,
      'text',
      [1, 2],
      storedJson()..['v'] = 2,
      storedJson()..remove('v'),
      withMember('rsi', {'enabled': true, 'period': 1}),
      withMember('macd', {'enabled': true, 'fast': 30, 'slow': 10}),
      withMember('bollinger', 'oops'),
      withMember('paneOrder', ['price', 'oops']),
      withMember('paneOrder', 'price'),
      withMember('indicators', [duplicate, duplicate]),
      withMember('indicators', [
        {'type': 'sma', 'period': 1, 'color': 0xFFFFFFFF},
      ]),
      withMember('indicators', 'none'),
    ];
    for (final json in cases) {
      expect(IndicatorSetup.fromJson(json), isNull, reason: '$json');
    }
  });

  test('moving averages are read back sorted by period', () {
    final json = storedJson()
      ..['indicators'] = [
        for (final i in custom.indicators.reversed) i.toJson(),
      ];
    expect(IndicatorSetup.fromJson(json)!.indicators, custom.indicators);
  });

  test('copyWith and equality compare every member', () {
    final other = custom.copyWith();
    expect(other, custom);
    expect(other.hashCode, custom.hashCode);
    expect(custom.copyWith(rsi: RsiConfig.defaults), isNot(custom));
    expect(
      custom.copyWith(paneOrder: ChartPane.defaultOrder),
      isNot(custom),
    );
    expect(
      custom.copyWith(indicators: [custom.indicators.first]),
      isNot(custom),
    );
    expect(() => custom.indicators.add(custom.indicators.first),
        throwsUnsupportedError);
  });

  group('holder supply (029)', () {
    test('off by default and part of copyWith, equality and JSON', () {
      expect(IndicatorSetup.defaults.holders, HolderSupplyConfig.defaults);
      const on =
          HolderSupplyConfig(enabled: true, form: HolderForm.holdingAmount);
      final setup = custom.copyWith(holders: on);
      expect(setup, isNot(custom));
      expect(setup.hashCode, isNot(custom.hashCode));
      expect(setup.holders, on);
      expect(setup.toJson()['holders'],
          {'enabled': true, 'form': 'holdingAmount'});
      expect(
        IndicatorSetup.fromJson(
            jsonDecode(jsonEncode(setup.toJson())) as Map<String, Object?>),
        setup,
      );
    });

    test('a stored setup without it reads the default, with the pane last', () {
      final json = storedJson()
        ..remove('holders')
        ..['paneOrder'] = [
          'macd',
          'mvrv',
          'price',
          'volume',
          'delta',
          'rsi',
          'stablecoins',
        ];
      final setup = IndicatorSetup.fromJson(json)!;
      expect(setup.holders, HolderSupplyConfig.defaults);
      expect(setup.paneOrder.last, ChartPane.holders);
    });

    test('an unreadable holders makes the setup unreadable', () {
      expect(IndicatorSetup.fromJson(storedJson()..['holders'] = 'on'), isNull);
      expect(
        IndicatorSetup.fromJson(storedJson()..['holders'] = {'enabled': 'yes'}),
        isNull,
      );
    });
  });
}
