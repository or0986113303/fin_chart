import 'package:fin_chart/models/holder_supply.dart';
import 'package:fin_chart/models/holder_supply_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// The holder sub-pane setting (029 data-model.md "HolderSupplyConfig").
void main() {
  test('off by default, holding-time form', () {
    expect(HolderSupplyConfig.defaults.enabled, isFalse);
    expect(HolderSupplyConfig.defaults.form, HolderForm.holdingTime);
  });

  test('copyWith and equality', () {
    const on = HolderSupplyConfig(enabled: true);
    expect(HolderSupplyConfig.defaults.copyWith(enabled: true), on);
    expect(
      on.copyWith(form: HolderForm.holdingAmount),
      const HolderSupplyConfig(enabled: true, form: HolderForm.holdingAmount),
    );
    expect(on.copyWith(), on);
    expect(on, isNot(HolderSupplyConfig.defaults));
    expect(on.hashCode, const HolderSupplyConfig(enabled: true).hashCode);
  });

  test('JSON round trip', () {
    const config =
        HolderSupplyConfig(enabled: true, form: HolderForm.holdingAmount);
    expect(config.toJson(), {'enabled': true, 'form': 'holdingAmount'});
    expect(HolderSupplyConfig.fromJson(config.toJson()), config);
    expect(HolderSupplyConfig.fromJson(HolderSupplyConfig.defaults.toJson()),
        HolderSupplyConfig.defaults);
  });

  test('missing or unknown members take the defaults', () {
    expect(HolderSupplyConfig.fromJson(const {}), HolderSupplyConfig.defaults);
    expect(
      HolderSupplyConfig.fromJson(const {'enabled': true, 'form': 'bars'}),
      const HolderSupplyConfig(enabled: true),
    );
    expect(
      HolderSupplyConfig.fromJson(const {'enabled': true, 'form': 3}),
      const HolderSupplyConfig(enabled: true),
    );
  });

  test('a non-bool enabled is unreadable', () {
    expect(() => HolderSupplyConfig.fromJson(const {'enabled': 'yes'}),
        throwsA(isA<TypeError>()));
  });
}
