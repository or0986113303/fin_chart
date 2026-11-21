import 'package:flutter/foundation.dart';

import '../data/settings_store.dart';
import '../models/app_language.dart';
import '../models/bollinger_config.dart';
import '../models/cvd_config.dart';
import '../models/delta_config.dart';
import '../models/indicator_config.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';

/// App state: watchlist, price-chart indicators (moving averages, Bollinger
/// Bands), sub-chart settings (volume, delta, CVD, RSI, MACD), pane order
/// and the interface language.
/// Every change is persisted automatically.
class AppState extends ChangeNotifier {
  AppState(this._store);

  static const List<String> defaultWatchlist = ['BTCUSDT', 'ETHUSDT'];

  final SettingsStore _store;

  List<String> _watchlist = List.of(defaultWatchlist);
  List<IndicatorConfig> _indicators = List.of(IndicatorConfig.defaults);

  List<String> get watchlist => List.unmodifiable(_watchlist);
  List<IndicatorConfig> get indicators => List.unmodifiable(_indicators);

  MacdConfig _macd = MacdConfig.defaults;
  MacdConfig get macd => _macd;

  RsiConfig _rsi = RsiConfig.defaults;
  RsiConfig get rsi => _rsi;

  VolumeConfig _volume = VolumeConfig.defaults;
  VolumeConfig get volume => _volume;

  BollingerConfig _bollinger = BollingerConfig.defaults;
  BollingerConfig get bollinger => _bollinger;

  DeltaConfig _delta = DeltaConfig.defaults;
  DeltaConfig get delta => _delta;

  CvdConfig _cvd = CvdConfig.defaults;
  CvdConfig get cvd => _cvd;

  AppLanguage _language = AppLanguage.defaultLanguage;

  /// The interface language; follows only this setting, never the device.
  AppLanguage get language => _language;

  /// Always returns true: every [AppLanguage] is valid. An unchanged value
  /// neither notifies nor writes.
  Future<bool> setLanguage(AppLanguage language) async {
    if (language == _language) {
      return true;
    }
    _language = language;
    notifyListeners();
    await _store.saveLanguage(_language);
    return true;
  }

  List<ChartPane> _paneOrder = ChartPane.defaultOrder;

  /// Top-to-bottom order of the price chart and the sub-charts.
  List<ChartPane> get paneOrder => List.unmodifiable(_paneOrder);

  /// Moves [pane] up (negative [step]) or down. Returns false when it is
  /// already at that end.
  Future<bool> movePaneBy(ChartPane pane, int step) async {
    final next = movePane(_paneOrder, pane, step);
    if (next == null) {
      return false;
    }
    return setPaneOrder(next);
  }

  /// Replaces the whole pane order. Returns false unless [order] lists every
  /// pane exactly once.
  Future<bool> setPaneOrder(List<ChartPane> order) async {
    if (!isValidPaneOrder(order)) {
      return false;
    }
    if (listEquals(order, _paneOrder)) {
      return true;
    }
    _paneOrder = List.unmodifiable(order);
    notifyListeners();
    await _store.savePaneOrder(_paneOrder);
    return true;
  }

  Future<void> load() async {
    _watchlist = await _store.loadWatchlist() ?? List.of(defaultWatchlist);
    _indicators =
        await _store.loadIndicators() ?? List.of(IndicatorConfig.defaults);
    _macd = await _store.loadMacd() ?? MacdConfig.defaults;
    _rsi = await _store.loadRsi() ?? RsiConfig.defaults;
    _volume = await _store.loadVolume() ?? VolumeConfig.defaults;
    _bollinger = await _store.loadBollinger() ?? BollingerConfig.defaults;
    _delta = await _store.loadDelta() ?? DeltaConfig.defaults;
    _cvd = await _store.loadCvd() ?? CvdConfig.defaults;
    _paneOrder = await _store.loadPaneOrder() ?? ChartPane.defaultOrder;
    _language = await _store.loadLanguage() ?? AppLanguage.defaultLanguage;
    notifyListeners();
  }

  /// Replaces the volume delta settings.
  Future<bool> setDelta(DeltaConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _delta) {
      return true;
    }
    _delta = config;
    notifyListeners();
    await _store.saveDelta(_delta);
    return true;
  }

  /// Replaces the cumulative volume delta settings.
  Future<bool> setCvd(CvdConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _cvd) {
      return true;
    }
    _cvd = config;
    notifyListeners();
    await _store.saveCvd(_cvd);
    return true;
  }

  /// Replaces the Bollinger Bands settings. Returns false (and keeps the old
  /// settings) when [config] is invalid.
  Future<bool> setBollinger(BollingerConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _bollinger) {
      return true;
    }
    _bollinger = config;
    notifyListeners();
    await _store.saveBollinger(_bollinger);
    return true;
  }

  /// Adds a symbol to the watchlist, upper-cased. Returns false when the
  /// symbol is blank or already present.
  Future<bool> addSymbol(String symbol) async {
    final s = symbol.trim().toUpperCase();
    if (s.isEmpty || _watchlist.contains(s)) {
      return false;
    }
    _watchlist = [..._watchlist, s];
    notifyListeners();
    await _store.saveWatchlist(_watchlist);
    return true;
  }

  Future<void> removeSymbol(String symbol) async {
    if (!_watchlist.contains(symbol)) {
      return;
    }
    _watchlist = [..._watchlist]..remove(symbol);
    notifyListeners();
    await _store.saveWatchlist(_watchlist);
  }

  /// Adds a moving average, keeping the list sorted by period. Returns false
  /// when the period is out of range or the same type and period already
  /// exists.
  Future<bool> addIndicator(IndicatorConfig config) async {
    if (config.period < IndicatorConfig.minPeriod ||
        config.period > IndicatorConfig.maxPeriod ||
        _indicators.any((i) => i.id == config.id)) {
      return false;
    }
    _indicators = [..._indicators, config]
      ..sort((a, b) => a.period.compareTo(b.period));
    notifyListeners();
    await _store.saveIndicators(_indicators);
    return true;
  }

  /// Replaces the MACD settings. Returns false (and keeps the old settings)
  /// when [config] is invalid.
  Future<bool> setMacd(MacdConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _macd) {
      return true;
    }
    _macd = config;
    notifyListeners();
    await _store.saveMacd(_macd);
    return true;
  }

  /// Replaces the RSI settings. Returns false (and keeps the old settings)
  /// when [config] is invalid.
  Future<bool> setRsi(RsiConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _rsi) {
      return true;
    }
    _rsi = config;
    notifyListeners();
    await _store.saveRsi(_rsi);
    return true;
  }

  /// Replaces the volume settings. Returns false (and keeps the old settings)
  /// when [config] is invalid.
  Future<bool> setVolume(VolumeConfig config) async {
    if (!config.isValid) {
      return false;
    }
    if (config == _volume) {
      return true;
    }
    _volume = config;
    notifyListeners();
    await _store.saveVolume(_volume);
    return true;
  }

  Future<void> removeIndicator(String id) async {
    final next = [
      for (final i in _indicators)
        if (i.id != id) i,
    ];
    if (next.length == _indicators.length) {
      return;
    }
    _indicators = next;
    notifyListeners();
    await _store.saveIndicators(_indicators);
  }
}
