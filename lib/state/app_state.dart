import 'package:flutter/foundation.dart';

import '../data/settings_store.dart';
import '../l10n/app_strings.dart';
import '../models/alert.dart';
import '../models/app_language.dart';
import '../models/bollinger_config.dart';
import '../models/cvd_config.dart';
import '../models/delta_config.dart';
import '../models/drawing.dart';
import '../models/holder_supply_config.dart';
import '../models/indicator_config.dart';
import '../models/indicator_setup.dart';
import '../models/list_sort.dart';
import '../models/listing.dart';
import '../models/macd_config.dart';
import '../models/mvrv_config.dart';
import '../models/pane_heights.dart';
import '../models/pane_order.dart';
import '../models/remembered_view.dart';
import '../models/rsi_config.dart';
import '../models/stablecoin_config.dart';
import '../models/volume_config.dart';
import '../models/watch_group.dart';

/// App state: watchlist, the indicator setup of each symbol, the remembered
/// chart views and the interface language.
/// Every change is persisted automatically.
class AppState extends ChangeNotifier {
  AppState(this._store);

  static const List<String> defaultWatchlist = ['BTCUSDT', 'ETHUSDT'];

  final SettingsStore _store;

  /// The drawings of each symbol that has any, in drawing order.
  Map<String, List<Drawing>> _drawings = {};

  /// The drawings of [symbol] in drawing order (the last drawn last); the
  /// same unmodifiable list until they change, so painters can compare it.
  List<Drawing> drawingsFor(String symbol) =>
      _drawings[symbol] ?? const <Drawing>[];

  /// Makes [next] the drawings of [symbol], notifies and writes.
  Future<void> _setDrawings(String symbol, List<Drawing> next) async {
    if (next.isEmpty) {
      _drawings = {..._drawings}..remove(symbol);
    } else {
      _drawings = {..._drawings, symbol: List.unmodifiable(next)};
    }
    notifyListeners();
    await _store.saveDrawings(symbol, next);
  }

  /// Every drawing with an alert, of all symbols, sorted by symbol and then
  /// in drawing order.
  /// Only lines carry alerts (011 research D1).
  List<({String symbol, LineDrawing drawing})> get alertDrawings => [
        for (final symbol in _drawings.keys.toList()..sort())
          for (final drawing in _drawings[symbol]!)
            if (drawing case final LineDrawing line when line.alert != null)
              (symbol: symbol, drawing: line),
      ];

  /// The line [id] of [symbol], or null when there is none or the drawing
  /// with that id cannot carry an alert.
  LineDrawing? _line(String symbol, String id) {
    for (final d in _drawings[symbol] ?? const <Drawing>[]) {
      if (d.id == id) {
        return d is LineDrawing ? d : null;
      }
    }
    return null;
  }

  /// Puts [drawing] in place of the drawing with its id, in memory at once;
  /// notifies when [notify], then writes.
  Future<void> _replace(
    String symbol,
    Drawing drawing, {
    bool notify = true,
  }) async {
    final next = [
      for (final d in _drawings[symbol]!) d.id == drawing.id ? drawing : d,
    ];
    _drawings = {..._drawings, symbol: List.unmodifiable(next)};
    if (notify) {
      notifyListeners();
    }
    await _store.saveDrawings(symbol, next);
  }

  /// Turns the alert of drawing [id] on with [repeat] ([Alert.on]) or off
  /// (null: kept as [AlertState.off]); false for an unknown drawing or one
  /// that is not a line. Turning on a waiting alert with the same repeat
  /// changes nothing.
  Future<bool> setAlert(String symbol, String id, AlertRepeat? repeat) async {
    final drawing = _line(symbol, id);
    if (drawing == null) {
      return false;
    }
    final current = drawing.alert;
    final Alert? next;
    if (repeat == null) {
      next = current?.copyWith(state: AlertState.off);
    } else if (current != null &&
        current.state == AlertState.waiting &&
        current.repeat == repeat) {
      next = current;
    } else {
      next = Alert.on(repeat);
    }
    if (next != current) {
      await _replace(symbol, drawing.withAlert(next));
    }
    return true;
  }

  /// Removes the alert of drawing [id]; the line stays. False for an unknown
  /// drawing or one that is not a line.
  Future<bool> deleteAlert(String symbol, String id) async {
    final drawing = _line(symbol, id);
    if (drawing == null) {
      return false;
    }
    if (drawing.alert != null) {
      await _replace(symbol, drawing.withAlert(null));
    }
    return true;
  }

  /// Stores [next] as the alert of line [id] after an evaluation; writes
  /// only a change and notifies only when its state changed. Ignored for a
  /// drawing that is not a line.
  Future<void> updateAlert(String symbol, String id, Alert next) async {
    final drawing = _line(symbol, id);
    final current = drawing?.alert;
    if (drawing == null || current == null || current == next) {
      return;
    }
    await _replace(
      symbol,
      drawing.withAlert(next),
      notify: current.state != next.state,
    );
  }

  /// The style last chosen for each kind of drawing, app-wide (013).
  Map<DrawingKind, DrawingStyle> _drawingStyles = const {};

  /// The style a new drawing of [kind] starts with: the one last chosen for
  /// that kind, or its default.
  DrawingStyle drawingStyleFor(DrawingKind kind) =>
      _drawingStyles[kind] ?? DrawingStyle.defaultFor(kind);

  /// Adds [drawing] to [symbol] with the next id and the remembered style of
  /// its kind ([drawingStyleFor]); returns it as stored, or null (nothing
  /// changes) when it is not valid.
  Future<Drawing?> addDrawing(String symbol, Drawing drawing) async {
    if (!drawing.isValid) {
      return null;
    }
    final current = _drawings[symbol] ?? const <Drawing>[];
    final placed = drawing
        .withStyle(drawingStyleFor(drawing.kind))
        .withId(nextDrawingId(current));
    await _setDrawings(symbol, [...current, placed]);
    return placed;
  }

  /// Replaces the drawing with [drawing]'s id; false for an unknown id or an
  /// invalid drawing. An unchanged drawing neither notifies nor writes.
  Future<bool> updateDrawing(String symbol, Drawing drawing) async {
    final current = _drawings[symbol] ?? const <Drawing>[];
    final index = current.indexWhere((d) => d.id == drawing.id);
    if (index < 0 || !drawing.isValid) {
      return false;
    }
    if (current[index] == drawing) {
      return true;
    }
    await _setDrawings(symbol, [...current]..[index] = drawing);
    return true;
  }

  /// Restyles the drawing [id] of [symbol] (013 data-model.md "Remembered
  /// styles"); its position, text and alert stay, and [style] becomes the
  /// remembered style of its kind. False for an unknown drawing or an invalid
  /// style; the same style neither notifies nor writes.
  Future<bool> setDrawingStyle(
    String symbol,
    String id,
    DrawingStyle style,
  ) async {
    if (!style.isValid) {
      return false;
    }
    final drawing =
        (_drawings[symbol] ?? const <Drawing>[]).where((d) => d.id == id);
    if (drawing.isEmpty) {
      return false;
    }
    final target = drawing.first;
    if (target.style == style) {
      return true;
    }
    final remember = _drawingStyles[target.kind] != style;
    if (remember) {
      _drawingStyles = {..._drawingStyles, target.kind: style};
    }
    await _replace(symbol, target.withStyle(style));
    if (remember) {
      await _store.saveDrawingStyles(_drawingStyles);
    }
    return true;
  }

  /// Removes the drawing [id] of [symbol] with its alert; false for an
  /// unknown id.
  Future<bool> removeDrawing(String symbol, String id) async {
    final current = _drawings[symbol] ?? const <Drawing>[];
    if (!current.any((d) => d.id == id)) {
      return false;
    }
    await _setDrawings(symbol, [
      for (final d in current)
        if (d.id != id) d,
    ]);
    return true;
  }

  /// The manual order of [list]; empty for an unknown group.
  List<String> symbolsOf(ListId list) {
    final id = list.groupId;
    if (id == null) {
      return watchlist;
    }
    return _group(id)?.symbols ?? const [];
  }

  WatchGroup? _group(String id) {
    for (final group in _groups) {
      if (group.id == id) {
        return group;
      }
    }
    return null;
  }

  /// [_groups] with the group of [next]'s id replaced by [next].
  List<WatchGroup> _replaced(WatchGroup next) => [
        for (final group in _groups) group.id == next.id ? next : group,
      ];

  /// Names a group other than [except] may not take: the names of the other
  /// groups and the name of "All" in every language.
  List<String> _takenNames({String? except}) => [
        for (final group in _groups)
          if (group.id != except) group.name,
        for (final language in AppLanguage.values)
          AppStrings.forLanguage(language).listAll,
      ];

  List<WatchGroup> _groups = const [];

  /// The groups in creation order.
  List<WatchGroup> get groups => List.unmodifiable(_groups);

  ListId _shownList = ListId.all;

  /// The list shown on the watchlist page.
  ListId get shownList => _shownList;

  /// Removes [symbol] from the group [groupId] only.
  Future<bool> removeFromGroup(String groupId, String symbol) async {
    final group = _group(groupId);
    if (group == null || !group.symbols.contains(symbol)) {
      return false;
    }
    _groups = _replaced(
      group.copyWith(symbols: [...group.symbols]..remove(symbol)),
    );
    notifyListeners();
    await _store.saveGroups(_groups);
    return true;
  }

  /// Adds an empty group named [name] (trimmed) and shows it.
  Future<({GroupNameError? error, String? id})> createGroup(
    String name,
  ) async {
    final error = validateGroupName(name, _takenNames());
    if (error != null) {
      return (error: error, id: null);
    }
    final id = nextGroupId(_groups);
    _groups = [..._groups, WatchGroup(id: id, name: name.trim())];
    _shownList = ListId.group(id);
    notifyListeners();
    await _store.saveGroups(_groups);
    await _store.saveShownList(_shownList);
    return (error: null, id: id);
  }

  /// Renames the group [id]; its symbols and sort stay. An unknown id does
  /// nothing.
  Future<GroupNameError?> renameGroup(String id, String name) async {
    final group = _group(id);
    if (group == null) {
      return null;
    }
    final error = validateGroupName(name, _takenNames(except: id));
    if (error != null) {
      return error;
    }
    final trimmed = name.trim();
    if (trimmed == group.name) {
      return null;
    }
    _groups = _replaced(group.copyWith(name: trimmed));
    notifyListeners();
    await _store.saveGroups(_groups);
    return null;
  }

  /// Deletes the group [id] and its sort; its symbols stay in "All", which
  /// is shown when the group was.
  Future<bool> deleteGroup(String id) async {
    if (_group(id) == null) {
      return false;
    }
    final list = ListId.group(id);
    final hadSort = _sorts.containsKey(list);
    final wasShown = _shownList == list;
    _groups = [
      for (final group in _groups)
        if (group.id != id) group,
    ];
    _sorts = {..._sorts}..remove(list);
    if (wasShown) {
      _shownList = ListId.all;
    }
    notifyListeners();
    await _store.saveGroups(_groups);
    if (hadSort) {
      await _store.saveListSorts(_sorts);
    }
    if (wasShown) {
      await _store.saveShownList(_shownList);
    }
    return true;
  }

  /// Adds [symbol] to the end of the group [groupId] or removes it. Returns
  /// false for an unknown group or a symbol not in the watchlist.
  Future<bool> setGroupMembership(
    String symbol,
    String groupId,
    bool member,
  ) async {
    final group = _group(groupId);
    if (group == null || !_watchlist.contains(symbol)) {
      return false;
    }
    if (group.symbols.contains(symbol) == member) {
      return true;
    }
    final symbols = member
        ? [...group.symbols, symbol]
        : ([...group.symbols]..remove(symbol));
    _groups = _replaced(group.copyWith(symbols: symbols));
    notifyListeners();
    await _store.saveGroups(_groups);
    return true;
  }

  /// Shows [list] on the watchlist page; false for an unknown group.
  Future<bool> showList(ListId list) async {
    if (!_exists(list)) {
      return false;
    }
    if (list == _shownList) {
      return true;
    }
    _shownList = list;
    notifyListeners();
    await _store.saveShownList(list);
    return true;
  }

  /// Whether [list] exists ("All" always does).
  bool _exists(ListId list) {
    final id = list.groupId;
    return id == null || _group(id) != null;
  }

  /// The sorts of the lists not in their manual order.
  Map<ListId, ListSort> _sorts = {};

  /// The sort of [list]; [ListSort.manual] when none was chosen.
  ListSort sortOf(ListId list) => _sorts[list] ?? ListSort.manual;

  /// Moves [symbol] to [toIndex] in the manual order of [list]. Returns
  /// false when the list is sorted, does not hold [symbol] or [toIndex] is
  /// out of range.
  Future<bool> moveSymbol(ListId list, String symbol, int toIndex) async {
    if (!_exists(list) || !sortOf(list).isManual) {
      return false;
    }
    final current = symbolsOf(list);
    final from = current.indexOf(symbol);
    if (from < 0 || toIndex < 0 || toIndex >= current.length) {
      return false;
    }
    if (from == toIndex) {
      return true;
    }
    final next = List.of(current)
      ..removeAt(from)
      ..insert(toIndex, symbol);
    final group = list.groupId == null ? null : _group(list.groupId!);
    if (group == null) {
      _watchlist = next;
    } else {
      _groups = _replaced(group.copyWith(symbols: next));
    }
    notifyListeners();
    if (group == null) {
      await _store.saveWatchlist(_watchlist);
    } else {
      await _store.saveGroups(_groups);
    }
    return true;
  }

  /// Chooses the sort of [list]; the manual order is never changed.
  Future<bool> setSort(ListId list, ListSort sort) async {
    if (!_exists(list)) {
      return false;
    }
    if (sortOf(list) == sort) {
      return true;
    }
    _sorts = {..._sorts}..remove(list);
    if (!sort.isManual) {
      _sorts[list] = sort;
    }
    notifyListeners();
    await _store.saveListSorts(_sorts);
    return true;
  }

  Map<ChartKey, RememberedView> _views = {};

  /// The remembered view of [symbol] at [interval], or null for the default
  /// view.
  RememberedView? viewFor(String symbol, String interval) =>
      _views[ChartKey(symbol, interval)];

  /// Remembers [view] for [symbol] at [interval]. Never notifies listeners:
  /// no widget shows remembered views; an unchanged view is not written.
  Future<void> saveView(
    String symbol,
    String interval,
    RememberedView view,
  ) async {
    final key = ChartKey(symbol, interval);
    if (_views[key] == view) {
      return;
    }
    _views[key] = view;
    await _store.saveView(key, view);
  }

  List<String> _watchlist = List.of(defaultWatchlist);

  List<String> get watchlist => List.unmodifiable(_watchlist);

  IndicatorSetup _defaultSetup = IndicatorSetup.defaults;
  Map<String, IndicatorSetup> _setups = {};

  /// The setup a symbol without its own starts with.
  IndicatorSetup get defaultSetup => _defaultSetup;

  /// The own setup of [symbol], or [defaultSetup] when it has none yet.
  IndicatorSetup setupFor(String symbol) => _setups[symbol] ?? _defaultSetup;

  /// Whether [symbol] has its own setup.
  bool hasOwnSetup(String symbol) => _setups.containsKey(symbol);

  /// Gives [symbol] its own copy of [defaultSetup] when it has none. Never
  /// notifies listeners: the copy equals what [setupFor] already returned,
  /// and it is called from `initState`, during a build.
  Future<void> openSymbol(String symbol) async {
    if (hasOwnSetup(symbol)) {
      return;
    }
    _setups[symbol] = _defaultSetup;
    await _store.saveSetup(symbol, _defaultSetup);
  }

  /// Gives [symbol] a copy of [defaultSetup] and forgets the views of all of
  /// its intervals. Other symbols keep their setups and views.
  Future<void> resetSymbol(String symbol) async {
    _setups[symbol] = _defaultSetup;
    _views.removeWhere((key, _) => key.symbol == symbol);
    notifyListeners();
    await _store.saveSetup(symbol, _defaultSetup);
    await _store.removeViews(symbol);
  }

  /// Makes the setup of [symbol] the default for symbols opened from now on;
  /// no symbol's own setup changes. An unchanged default neither notifies
  /// nor writes.
  Future<void> makeDefault(String symbol) async {
    final next = setupFor(symbol);
    if (next == _defaultSetup) {
      return;
    }
    _defaultSetup = next;
    notifyListeners();
    await _store.saveDefaultSetup(next);
  }

  /// Makes [next] the own setup of [symbol] unless it is unchanged; other
  /// symbols and [defaultSetup] never change.
  Future<void> _update(String symbol, IndicatorSetup next) async {
    if (next == setupFor(symbol)) {
      return;
    }
    _setups[symbol] = next;
    notifyListeners();
    await _store.saveSetup(symbol, next);
  }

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

  bool _moonPhases = false;

  /// Whether moon phase marks are on, on every chart (023); off by default.
  /// Not part of any symbol's setup, so resets and defaults leave it alone.
  bool get moonPhases => _moonPhases;

  /// Always returns true. An unchanged value neither notifies nor writes.
  Future<bool> setMoonPhases(bool on) async {
    if (on == _moonPhases) {
      return true;
    }
    _moonPhases = on;
    notifyListeners();
    await _store.saveMoonPhases(_moonPhases);
    return true;
  }

  bool _dateLines = false;

  /// Whether date lines mark every period start, on every chart (025); off by
  /// default. Not part of any symbol's setup, so resets and defaults leave it
  /// alone.
  bool get dateLines => _dateLines;

  /// Always returns true. An unchanged value neither notifies nor writes.
  Future<bool> setDateLines(bool on) async {
    if (on == _dateLines) {
      return true;
    }
    _dateLines = on;
    notifyListeners();
    await _store.saveDateLines(_dateLines);
    return true;
  }

  PaneHeights _paneHeights = PaneHeights.empty;

  /// The pane heights chosen by dragging pane borders (028): one share per
  /// sub-pane kind, on every chart. Not part of any symbol's setup, so resets
  /// and defaults leave it alone.
  PaneHeights get paneHeights => _paneHeights;

  /// Returns false without a change when [heights] is not valid; an
  /// unchanged value neither notifies nor writes.
  Future<bool> setPaneHeights(PaneHeights heights) async {
    if (!heights.isValid) {
      return false;
    }
    if (heights == _paneHeights) {
      return true;
    }
    _paneHeights = heights;
    notifyListeners();
    await _store.savePaneHeights(_paneHeights);
    return true;
  }

  /// Moves [pane] of [symbol] up (negative [step]) or down. Returns false
  /// when it is already at that end.
  Future<bool> movePaneBy(String symbol, ChartPane pane, int step) async {
    final next = movePane(setupFor(symbol).paneOrder, pane, step);
    if (next == null) {
      return false;
    }
    return setPaneOrder(symbol, next);
  }

  /// Replaces the whole pane order of [symbol]. Returns false unless [order]
  /// lists every pane exactly once.
  Future<bool> setPaneOrder(String symbol, List<ChartPane> order) async {
    if (!isValidPaneOrder(order)) {
      return false;
    }
    final next = setupFor(symbol).copyWith(paneOrder: order);
    await _update(symbol, next);
    return true;
  }

  Future<void> load() async {
    _watchlist = await _store.loadWatchlist() ?? List.of(defaultWatchlist);
    // The stored default; an unreadable one gives the built-in defaults; none
    // at all (an earlier version) gives the setup of the legacy keys.
    final stored = await _store.loadDefaultSetup();
    _defaultSetup = stored.present
        ? stored.setup ?? IndicatorSetup.defaults
        : await _store.loadLegacySetup();
    _setups = await _store.loadSetups();
    _language = await _store.loadLanguage() ?? AppLanguage.defaultLanguage;
    _moonPhases = await _store.loadMoonPhases() ?? false;
    _dateLines = await _store.loadDateLines() ?? false;
    _paneHeights = await _store.loadPaneHeights() ?? PaneHeights.empty;
    _views = await _store.loadViews();
    _drawings = {
      for (final MapEntry(:key, :value)
          in (await _store.loadDrawings()).entries)
        key: List.unmodifiable(value),
    };
    _drawingStyles = await _store.loadDrawingStyles();
    // Group symbols not in the watchlist, and repeats, are dropped.
    final followed = _watchlist.toSet();
    _groups = [
      for (final group in await _store.loadGroups() ?? const <WatchGroup>[])
        group.copyWith(
          symbols: [
            ...{
              for (final symbol in group.symbols)
                if (followed.contains(symbol)) symbol,
            },
          ],
        ),
    ];
    final shown = await _store.loadShownList();
    _shownList = shown != null && _exists(shown) ? shown : ListId.all;
    final sorts = await _store.loadListSorts() ?? const {};
    _sorts = {
      for (final MapEntry(:key, :value) in sorts.entries)
        if (_exists(key) && !value.isManual) key: value,
    };
    notifyListeners();
  }

  /// Replaces the volume delta settings of [symbol].
  Future<bool> setDelta(String symbol, DeltaConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(delta: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the MVRV Z-Score settings of [symbol] (012).
  Future<bool> setMvrv(String symbol, MvrvConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(mvrv: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the stablecoin sub-pane settings of [symbol] (024).
  Future<bool> setStablecoins(String symbol, StablecoinConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(stablecoins: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the holder sub-pane settings of [symbol] (029).
  Future<bool> setHolders(String symbol, HolderSupplyConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(holders: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the cumulative volume delta settings of [symbol].
  Future<bool> setCvd(String symbol, CvdConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(cvd: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the Bollinger Bands settings of [symbol]. Returns false (and
  /// keeps the old settings) when [config] is invalid.
  Future<bool> setBollinger(String symbol, BollingerConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(bollinger: config);
    await _update(symbol, next);
    return true;
  }

  /// Adds a listing key to the watchlist (a bare symbol is Binance spot,
  /// trimmed and upper-cased as before; 018 research D1), and with [groupId]
  /// also to that group. Returns false when the key is invalid or already in
  /// the target list.
  Future<bool> addSymbol(String symbol, {String? groupId}) async {
    final listing = Listing.parse(symbol.trim());
    if (listing == null) {
      return false;
    }
    final s = listing.key;
    final group = groupId == null ? null : _group(groupId);
    if (groupId != null && group == null) {
      return false;
    }
    final inWatchlist = _watchlist.contains(s);
    if (group == null ? inWatchlist : group.symbols.contains(s)) {
      return false;
    }
    if (!inWatchlist) {
      _watchlist = [..._watchlist, s];
    }
    if (group != null) {
      _groups = _replaced(group.copyWith(symbols: [...group.symbols, s]));
    }
    notifyListeners();
    if (!inWatchlist) {
      await _store.saveWatchlist(_watchlist);
    }
    if (group != null) {
      await _store.saveGroups(_groups);
    }
    return true;
  }

  /// Removes [symbol] from the watchlist and from every group; an unknown
  /// symbol does nothing.
  Future<void> removeSymbol(String symbol) async {
    if (!_watchlist.contains(symbol)) {
      return;
    }
    _watchlist = [..._watchlist]..remove(symbol);
    final inGroups = _groups.any((g) => g.symbols.contains(symbol));
    if (inGroups) {
      _groups = [
        for (final group in _groups)
          group.symbols.contains(symbol)
              ? group.copyWith(symbols: [...group.symbols]..remove(symbol))
              : group,
      ];
    }
    notifyListeners();
    await _store.saveWatchlist(_watchlist);
    if (inGroups) {
      await _store.saveGroups(_groups);
    }
  }

  /// Adds a moving average to [symbol], keeping the list sorted by period.
  /// Returns false when the period is out of range or the same type and
  /// period already exists.
  Future<bool> addIndicator(String symbol, IndicatorConfig config) async {
    final current = setupFor(symbol).indicators;
    if (config.period < IndicatorConfig.minPeriod ||
        config.period > IndicatorConfig.maxPeriod ||
        current.any((i) => i.id == config.id)) {
      return false;
    }
    final next = setupFor(symbol).copyWith(
      indicators: [...current, config]
        ..sort((a, b) => a.period.compareTo(b.period)),
    );
    await _update(symbol, next);
    return true;
  }

  /// Replaces the MACD settings of [symbol]. Returns false (and keeps the old
  /// settings) when [config] is invalid.
  Future<bool> setMacd(String symbol, MacdConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(macd: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the RSI settings of [symbol]. Returns false (and keeps the old
  /// settings) when [config] is invalid.
  Future<bool> setRsi(String symbol, RsiConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(rsi: config);
    await _update(symbol, next);
    return true;
  }

  /// Replaces the volume settings of [symbol]. Returns false (and keeps the
  /// old settings) when [config] is invalid.
  Future<bool> setVolume(String symbol, VolumeConfig config) async {
    if (!config.isValid) {
      return false;
    }
    final next = setupFor(symbol).copyWith(volume: config);
    await _update(symbol, next);
    return true;
  }

  /// Removes the moving average [id] from [symbol]; an unknown id does
  /// nothing.
  Future<void> removeIndicator(String symbol, String id) async {
    final current = setupFor(symbol).indicators;
    final next = [
      for (final i in current)
        if (i.id != id) i,
    ];
    if (next.length == current.length) {
      return;
    }
    final setup = setupFor(symbol).copyWith(indicators: next);
    await _update(symbol, setup);
  }
}
