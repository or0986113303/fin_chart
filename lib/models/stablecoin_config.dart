/// How the stablecoin sub-pane shows a day (024 data-model.md
/// "StablecoinForm"): issuance up and redemption down, or the net change.
enum StablecoinForm { issuedRedeemed, net }

/// User settings for the stablecoin sub-chart (024 data-model.md
/// "StablecoinConfig"): on or off and its form; the values come from
/// on-chain data.
class StablecoinConfig {
  const StablecoinConfig({
    this.enabled = false,
    this.form = StablecoinForm.issuedRedeemed,
  });

  /// The config stored by [toJson]; an unknown form reads as the default
  /// form. A non-bool `enabled` throws, so the setup is unreadable.
  factory StablecoinConfig.fromJson(Map<String, dynamic> json) {
    final form = json['form'];
    return StablecoinConfig(
      enabled: json['enabled'] as bool? ?? false,
      form: (form is String ? StablecoinForm.values.asNameMap()[form] : null) ??
          StablecoinForm.issuedRedeemed,
    );
  }

  /// Hidden by default, issuance and redemption when shown.
  static const StablecoinConfig defaults = StablecoinConfig();

  final bool enabled;
  final StablecoinForm form;

  /// There are no numeric parameters to check.
  bool get isValid => true;

  StablecoinConfig copyWith({bool? enabled, StablecoinForm? form}) {
    return StablecoinConfig(
      enabled: enabled ?? this.enabled,
      form: form ?? this.form,
    );
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'form': form.name};

  @override
  bool operator ==(Object other) =>
      other is StablecoinConfig &&
      other.enabled == enabled &&
      other.form == form;

  @override
  int get hashCode => Object.hash(enabled, form);

  @override
  String toString() => 'StablecoinConfig(enabled: $enabled, form: $form)';
}
