/// User settings for the MACD sub-chart.
class MacdConfig {
  const MacdConfig({
    this.enabled = false,
    this.fast = 12,
    this.slow = 26,
    this.signal = 9,
  });

  factory MacdConfig.fromJson(Map<String, dynamic> json) {
    return MacdConfig(
      enabled: json['enabled'] as bool? ?? false,
      fast: json['fast'] as int? ?? 12,
      slow: json['slow'] as int? ?? 26,
      signal: json['signal'] as int? ?? 9,
    );
  }

  /// Hidden by default with the standard 12 / 26 / 9 parameters.
  static const MacdConfig defaults = MacdConfig();

  static const int minPeriod = 1;
  static const int maxPeriod = 999;

  static const int macdColor = 0xFF2962FF;
  static const int signalColor = 0xFFFF6D00;

  final bool enabled;
  final int fast;
  final int slow;
  final int signal;

  /// Periods are in range and fast is shorter than slow.
  bool get isValid =>
      _inRange(fast) && _inRange(slow) && _inRange(signal) && fast < slow;

  String get label => 'MACD($fast, $slow, $signal)';

  static bool _inRange(int v) => v >= minPeriod && v <= maxPeriod;

  MacdConfig copyWith({bool? enabled, int? fast, int? slow, int? signal}) {
    return MacdConfig(
      enabled: enabled ?? this.enabled,
      fast: fast ?? this.fast,
      slow: slow ?? this.slow,
      signal: signal ?? this.signal,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'fast': fast,
        'slow': slow,
        'signal': signal,
      };

  @override
  bool operator ==(Object other) =>
      other is MacdConfig &&
      other.enabled == enabled &&
      other.fast == fast &&
      other.slow == slow &&
      other.signal == signal;

  @override
  int get hashCode => Object.hash(enabled, fast, slow, signal);

  @override
  String toString() => 'MacdConfig($label, enabled: $enabled)';
}
