import 'holder_supply.dart';

/// User settings for the holder sub-chart (029 data-model.md
/// "HolderSupplyConfig"): on or off and its form; the values come from
/// on-chain data.
class HolderSupplyConfig {
  const HolderSupplyConfig({
    this.enabled = false,
    this.form = HolderForm.holdingTime,
  });

  /// The config stored by [toJson]; an unknown form reads as the default
  /// form. A non-bool `enabled` throws, so the setup is unreadable.
  factory HolderSupplyConfig.fromJson(Map<String, dynamic> json) {
    final form = json['form'];
    return HolderSupplyConfig(
      enabled: json['enabled'] as bool? ?? false,
      form: (form is String ? HolderForm.values.asNameMap()[form] : null) ??
          HolderForm.holdingTime,
    );
  }

  /// Hidden by default, by holding time when shown.
  static const HolderSupplyConfig defaults = HolderSupplyConfig();

  final bool enabled;
  final HolderForm form;

  /// There are no numeric parameters to check.
  bool get isValid => true;

  HolderSupplyConfig copyWith({bool? enabled, HolderForm? form}) {
    return HolderSupplyConfig(
      enabled: enabled ?? this.enabled,
      form: form ?? this.form,
    );
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'form': form.name};

  @override
  bool operator ==(Object other) =>
      other is HolderSupplyConfig &&
      other.enabled == enabled &&
      other.form == form;

  @override
  int get hashCode => Object.hash(enabled, form);

  @override
  String toString() => 'HolderSupplyConfig(enabled: $enabled, form: $form)';
}
