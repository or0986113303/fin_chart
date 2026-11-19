/// User settings for Bollinger Bands drawn on the price chart.
class BollingerConfig {
  const BollingerConfig({
    this.enabled = false,
    this.period = 20,
    this.multiplier = 2,
  });

  factory BollingerConfig.fromJson(Map<String, dynamic> json) {
    return BollingerConfig(
      enabled: json['enabled'] as bool? ?? false,
      period: json['period'] as int? ?? 20,
      multiplier: (json['multiplier'] as num?)?.toDouble() ?? 2,
    );
  }

  /// Hidden by default with the standard 20 period and 2 standard deviations.
  static const BollingerConfig defaults = BollingerConfig();

  static const int minPeriod = 2;
  static const int maxPeriod = 999;
  static const double minMultiplier = 0.1;
  static const double maxMultiplier = 10;

  static const int color = 0xFF26C6DA;

  final bool enabled;
  final int period;

  /// Number of standard deviations between the middle and outer bands.
  final double multiplier;

  bool get isValid =>
      period >= minPeriod &&
      period <= maxPeriod &&
      multiplier >= minMultiplier &&
      multiplier <= maxMultiplier;

  String get label => 'BB($period, ${formatMultiplier(multiplier)})';

  /// Drops trailing zeros: 2.0 -> "2", 2.50 -> "2.5".
  static String formatMultiplier(double value) {
    final text = value.toStringAsFixed(2);
    return text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  BollingerConfig copyWith({bool? enabled, int? period, double? multiplier}) {
    return BollingerConfig(
      enabled: enabled ?? this.enabled,
      period: period ?? this.period,
      multiplier: multiplier ?? this.multiplier,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'period': period,
        'multiplier': multiplier,
      };

  @override
  bool operator ==(Object other) =>
      other is BollingerConfig &&
      other.enabled == enabled &&
      other.period == period &&
      other.multiplier == multiplier;

  @override
  int get hashCode => Object.hash(enabled, period, multiplier);

  @override
  String toString() => 'BollingerConfig($label, enabled: $enabled)';
}
