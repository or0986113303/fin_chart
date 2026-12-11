import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_language.dart';
import '../models/bollinger_config.dart';
import '../models/cvd_config.dart';
import '../models/delta_config.dart';
import '../models/drawing.dart';
import '../models/holder_supply.dart';
import '../models/indicator_config.dart';
import '../models/indicator_setup.dart';
import '../models/list_sort.dart';
import '../models/macd_config.dart';
import '../models/pane_heights.dart';
import '../models/pane_order.dart';
import '../models/remembered_view.dart';
import '../models/rsi_config.dart';
import '../models/volume_config.dart';
import '../models/watch_group.dart';
import 'coin_icon_repository.dart';

/// Saves the watchlist and indicator settings with SharedPreferences.
class SettingsStore {
  /// [preferences] replaces `SharedPreferences.getInstance` for the coin icon
  /// keys (tests give one whose writes throw, as a full web storage does).
  SettingsStore({Future<SharedPreferences> Function()? preferences})
      : _preferences = preferences ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _preferences;

  /// The stored icon of [coin] (`coinIcon.<COIN>`, 017); null when absent,
  /// unreadable, of another version or not SVG.
  Future<String?> loadCoinIcon(String coin) async {
    try {
      final prefs = await _preferences();
      final json = _decode(prefs.get('$_coinIconPrefix$coin'));
      if (json is! Map<String, dynamic> || json['v'] != 1) {
        return null;
      }
      final svg = json['svg'];
      return svg is String && isSvg(svg) ? svg : null;
    } on Object {
      return null;
    }
  }

  /// Stores the icon of [coin]; false when the write fails (research D12).
  Future<bool> saveCoinIcon(String coin, String svg) async {
    try {
      final prefs = await _preferences();
      return await prefs.setString(
        '$_coinIconPrefix$coin',
        jsonEncode({'v': 1, 'svg': svg}),
      );
    } on Object {
      return false;
    }
  }

  /// The last failed download per coin (`coinIconMisses`), as UTC moments;
  /// empty when absent or unreadable; an entry that is not a number is left
  /// out.
  Future<Map<String, DateTime>> loadCoinIconMisses() async {
    try {
      final prefs = await _preferences();
      final json = _decode(prefs.get(_coinIconMissesKey));
      if (json is! Map<String, dynamic> || json['v'] != 1) {
        return {};
      }
      return {
        for (final MapEntry(:key, :value) in json.entries)
          if (key != 'v' && value is int)
            key: DateTime.fromMillisecondsSinceEpoch(value, isUtc: true),
      };
    } on Object {
      return {};
    }
  }

  /// Stores the misses; an empty map removes the key; false when the write
  /// fails (research D12).
  Future<bool> saveCoinIconMisses(Map<String, DateTime> misses) async {
    try {
      final prefs = await _preferences();
      if (misses.isEmpty) {
        return await prefs.remove(_coinIconMissesKey);
      }
      return await prefs.setString(
        _coinIconMissesKey,
        jsonEncode({
          'v': 1,
          for (final MapEntry(:key, :value) in misses.entries)
            key: value.millisecondsSinceEpoch,
        }),
      );
    } on Object {
      return false;
    }
  }

  static const String _coinIconPrefix = 'coinIcon.';
  static const String _coinIconMissesKey = 'coinIconMisses';

  /// The stored days of [coin] in [form] (`holders.<coin>.<form>`, 029); null
  /// when absent, unreadable, or naming another coin or form.
  Future<HolderSeries?> loadHolderSeries(
    HolderCoin coin,
    HolderForm form,
  ) async {
    try {
      final prefs = await _preferences();
      final series = HolderSeries.fromJson(
        _decode(prefs.get(_holdersKey(coin, form))),
      );
      return series != null && series.coin == coin && series.form == form
          ? series
          : null;
    } on Object {
      return null;
    }
  }

  /// Stores [series] under its coin and form; false when the write fails.
  Future<bool> saveHolderSeries(HolderSeries series) async {
    try {
      final prefs = await _preferences();
      return await prefs.setString(
        _holdersKey(series.coin, series.form),
        jsonEncode(series.toJson()),
      );
    } on Object {
      return false;
    }
  }

  /// The times of the holder requests made (`holdersRequests`, 029), as UTC
  /// moments; empty when absent or unreadable; an entry that is not an
  /// integer is left out.
  Future<List<DateTime>> loadHolderRequests() async {
    try {
      final prefs = await _preferences();
      final json = _decode(prefs.get(_holdersRequestsKey));
      if (json is! Map<String, dynamic> || json['v'] != 1) {
        return [];
      }
      final times = json['t'];
      return [
        if (times is List<dynamic>)
          for (final t in times)
            if (t is int) DateTime.fromMillisecondsSinceEpoch(t, isUtc: true),
      ];
    } on Object {
      return [];
    }
  }

  /// Stores the holder request times; false when the write fails.
  Future<bool> saveHolderRequests(List<DateTime> times) async {
    try {
      final prefs = await _preferences();
      return await prefs.setString(
        _holdersRequestsKey,
        jsonEncode({
          'v': 1,
          't': [for (final t in times) t.millisecondsSinceEpoch],
        }),
      );
    } on Object {
      return false;
    }
  }

  /// The last try per holder series (`holdersAttempts`, 029), as UTC
  /// moments; empty when absent or unreadable; an entry naming no known coin
  /// and form, or not an integer, is left out.
  Future<Map<(HolderCoin, HolderForm), DateTime>> loadHolderAttempts() async {
    try {
      final prefs = await _preferences();
      final json = _decode(prefs.get(_holdersAttemptsKey));
      if (json is! Map<String, dynamic> || json['v'] != 1) {
        return {};
      }
      final coins = HolderCoin.values.asNameMap();
      final forms = HolderForm.values.asNameMap();
      final attempts = <(HolderCoin, HolderForm), DateTime>{};
      for (final MapEntry(:key, :value) in json.entries) {
        final parts = key.split('.');
        final coin = parts.length == 2 ? coins[parts[0]] : null;
        final form = parts.length == 2 ? forms[parts[1]] : null;
        if (coin != null && form != null && value is int) {
          attempts[(coin, form)] =
              DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
        }
      }
      return attempts;
    } on Object {
      return {};
    }
  }

  /// Stores the last try per holder series; false when the write fails.
  Future<bool> saveHolderAttempts(
    Map<(HolderCoin, HolderForm), DateTime> attempts,
  ) async {
    try {
      final prefs = await _preferences();
      return await prefs.setString(
        _holdersAttemptsKey,
        jsonEncode({
          'v': 1,
          for (final MapEntry(key: (coin, form), :value) in attempts.entries)
            '${coin.name}.${form.name}': value.millisecondsSinceEpoch,
        }),
      );
    } on Object {
      return false;
    }
  }

  static String _holdersKey(HolderCoin coin, HolderForm form) =>
      'holders.${coin.name}.${form.name}';
  static const String _holdersRequestsKey = 'holdersRequests';
  static const String _holdersAttemptsKey = 'holdersAttempts';

  /// Every symbol's readable drawings (`drawings.<SYMBOL>`); an unreadable
  /// key gives no entry, an unreadable drawing inside one is skipped.
  Future<Map<String, List<Drawing>>> loadDrawings() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <String, List<Drawing>>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_drawingsPrefix) ||
          key.length == _drawingsPrefix.length) {
        continue;
      }
      final json = _decode(prefs.get(key));
      if (json is! Map<String, dynamic> || json['v'] != 1) {
        continue;
      }
      final items = json['drawings'];
      if (items is! List<dynamic>) {
        continue;
      }
      final ids = <String>{};
      final drawings = <Drawing>[
        for (final item in items)
          if (Drawing.fromJson(item) case final drawing?)
            if (ids.add(drawing.id)) drawing,
      ];
      if (drawings.isNotEmpty) {
        result[key.substring(_drawingsPrefix.length)] = drawings;
      }
    }
    return result;
  }

  /// Writes the drawings of [symbol]; an empty list removes the key.
  Future<void> saveDrawings(String symbol, List<Drawing> drawings) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_drawingsPrefix$symbol';
    if (drawings.isEmpty) {
      await prefs.remove(key);
      return;
    }
    final json = {
      'v': 1,
      'drawings': [for (final drawing in drawings) drawing.toJson()],
    };
    await prefs.setString(key, jsonEncode(json));
  }

  static const String _drawingsPrefix = 'drawings.';

  /// The style last chosen for each kind of drawing (`drawingStyles`, 013).
  /// Nothing stored, a wrong version or an unreadable value give an empty
  /// map; a kind whose value is not a map, and an unknown kind, are left out.
  Future<Map<DrawingKind, DrawingStyle>> loadDrawingStyles() async {
    final prefs = await SharedPreferences.getInstance();
    final json = _decode(prefs.get(_drawingStylesKey));
    if (json is! Map<String, dynamic> || json['v'] != 1) {
      return {};
    }
    return {
      for (final kind in DrawingKind.values)
        if (json[kind.name] case final Map<String, dynamic> style)
          kind: DrawingStyle.fromJson(style, kind),
    };
  }

  /// Writes the remembered style of each kind.
  Future<void> saveDrawingStyles(Map<DrawingKind, DrawingStyle> styles) async {
    final prefs = await SharedPreferences.getInstance();
    final json = {
      'v': 1,
      for (final MapEntry(:key, :value) in styles.entries)
        key.name: value.toJson(),
    };
    await prefs.setString(_drawingStylesKey, jsonEncode(json));
  }

  static const String _drawingStylesKey = 'drawingStyles';

  /// The stored sort of each list (`listSorts`); null when nothing is stored
  /// or the value is unreadable. Entries with an unknown list or sort are
  /// skipped.
  Future<Map<ListId, ListSort>?> loadListSorts() async {
    final prefs = await SharedPreferences.getInstance();
    final json = _decode(prefs.get(_listSortsKey));
    if (json is! Map<String, dynamic> || json['v'] != 1) {
      return null;
    }
    final sorts = json['sorts'];
    if (sorts is! Map<String, dynamic>) {
      return null;
    }
    return {
      for (final MapEntry(:key, :value) in sorts.entries)
        if (ListId.parse(key) case final list?)
          if (value is String)
            if (ListSort.parse(value) case final sort?) list: sort,
    };
  }

  /// Writes the sorts of the lists that are not in their manual order.
  Future<void> saveListSorts(Map<ListId, ListSort> sorts) async {
    final prefs = await SharedPreferences.getInstance();
    final json = {
      'v': 1,
      'sorts': {
        for (final MapEntry(:key, :value) in sorts.entries)
          if (!value.isManual) key.storageForm: value.storageForm,
      },
    };
    await prefs.setString(_listSortsKey, jsonEncode(json));
  }

  static const String _listSortsKey = 'listSorts';

  /// The stored groups (`groups`) in creation order; null when nothing is
  /// stored or the value is unreadable. Groups with an invalid id, or a name
  /// that is empty or too long, are skipped; of groups sharing an id or a
  /// name (ignoring case) the first is kept.
  Future<List<WatchGroup>?> loadGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final json = _decode(prefs.get(_groupsKey));
    if (json is! Map<String, dynamic> || json['v'] != 1) {
      return null;
    }
    final items = json['groups'];
    if (items is! List<dynamic>) {
      return null;
    }
    final groups = <WatchGroup>[];
    final ids = <String>{};
    final names = <String>{};
    for (final item in items) {
      final group = _groupFromJson(item);
      if (group == null) {
        continue;
      }
      final name = group.name.toLowerCase();
      if (ids.contains(group.id) || names.contains(name)) {
        continue;
      }
      ids.add(group.id);
      names.add(name);
      groups.add(group);
    }
    return groups;
  }

  /// One stored group, or null when its id, name or symbols are invalid.
  static WatchGroup? _groupFromJson(Object? item) {
    if (item is! Map<String, dynamic>) {
      return null;
    }
    final id = item['id'];
    final name = item['name'];
    final symbols = item['symbols'];
    if (id is! String || !isGroupId(id) || name is! String) {
      return null;
    }
    final error = validateGroupName(name, const []);
    if (error != null || symbols is! List<dynamic>) {
      return null;
    }
    if (symbols.any((s) => s is! String)) {
      return null;
    }
    return WatchGroup(
      id: id,
      name: name.trim(),
      symbols: List.unmodifiable(symbols.cast<String>()),
    );
  }

  /// Writes [groups] in their order.
  Future<void> saveGroups(List<WatchGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    final json = {
      'v': 1,
      'groups': [
        for (final group in groups)
          {'id': group.id, 'name': group.name, 'symbols': group.symbols},
      ],
    };
    await prefs.setString(_groupsKey, jsonEncode(json));
  }

  /// The list shown last (`shownList`); null when nothing readable is
  /// stored. Whether a group exists is checked by the caller.
  Future<ListId?> loadShownList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.get(_shownListKey);
    return raw is String ? ListId.parse(raw) : null;
  }

  /// Writes the list shown on the watchlist page.
  Future<void> saveShownList(ListId list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shownListKey, list.storageForm);
  }

  static const String _groupsKey = 'groups';
  static const String _shownListKey = 'shownList';

  /// The stored default setup: `present` is false when nothing is stored;
  /// `setup` is null when the stored value is unreadable.
  Future<({bool present, IndicatorSetup? setup})> loadDefaultSetup() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_defaultSetupKey)) {
      return (present: false, setup: null);
    }
    return (
      present: true,
      setup: IndicatorSetup.fromJson(_decode(prefs.get(_defaultSetupKey))),
    );
  }

  /// Writes the default setup.
  Future<void> saveDefaultSetup(IndicatorSetup setup) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_defaultSetupKey, jsonEncode(setup.toJson()));
  }

  /// The setup saved by earlier versions (one key per indicator type); every
  /// missing or unreadable part takes its default.
  Future<IndicatorSetup> loadLegacySetup() async => IndicatorSetup(
        indicators: await loadIndicators() ?? IndicatorConfig.defaults,
        bollinger: await loadBollinger() ?? BollingerConfig.defaults,
        volume: await loadVolume() ?? VolumeConfig.defaults,
        delta: await loadDelta() ?? DeltaConfig.defaults,
        cvd: await loadCvd() ?? CvdConfig.defaults,
        rsi: await loadRsi() ?? RsiConfig.defaults,
        macd: await loadMacd() ?? MacdConfig.defaults,
        paneOrder: await loadPaneOrder() ?? ChartPane.defaultOrder,
      );

  /// Every readable symbol setup (`setup.<SYMBOL>`).
  Future<Map<String, IndicatorSetup>> loadSetups() async {
    final prefs = await SharedPreferences.getInstance();
    final setups = <String, IndicatorSetup>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_setupPrefix) || key.length == _setupPrefix.length) {
        continue;
      }
      final setup = IndicatorSetup.fromJson(_decode(prefs.get(key)));
      if (setup != null) {
        setups[key.substring(_setupPrefix.length)] = setup;
      }
    }
    return setups;
  }

  /// Writes the own setup of [symbol].
  Future<void> saveSetup(String symbol, IndicatorSetup setup) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_setupPrefix$symbol', jsonEncode(setup.toJson()));
  }

  static const String _defaultSetupKey = 'defaultSetup';
  static const String _setupPrefix = 'setup.';

  /// Every readable remembered view (`view.<SYMBOL>.<interval>`); unreadable
  /// values and keys are skipped.
  Future<Map<ChartKey, RememberedView>> loadViews() async {
    final prefs = await SharedPreferences.getInstance();
    final views = <ChartKey, RememberedView>{};
    for (final key in prefs.getKeys()) {
      final chart = ChartKey.parseStorageKey(key);
      if (chart == null) {
        continue;
      }
      final view = RememberedView.fromJson(_decode(prefs.get(key)));
      if (view != null) {
        views[chart] = view;
      }
    }
    return views;
  }

  /// Writes [view] under [key]'s storage key.
  Future<void> saveView(ChartKey key, RememberedView view) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key.storageKey, jsonEncode(view.toJson()));
  }

  /// Removes the remembered views of every interval of [symbol].
  Future<void> removeViews(String symbol) async {
    final prefs = await SharedPreferences.getInstance();
    final keys = [
      for (final key in prefs.getKeys())
        if (ChartKey.parseStorageKey(key)?.symbol == symbol) key,
    ];
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  /// The JSON value of a stored string, or null when [raw] is not a string
  /// or not valid JSON.
  static Object? _decode(Object? raw) {
    if (raw is! String) {
      return null;
    }
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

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
  static const String _moonPhasesKey = 'moonPhases';

  /// Whether moon phase marks are on (023); null when nothing is saved or
  /// the saved value is not a bool.
  Future<bool?> loadMoonPhases() async {
    final prefs = await SharedPreferences.getInstance();
    final Object? raw = prefs.get(_moonPhasesKey);
    return raw is bool ? raw : null;
  }

  /// Stores whether moon phase marks are on.
  Future<void> saveMoonPhases(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_moonPhasesKey, on);
  }

  static const String _dateLinesKey = 'dateLines';

  /// Whether date lines are on (025); null when nothing is saved or the
  /// saved value is not a bool.
  Future<bool?> loadDateLines() async {
    final prefs = await SharedPreferences.getInstance();
    final Object? raw = prefs.get(_dateLinesKey);
    return raw is bool ? raw : null;
  }

  /// Stores whether date lines are on.
  Future<void> saveDateLines(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_dateLinesKey, on);
  }

  static const String _paneHeightsKey = 'paneHeights';

  /// The app-wide pane heights (028); null when nothing is saved or the saved
  /// value is unreadable. Unreadable entries are dropped by
  /// [PaneHeights.fromJson].
  Future<PaneHeights?> loadPaneHeights() async {
    final prefs = await SharedPreferences.getInstance();
    return PaneHeights.fromJson(_decode(prefs.get(_paneHeightsKey)));
  }

  /// Stores the app-wide pane heights.
  Future<void> savePaneHeights(PaneHeights heights) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paneHeightsKey, jsonEncode(heights.toJson()));
  }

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

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<MacdConfig?> loadMacd() =>
      _loadConfig(_macdKey, MacdConfig.fromJson, (c) => c.isValid);

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<RsiConfig?> loadRsi() =>
      _loadConfig(_rsiKey, RsiConfig.fromJson, (c) => c.isValid);

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<VolumeConfig?> loadVolume() =>
      _loadConfig(_volumeKey, VolumeConfig.fromJson, (c) => c.isValid);

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<BollingerConfig?> loadBollinger() =>
      _loadConfig(_bollingerKey, BollingerConfig.fromJson, (c) => c.isValid);

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<DeltaConfig?> loadDelta() =>
      _loadConfig(_deltaKey, DeltaConfig.fromJson, (c) => c.isValid);

  /// Returns null when nothing is saved or the saved data is unreadable.
  Future<CvdConfig?> loadCvd() =>
      _loadConfig(_cvdKey, CvdConfig.fromJson, (c) => c.isValid);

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
}
