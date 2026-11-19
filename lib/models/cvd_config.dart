import '../indicators/volume_delta.dart';

/// User settings for the cumulative volume delta (CVD) sub-chart.
class CvdConfig {
  const CvdConfig({this.enabled = false, this.reset = CvdReset.none});

  /// Throws on an unknown reset name; the settings store then falls back to
  /// the defaults.
  factory CvdConfig.fromJson(Map<String, dynamic> json) {
    final reset = json['reset'] as String?;
    return CvdConfig(
      enabled: json['enabled'] as bool? ?? false,
      reset: reset == null ? CvdReset.none : CvdReset.values.byName(reset),
    );
  }

  /// Hidden by default, accumulating over all loaded candles.
  static const CvdConfig defaults = CvdConfig();

  /// Colour of the CVD line drawn over the delta histogram.
  static const int lineColor = 0xFFFFCA28;

  final bool enabled;
  final CvdReset reset;

  bool get isValid => true;

  String get label => switch (reset) {
        CvdReset.none => 'CVD',
        CvdReset.daily => 'CVD（每日）',
        CvdReset.weekly => 'CVD（每週）',
      };

  CvdConfig copyWith({bool? enabled, CvdReset? reset}) {
    return CvdConfig(
      enabled: enabled ?? this.enabled,
      reset: reset ?? this.reset,
    );
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'reset': reset.name};

  @override
  bool operator ==(Object other) =>
      other is CvdConfig && other.enabled == enabled && other.reset == reset;

  @override
  int get hashCode => Object.hash(enabled, reset);

  @override
  String toString() => 'CvdConfig($label, enabled: $enabled)';
}
