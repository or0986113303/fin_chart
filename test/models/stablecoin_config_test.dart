import 'package:fin_chart/models/stablecoin_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stablecoin sub-pane setting (024 data-model.md "StablecoinConfig").
void main() {
  test('off by default, issued / redeemed form', () {
    expect(StablecoinConfig.defaults.enabled, isFalse);
    expect(StablecoinConfig.defaults.form, StablecoinForm.issuedRedeemed);
    expect(StablecoinConfig.defaults.isValid, isTrue);
  });

  test('copyWith and equality', () {
    const on = StablecoinConfig(enabled: true);
    expect(StablecoinConfig.defaults.copyWith(enabled: true), on);
    expect(on.copyWith(form: StablecoinForm.net),
        const StablecoinConfig(enabled: true, form: StablecoinForm.net));
    expect(on.copyWith(), on);
    expect(on, isNot(StablecoinConfig.defaults));
    expect(on.hashCode, const StablecoinConfig(enabled: true).hashCode);
  });

  test('JSON round trip', () {
    const config = StablecoinConfig(enabled: true, form: StablecoinForm.net);
    expect(config.toJson(), {'enabled': true, 'form': 'net'});
    expect(StablecoinConfig.fromJson(config.toJson()), config);
    expect(StablecoinConfig.fromJson(StablecoinConfig.defaults.toJson()),
        StablecoinConfig.defaults);
  });

  test('missing or unknown members take the defaults', () {
    expect(StablecoinConfig.fromJson(const {}), StablecoinConfig.defaults);
    expect(
      StablecoinConfig.fromJson(const {'enabled': true, 'form': 'bars'}),
      const StablecoinConfig(enabled: true),
    );
    expect(
      StablecoinConfig.fromJson(const {'enabled': true, 'form': 3}),
      const StablecoinConfig(enabled: true),
    );
  });

  test('a non-bool enabled is unreadable', () {
    expect(() => StablecoinConfig.fromJson(const {'enabled': 'yes'}),
        throwsA(isA<TypeError>()));
  });
}
