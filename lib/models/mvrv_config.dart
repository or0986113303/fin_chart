/// User settings for the MVRV Z-Score sub-chart (012 data-model.md
/// "MvrvConfig"): on or off; the values come from on-chain data.
class MvrvConfig {
  const MvrvConfig({this.enabled = false});

  factory MvrvConfig.fromJson(Map<String, dynamic> json) {
    return MvrvConfig(enabled: json['enabled'] as bool? ?? false);
  }

  /// Hidden by default.
  static const MvrvConfig defaults = MvrvConfig();

  /// The upper zone (BTC only) and the lower zone of the sub-chart.
  static const double upperZone = 7;
  static const double lowerZone = 0;

  /// Colour of the Z-Score line (ARGB).
  static const int color = 0xFFFFA726;

  final bool enabled;

  bool get isValid => true;

  /// An indicator abbreviation; not translated.
  String get label => 'MVRV Z';

  MvrvConfig copyWith({bool? enabled}) {
    return MvrvConfig(enabled: enabled ?? this.enabled);
  }

  Map<String, dynamic> toJson() => {'enabled': enabled};

  @override
  bool operator ==(Object other) =>
      other is MvrvConfig && other.enabled == enabled;

  @override
  int get hashCode => enabled.hashCode;

  @override
  String toString() => 'MvrvConfig(enabled: $enabled)';
}
