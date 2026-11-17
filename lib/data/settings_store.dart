import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/indicator_config.dart';

/// 以 SharedPreferences 保存自選商品與指標設定。
class SettingsStore {
  static const String _watchlistKey = 'watchlist';
  static const String _indicatorsKey = 'indicators';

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
      // 資料損毀時退回預設值。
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
}
