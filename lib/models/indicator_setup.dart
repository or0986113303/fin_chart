import 'bollinger_config.dart';
import 'cvd_config.dart';
import 'delta_config.dart';
import 'holder_supply_config.dart';
import 'indicator_config.dart';
import 'macd_config.dart';
import 'mvrv_config.dart';
import 'pane_order.dart';
import 'rsi_config.dart';
import 'stablecoin_config.dart';
import 'volume_config.dart';

/// Every indicator setting of one symbol: moving averages, Bollinger Bands,
/// volume, Delta, CVD, RSI, MACD, MVRV Z-Score, stablecoin issuance and
/// redemption, coins held by holder group, and the pane order. Immutable.
final class IndicatorSetup {
  IndicatorSetup({
    List<IndicatorConfig> indicators = IndicatorConfig.defaults,
    this.bollinger = BollingerConfig.defaults,
    this.volume = VolumeConfig.defaults,
    this.delta = DeltaConfig.defaults,
    this.cvd = CvdConfig.defaults,
    this.rsi = RsiConfig.defaults,
    this.macd = MacdConfig.defaults,
    this.mvrv = MvrvConfig.defaults,
    this.stablecoins = StablecoinConfig.defaults,
    this.holders = HolderSupplyConfig.defaults,
    List<ChartPane> paneOrder = ChartPane.defaultOrder,
  })  : indicators = List.unmodifiable(indicators),
        paneOrder = List.unmodifiable(paneOrder);

  /// The app's built-in defaults.
  static final IndicatorSetup defaults = IndicatorSetup();

  /// Moving averages, sorted by period, ids unique.
  final List<IndicatorConfig> indicators;
  final BollingerConfig bollinger;
  final VolumeConfig volume;
  final DeltaConfig delta;
  final CvdConfig cvd;
  final RsiConfig rsi;
  final MacdConfig macd;

  /// The MVRV Z-Score sub-chart (012).
  final MvrvConfig mvrv;

  /// The stablecoin issuance and redemption sub-chart (024).
  final StablecoinConfig stablecoins;

  /// The coins held by holder group sub-chart, BTC and ETH (029).
  final HolderSupplyConfig holders;

  /// Top-to-bottom order of the price chart and the sub-charts.
  final List<ChartPane> paneOrder;

  IndicatorSetup copyWith({
    List<IndicatorConfig>? indicators,
    BollingerConfig? bollinger,
    VolumeConfig? volume,
    DeltaConfig? delta,
    CvdConfig? cvd,
    RsiConfig? rsi,
    MacdConfig? macd,
    MvrvConfig? mvrv,
    StablecoinConfig? stablecoins,
    HolderSupplyConfig? holders,
    List<ChartPane>? paneOrder,
  }) =>
      IndicatorSetup(
        indicators: indicators ?? this.indicators,
        bollinger: bollinger ?? this.bollinger,
        volume: volume ?? this.volume,
        delta: delta ?? this.delta,
        cvd: cvd ?? this.cvd,
        rsi: rsi ?? this.rsi,
        macd: macd ?? this.macd,
        mvrv: mvrv ?? this.mvrv,
        stablecoins: stablecoins ?? this.stablecoins,
        holders: holders ?? this.holders,
        paneOrder: paneOrder ?? this.paneOrder,
      );

  static const int _version = 1;

  /// Version 1 JSON (data-model.md "IndicatorSetup"); each member uses its
  /// config's own JSON, the pane order its pane names.
  Map<String, Object?> toJson() => {
        'v': _version,
        'indicators': [for (final i in indicators) i.toJson()],
        'bollinger': bollinger.toJson(),
        'volume': volume.toJson(),
        'delta': delta.toJson(),
        'cvd': cvd.toJson(),
        'rsi': rsi.toJson(),
        'macd': macd.toJson(),
        'mvrv': mvrv.toJson(),
        'stablecoins': stablecoins.toJson(),
        'holders': holders.toJson(),
        'paneOrder': [for (final p in paneOrder) p.name],
      };

  /// The setup stored by [toJson], or null when [json] is unreadable: not a
  /// map, another version, or a present member that is malformed or
  /// invalid. A missing member takes its default; pane types missing from
  /// the pane order are appended.
  static IndicatorSetup? fromJson(Object? json) {
    if (json is! Map<String, Object?> || json['v'] != _version) {
      return null;
    }
    try {
      final indicators = _indicators(json['indicators']);
      final paneOrder = _paneOrder(json['paneOrder']);
      final bollinger = _config(json, 'bollinger', BollingerConfig.fromJson,
          (c) => c.isValid, BollingerConfig.defaults);
      final volume = _config(json, 'volume', VolumeConfig.fromJson,
          (c) => c.isValid, VolumeConfig.defaults);
      final delta = _config(json, 'delta', DeltaConfig.fromJson,
          (c) => c.isValid, DeltaConfig.defaults);
      final cvd = _config(json, 'cvd', CvdConfig.fromJson, (c) => c.isValid,
          CvdConfig.defaults);
      final rsi = _config(json, 'rsi', RsiConfig.fromJson, (c) => c.isValid,
          RsiConfig.defaults);
      final macd = _config(json, 'macd', MacdConfig.fromJson, (c) => c.isValid,
          MacdConfig.defaults);
      final mvrv = _config(json, 'mvrv', MvrvConfig.fromJson, (c) => c.isValid,
          MvrvConfig.defaults);
      final stablecoins = _config(
          json,
          'stablecoins',
          StablecoinConfig.fromJson,
          (c) => c.isValid,
          StablecoinConfig.defaults);
      final holders = _config(json, 'holders', HolderSupplyConfig.fromJson,
          (c) => c.isValid, HolderSupplyConfig.defaults);
      if (indicators == null ||
          paneOrder == null ||
          bollinger == null ||
          volume == null ||
          delta == null ||
          cvd == null ||
          rsi == null ||
          macd == null ||
          mvrv == null ||
          stablecoins == null ||
          holders == null) {
        return null;
      }
      return IndicatorSetup(
        indicators: indicators,
        bollinger: bollinger,
        volume: volume,
        delta: delta,
        cvd: cvd,
        rsi: rsi,
        macd: macd,
        mvrv: mvrv,
        stablecoins: stablecoins,
        holders: holders,
        paneOrder: paneOrder,
      );
    } on Object {
      // A member of the wrong shape (a failed cast or unknown enum name).
      return null;
    }
  }

  /// The config stored under [key], its [fallback] when absent, or null when
  /// it is not a valid config.
  static T? _config<T>(
    Map<String, Object?> json,
    String key,
    T Function(Map<String, dynamic> json) fromJson,
    bool Function(T config) isValid,
    T fallback,
  ) {
    if (!json.containsKey(key)) {
      return fallback;
    }
    final config = fromJson(json[key]! as Map<String, dynamic>);
    return isValid(config) ? config : null;
  }

  /// Moving averages sorted by period; the defaults when [raw] is null; null
  /// for a period out of range or a repeated id.
  static List<IndicatorConfig>? _indicators(Object? raw) {
    if (raw == null) {
      return IndicatorConfig.defaults;
    }
    final list = [
      for (final e in raw as List<Object?>)
        IndicatorConfig.fromJson(e! as Map<String, dynamic>),
    ];
    final ids = {for (final i in list) i.id};
    if (ids.length != list.length ||
        list.any((i) =>
            i.period < IndicatorConfig.minPeriod ||
            i.period > IndicatorConfig.maxPeriod)) {
      return null;
    }
    return list..sort((a, b) => a.period.compareTo(b.period));
  }

  /// The pane order; the default when [raw] is null.
  static List<ChartPane>? _paneOrder(Object? raw) {
    if (raw == null) {
      return ChartPane.defaultOrder;
    }
    return parsePaneOrder([for (final n in raw as List<Object?>) n! as String]);
  }

  @override
  bool operator ==(Object other) =>
      other is IndicatorSetup &&
      _listEquals(other.indicators, indicators) &&
      other.bollinger == bollinger &&
      other.volume == volume &&
      other.delta == delta &&
      other.cvd == cvd &&
      other.rsi == rsi &&
      other.macd == macd &&
      other.mvrv == mvrv &&
      other.stablecoins == stablecoins &&
      other.holders == holders &&
      _listEquals(other.paneOrder, paneOrder);

  @override
  int get hashCode => Object.hash(
        Object.hashAll(indicators),
        bollinger,
        volume,
        delta,
        cvd,
        rsi,
        macd,
        mvrv,
        stablecoins,
        holders,
        Object.hashAll(paneOrder),
      );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
