/// User settings for the volume delta sub-chart (taker buy minus taker sell
/// volume per candle).
class DeltaConfig {
  const DeltaConfig({this.enabled = false});

  factory DeltaConfig.fromJson(Map<String, dynamic> json) {
    return DeltaConfig(enabled: json['enabled'] as bool? ?? false);
  }

  /// Hidden by default.
  static const DeltaConfig defaults = DeltaConfig();

  final bool enabled;

  bool get isValid => true;

  String get label => 'Delta';

  DeltaConfig copyWith({bool? enabled}) {
    return DeltaConfig(enabled: enabled ?? this.enabled);
  }

  Map<String, dynamic> toJson() => {'enabled': enabled};

  @override
  bool operator ==(Object other) =>
      other is DeltaConfig && other.enabled == enabled;

  @override
  int get hashCode => enabled.hashCode;

  @override
  String toString() => 'DeltaConfig(enabled: $enabled)';
}
