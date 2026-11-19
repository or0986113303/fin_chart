/// User settings for the volume sub-chart: bars plus a moving average line.
class VolumeConfig {
  const VolumeConfig({this.enabled = false, this.maPeriod = 20});

  factory VolumeConfig.fromJson(Map<String, dynamic> json) {
    return VolumeConfig(
      enabled: json['enabled'] as bool? ?? false,
      maPeriod: json['maPeriod'] as int? ?? 20,
    );
  }

  /// Hidden by default with a 20-period volume average.
  static const VolumeConfig defaults = VolumeConfig();

  static const int minPeriod = 2;
  static const int maxPeriod = 999;

  static const int maColor = 0xFF42A5F5;

  final bool enabled;
  final int maPeriod;

  bool get isValid => maPeriod >= minPeriod && maPeriod <= maxPeriod;

  String get maLabel => 'MA$maPeriod';

  VolumeConfig copyWith({bool? enabled, int? maPeriod}) {
    return VolumeConfig(
      enabled: enabled ?? this.enabled,
      maPeriod: maPeriod ?? this.maPeriod,
    );
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'maPeriod': maPeriod};

  @override
  bool operator ==(Object other) =>
      other is VolumeConfig &&
      other.enabled == enabled &&
      other.maPeriod == maPeriod;

  @override
  int get hashCode => Object.hash(enabled, maPeriod);

  @override
  String toString() => 'VolumeConfig($maLabel, enabled: $enabled)';
}
