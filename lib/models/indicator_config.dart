/// Moving average type: simple (SMA) or exponential (EMA).
enum MaType { sma, ema }

/// Settings of one user-defined moving average.
class IndicatorConfig {
  const IndicatorConfig({
    required this.type,
    required this.period,
    required this.colorValue,
  });

  factory IndicatorConfig.fromJson(Map<String, dynamic> json) {
    return IndicatorConfig(
      type: MaType.values.byName(json['type'] as String),
      period: json['period'] as int,
      colorValue: json['color'] as int,
    );
  }

  /// Default moving averages: MA100 and MA200.
  static const List<IndicatorConfig> defaults = [
    IndicatorConfig(type: MaType.sma, period: 100, colorValue: 0xFFFF9800),
    IndicatorConfig(type: MaType.sma, period: 200, colorValue: 0xFF2196F3),
  ];

  /// Selectable line colors (ARGB).
  static const List<int> palette = [
    0xFFFF9800,
    0xFF2196F3,
    0xFFE91E63,
    0xFF4CAF50,
    0xFFFFEB3B,
    0xFF9C27B0,
    0xFF00BCD4,
    0xFFFFFFFF,
  ];

  static const int minPeriod = 2;
  static const int maxPeriod = 999;

  final MaType type;
  final int period;

  /// ARGB color value, e.g. 0xFFFF9800.
  final int colorValue;

  String get id => '${type.name}-$period';

  String get label => '${type == MaType.sma ? 'MA' : 'EMA'}$period';

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'period': period,
        'color': colorValue,
      };

  @override
  bool operator ==(Object other) =>
      other is IndicatorConfig &&
      other.type == type &&
      other.period == period &&
      other.colorValue == colorValue;

  @override
  int get hashCode => Object.hash(type, period, colorValue);

  @override
  String toString() => 'IndicatorConfig($label)';
}
