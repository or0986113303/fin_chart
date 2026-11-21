import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_language.dart';
import '../models/bollinger_config.dart';
import '../models/cvd_config.dart';
import '../models/delta_config.dart';
import '../models/indicator_config.dart';
import '../models/macd_config.dart';
import '../models/pane_order.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';

/// Saves the watchlist and indicator settings with SharedPreferences.
class SettingsStore {
  static const String _watchlistKey = 'watchlist';
  static const String _indicatorsKey = 'indicators';
  static const String _macdKey = 'macd';
  static const String _rsiKey = 'rsi';
  static const String _volumeKey = 'volume';
  static const String _bollingerKey = 'bollinger';
  static const String _deltaKey = 'delta';
  static const String _cvdKey = 'cvd';
  static const String _paneOrderKey = 'paneOrder';
  static const String _languageKey = 'language';

  /// Returns null when nothing is saved, or the saved value is not a known
  /// language tag (or not a string at all).
  Future<AppLanguage?> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final Object? raw = prefs.get(_languageKey);
    return raw is String ? AppLanguage.fromTag(raw) : null;
  }

  /// Stores the language tag of [language].
  Future<void> saveLanguage(AppLanguage language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, language.tag);
  }

  /// Returns null when nothing is saved or the saved order is unreadable.
  Future<List<ChartPane>?> loadPaneOrder() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final names = prefs.getStringList(_paneOrderKey);
      return names == null ? null : parsePaneOrder(names);
    } catch (_) {
      // Stored under the key with another type.
      return null;
    }
  }

  Future<void> savePaneOrder(List<ChartPane> order) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_paneOrderKey, [for (final p in order) p.name]);
  }

  Future<List<String>?> loadWatchlist() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_watchlistKey);
  }

  Future<void> saveWatchlist(List<String> symbols) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_watchlistKey, symbols);
  }

  Future<List<IndicatorConfig>?> loadIndicators() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_indicatorsKey);
    if (raw == null) {
      return null;
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return [
        for (final e in list)
          IndicatorConfig.fromJson(e as Map<String, dynamic>),
      ];
    } catch (_) {
      // Corrupt data falls back to the defaults.
      return null;
    }
  }

  Future<void> saveIndicators(List<IndicatorConfig> indicators) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _indicatorsKey,
      jsonEncode([for (final i in indicators) i.toJson()]),
    );
  }

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<MacdConfig?> loadMacd() =>
      _loadConfig(_macdKey, MacdConfig.fromJson, (c) => c.isValid);

  Future<void> saveMacd(MacdConfig config) =>
      _saveJson(_macdKey, config.toJson());

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<RsiConfig?> loadRsi() =>
      _loadConfig(_rsiKey, RsiConfig.fromJson, (c) => c.isValid);

  Future<void> saveRsi(RsiConfig config) => _saveJson(_rsiKey, config.toJson());

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<VolumeConfig?> loadVolume() =>
      _loadConfig(_volumeKey, VolumeConfig.fromJson, (c) => c.isValid);

  Future<void> saveVolume(VolumeConfig config) =>
      _saveJson(_volumeKey, config.toJson());

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<BollingerConfig?> loadBollinger() =>
      _loadConfig(_bollingerKey, BollingerConfig.fromJson, (c) => c.isValid);

  Future<void> saveBollinger(BollingerConfig config) =>
      _saveJson(_bollingerKey, config.toJson());

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<DeltaConfig?> loadDelta() =>
      _loadConfig(_deltaKey, DeltaConfig.fromJson, (c) => c.isValid);

  Future<void> saveDelta(DeltaConfig config) =>
      _saveJson(_deltaKey, config.toJson());

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<CvdConfig?> loadCvd() =>
      _loadConfig(_cvdKey, CvdConfig.fromJson, (c) => c.isValid);

  Future<void> saveCvd(CvdConfig config) => _saveJson(_cvdKey, config.toJson());

  /// Decodes a JSON object stored under [key]. Missing, malformed or invalid
  /// data all yield null so callers fall back to defaults.
  Future<T?> _loadConfig<T>(
    String key,
    T Function(Map<String, dynamic> json) fromJson,
    bool Function(T config) isValid,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) {
      return null;
    }
    try {
      final config = fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return isValid(config) ? config : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveJson(String key, Map<String, dynamic> json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(json));
  }
}
