/// User settings for the RSI sub-chart.
class RsiConfig {
  const RsiConfig({this.enabled = false, this.period = 14});

  factory RsiConfig.fromJson(Map<String, dynamic> json) {
    return RsiConfig(
      enabled: json['enabled'] as bool? ?? false,
      period: json['period'] as int? ?? 14,
    );
  }

  /// Hidden by default with the standard 14 period.
  static const RsiConfig defaults = RsiConfig();

  static const int minPeriod = 2;
  static const int maxPeriod = 999;

  /// Reference levels drawn on the sub-chart.
  static const double overbought = 70;
  static const double oversold = 30;

  static const int lineColor = 0xFFAB47BC;

  final bool enabled;
  final int period;

  bool get isValid => period >= minPeriod && period <= maxPeriod;

  String get label => 'RSI($period)';

  RsiConfig copyWith({bool? enabled, int? period}) {
    return RsiConfig(
      enabled: enabled ?? this.enabled,
      period: period ?? this.period,
    );
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'period': period};

  @override
  bool operator ==(Object other) =>
      other is RsiConfig && other.enabled == enabled && other.period == period;

  @override
  int get hashCode => Object.hash(enabled, period);

  @override
  String toString() => 'RsiConfig($label, enabled: $enabled)';
}
