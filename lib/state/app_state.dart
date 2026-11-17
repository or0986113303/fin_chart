import 'package:flutter/foundation.dart';

import '../data/settings_store.dart';
import '../models/indicator_config.dart';

/// App 狀態：自選商品清單與均線指標設定，變更後自動保存。
class AppState extends ChangeNotifier {
  AppState(this._store);

  static const List<String> defaultWatchlist = ['BTCUSDT', 'ETHUSDT'];

  final SettingsStore _store;

  List<String> _watchlist = List.of(defaultWatchlist);
  List<IndicatorConfig> _indicators = List.of(IndicatorConfig.defaults);

  List<String> get watchlist => List.unmodifiable(_watchlist);
  List<IndicatorConfig> get indicators => List.unmodifiable(_indicators);

  Future<void> load() async {
    _watchlist = await _store.loadWatchlist() ?? List.of(defaultWatchlist);
    _indicators =
        await _store.loadIndicators() ?? List.of(IndicatorConfig.defaults);
    notifyListeners();
  }

  /// 加入自選商品。代碼會轉成大寫；空白或重複時回傳 false。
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

  /// 新增均線。週期超出範圍或同類型同週期已存在時回傳 false。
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
