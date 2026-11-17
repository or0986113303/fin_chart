/// 均線種類：簡單移動平均（SMA）與指數移動平均（EMA）。
enum MaType { sma, ema }

/// 使用者自訂的一條均線指標設定。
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

  /// 預設指標：MA100 與 MA200。
  static const List<IndicatorConfig> defaults = [
    IndicatorConfig(type: MaType.sma, period: 100, colorValue: 0xFFFF9800),
    IndicatorConfig(type: MaType.sma, period: 200, colorValue: 0xFF2196F3),
  ];

  /// 可選的線條顏色（ARGB）。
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

  /// ARGB 顏色值，例如 0xFFFF9800。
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
