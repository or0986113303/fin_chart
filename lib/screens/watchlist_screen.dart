import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../data/market_hub.dart';
import '../data/market_repository.dart';
import '../l10n/app_strings.dart';
import '../models/app_language.dart';
import '../models/list_sort.dart';
import '../models/listing.dart';
import '../models/market_source.dart';
import '../models/watch_group.dart';
import '../state/app_state.dart';
import '../state/coin_icon_feed.dart';
import '../state/price_feed.dart';
import '../routing/app_routes.dart';
import '../util/app_version.dart';
import '../util/format.dart';
import '../widgets/candle_chart.dart';
import '../widgets/coin_avatar.dart';
import 'symbol_search_screen.dart';

/// Entries of the app bar menu.
enum _MenuAction { language, about, renameGroup, deleteGroup }

/// Entries of the menu of one row.
enum _RowAction { moveUp, moveDown, editGroups }

/// Home screen: the watchlist, one list ("All" or a group) at a time.
class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({
    super.key,
    required this.state,
    required this.hub,
    this.icons,
    this.appVersion,
  });

  final AppState state;

  /// The repositories of the offered markets (018).
  final MarketHub hub;

  /// Coin icons of the rows and the symbol search (017); badges only
  /// without one.
  final CoinIconFeed? icons;

  /// The version shown by the about dialog; null for a development build
  /// (030).
  final AppVersion? appVersion;

  /// The coin avatar size of a row (017 research D9).
  static const double avatarSize = 40;

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  /// Fetched and live prices; follows the watchlist.
  late final PriceFeed _feed = PriceFeed(hub: widget.hub);

  /// Reports the app being hidden (background, hidden browser tab) or shown.
  AppLifecycleListener? _lifecycle;

  /// Whether this page is the top route (not covered by a chart or the
  /// symbol search) and whether the app is visible; live only when both.
  bool _routeCurrent = true;
  bool _appVisible = true;

  /// Pointers down on the list and whether it scrolls: while either holds,
  /// a sorted list keeps the order it showed last, so rows never move under
  /// a finger.
  int _pointersDown = 0;
  bool _scrolling = false;

  /// The order of the rows shown last.
  List<String> _shownOrder = const [];

  bool get _held => _pointersDown > 0 || _scrolling;

  /// The list shown on the page.
  ListId get _list => widget.state.shownList;

  /// The shown group, or null while "All" is shown.
  WatchGroup? get _shownGroup {
    final id = _list.groupId;
    if (id == null) {
      return null;
    }
    for (final group in widget.state.groups) {
      if (group.id == id) {
        return group;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_followWatchlist);
    _followWatchlist();
    _lifecycle = AppLifecycleListener(
      onHide: () => _setVisibility(appVisible: false),
      onShow: () => _setVisibility(appVisible: true),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setVisibility(routeCurrent: ModalRoute.isCurrentOf(context) ?? true);
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    widget.state.removeListener(_followWatchlist);
    _feed.dispose();
    super.dispose();
  }

  /// Pauses the feed while the page is not visible and resumes (catching up)
  /// when it is visible again.
  void _setVisibility({bool? routeCurrent, bool? appVisible}) {
    final wasLive = _routeCurrent && _appVisible;
    _routeCurrent = routeCurrent ?? _routeCurrent;
    _appVisible = appVisible ?? _appVisible;
    final live = _routeCurrent && _appVisible;
    if (live == wasLive) {
      return;
    }
    if (live) {
      _feed.resume();
    } else {
      _feed.pause();
    }
  }

  /// Subscribes to the symbols of the watchlist (the feed ignores calls with
  /// an unchanged set).
  void _followWatchlist() => _feed.setSymbols(widget.state.watchlist.toSet());

  void _onPointerDown(PointerDownEvent event) => _pointersDown++;

  void _onPointerUp(PointerEvent event) {
    if (_pointersDown > 0) {
      _pointersDown--;
    }
    _releaseIfFree();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _scrolling = true;
    } else if (notification is ScrollEndNotification) {
      _scrolling = false;
      _releaseIfFree();
    }
    return false;
  }

  /// Sorts the rows again once nothing holds the order.
  void _releaseIfFree() {
    if (_held || !mounted) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // Reported during a layout: rebuild after this frame.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
      return;
    }
    setState(() {});
  }

  /// The rows in the order of the list's sort; while the order is held, the
  /// order shown last, without removed symbols and with new ones at the end.
  List<String> _order(List<String> manual, ListSort sort) {
    final sorted = sortSymbols(manual, sort, _feed.prices, _feed.changes);
    if (sort.isManual || !_held) {
      return _shownOrder = sorted;
    }
    final present = manual.toSet();
    final kept = [
      for (final symbol in _shownOrder)
        if (present.contains(symbol)) symbol,
    ];
    final keptSet = kept.toSet();
    return _shownOrder = [
      ...kept,
      for (final symbol in sorted)
        if (!keptSet.contains(symbol)) symbol,
    ];
  }

  /// Adds a symbol to the watchlist and, while a group is shown, to it.
  Future<void> _addSymbol() async {
    final symbol = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) =>
            SymbolSearchScreen(hub: widget.hub, icons: widget.icons),
      ),
    );
    if (symbol == null || !mounted) {
      return;
    }
    final group = _shownGroup;
    final added = await widget.state.addSymbol(symbol, groupId: group?.id);
    if (!mounted || added) {
      return;
    }
    final strings = AppStrings.of(context);
    // A Binance spot key is its symbol; other keys are named with their
    // source (018).
    final name = Listing.parse(symbol)?.market == Market.binanceSpot
        ? symbol
        : strings.titleOf(symbol);
    final message = group == null
        ? strings.symbolAlreadyInWatchlist(name)
        : strings.symbolAlreadyInGroup(name, group.name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Removes [symbol] from the watchlist on "All", from the group otherwise.
  void _remove(String symbol) {
    final id = _list.groupId;
    if (id == null) {
      widget.state.removeSymbol(symbol);
    } else {
      widget.state.removeFromGroup(id, symbol);
    }
  }

  /// The about dialog (030 contract R5): the name, the version of a release
  /// build or "development build", and Material's licences button.
  Future<void> _showAbout() {
    final strings = AppStrings.of(context);
    final version = widget.appVersion;
    return showDialog<void>(
      context: context,
      builder: (context) => AboutDialog(
        key: const Key('about-dialog'),
        applicationName: appName,
        applicationVersion: version == null
            ? strings.developmentBuild
            : strings.appVersion(version.version, '${version.build}'),
      ),
    );
  }

  /// Lets the user pick the interface language; each language is named in
  /// its own language and the current one is checked.
  Future<void> _chooseLanguage() async {
    final strings = AppStrings.of(context);
    final current = widget.state.language;
    final chosen = await showDialog<AppLanguage>(
      context: context,
      builder: (context) => SimpleDialog(
        key: const Key('language-dialog'),
        title: Text(strings.language),
        children: [
          for (final language in AppLanguage.values)
            ListTile(
              key: Key('language-${language.tag}'),
              title: Text(AppStrings.forLanguage(language).languageName),
              trailing: language == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(language),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await widget.state.setLanguage(chosen);
    }
  }

  /// Asks for a group name; [onSave] returns the error of a refused name,
  /// which is shown under the field while the dialog stays open.
  Future<void> _nameDialog({
    required String title,
    required String initial,
    required Future<GroupNameError?> Function(String name) onSave,
  }) =>
      showDialog<void>(
        context: context,
        builder: (context) => _GroupNameDialog(
          title: title,
          initial: initial,
          onSave: onSave,
        ),
      );

  Future<void> _createGroup() {
    final strings = AppStrings.of(context);
    return _nameDialog(
      title: strings.newGroup,
      initial: '',
      onSave: (name) async => (await widget.state.createGroup(name)).error,
    );
  }

  Future<void> _renameGroup(WatchGroup group) {
    final strings = AppStrings.of(context);
    return _nameDialog(
      title: strings.renameGroup,
      initial: group.name,
      onSave: (name) => widget.state.renameGroup(group.id, name),
    );
  }

  Future<void> _deleteGroup(WatchGroup group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final strings = AppStrings.of(context);
        return AlertDialog(
          title: Text(strings.deleteGroup),
          content: Text(strings.deleteGroupMessage(group.name)),
          actions: [
            TextButton(
              key: const Key('cancel-delete-group'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.cancel),
            ),
            TextButton(
              key: const Key('confirm-delete-group'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.confirm),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      await widget.state.deleteGroup(group.id);
    }
  }

  /// One checkbox per group for [symbol]; changes apply at once.
  Future<void> _editGroups(String symbol) => showDialog<void>(
        context: context,
        builder: (context) => ListenableBuilder(
          listenable: widget.state,
          builder: (context, _) {
            final strings = AppStrings.of(context);
            final groups = widget.state.groups;
            return AlertDialog(
              title: Text('${strings.groups} · $symbol'),
              content: groups.isEmpty
                  ? Text(strings.noGroupsHint)
                  : SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final group in groups)
                            CheckboxListTile(
                              key: Key('group-check-${group.id}'),
                              title: Text(group.name),
                              value: group.symbols.contains(symbol),
                              onChanged: (member) =>
                                  widget.state.setGroupMembership(
                                symbol,
                                group.id,
                                member ?? false,
                              ),
                            ),
                        ],
                      ),
                    ),
              actions: [
                TextButton(
                  key: const Key('groups-done'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(strings.confirm),
                ),
              ],
            );
          },
        ),
      );

  /// Opens the chart by route name so the browser URL identifies it and a
  /// page reload can restore it.
  void _openChart(String symbol) {
    Navigator.of(context).pushNamed<void>(ChartRoute(symbol).location);
  }

  static String _sortLabel(AppStrings strings, ListSort sort) =>
      switch ((sort.key, sort.descending)) {
        (null, _) => strings.sortManual,
        (SortKey.name, false) => strings.sortNameAsc,
        (SortKey.name, true) => strings.sortNameDesc,
        (SortKey.price, false) => strings.sortPriceAsc,
        (SortKey.price, true) => strings.sortPriceDesc,
        (SortKey.change, false) => strings.sortChangeAsc,
        (SortKey.change, true) => strings.sortChangeDesc,
      };

  Widget _sortButton(AppStrings strings) {
    final list = _list;
    final current = widget.state.sortOf(list);
    return PopupMenuButton<ListSort>(
      key: const Key('sort-button'),
      tooltip: strings.sort,
      icon: const Icon(Icons.sort),
      onSelected: (sort) => widget.state.setSort(list, sort),
      itemBuilder: (context) => [
        for (final sort in ListSort.values)
          CheckedPopupMenuItem<ListSort>(
            key: Key('sort-${sort.storageForm}'),
            value: sort,
            checked: sort == current,
            child: Text(_sortLabel(strings, sort)),
          ),
      ],
    );
  }

  Widget _appMenu(AppStrings strings) {
    final group = _shownGroup;
    return PopupMenuButton<_MenuAction>(
      key: const Key('app-menu'),
      tooltip: strings.menuTooltip,
      onSelected: (action) => switch (action) {
        _MenuAction.language => _chooseLanguage(),
        _MenuAction.about => _showAbout(),
        _MenuAction.renameGroup => _renameGroup(group!),
        _MenuAction.deleteGroup => _deleteGroup(group!),
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          key: const Key('menu-language'),
          value: _MenuAction.language,
          child: Text(strings.language),
        ),
        PopupMenuItem(
          key: const Key('menu-about'),
          value: _MenuAction.about,
          child: Text(strings.aboutMenu),
        ),
        if (group != null) ...[
          PopupMenuItem(
            key: const Key('menu-rename-group'),
            value: _MenuAction.renameGroup,
            child: Text(strings.renameGroup),
          ),
          PopupMenuItem(
            key: const Key('menu-delete-group'),
            value: _MenuAction.deleteGroup,
            child: Text(strings.deleteGroup),
          ),
        ],
      ],
    );
  }

  /// "All", every group and "New group", one tap to switch lists.
  Widget _listChips(AppStrings strings) {
    final shown = _list;
    Widget chip(ListId list, String label) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            key: Key('list-${list.storageForm}'),
            label: Text(label),
            selected: list == shown,
            onSelected: (_) => widget.state.showList(list),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          chip(ListId.all, strings.listAll),
          for (final group in widget.state.groups)
            chip(ListId.group(group.id), group.name),
          ActionChip(
            key: const Key('new-group'),
            avatar: const Icon(Icons.add, size: 18),
            label: Text(strings.newGroup),
            onPressed: _createGroup,
          ),
        ],
      ),
    );
  }

  /// A row's title (018): the symbol as its source names it (the avatar's
  /// source mark tells the source) and, for perpetual futures, the
  /// perpetual mark `row-perp-<KEY>`; while the row's market reconnects, the
  /// not-live mark `row-offline-<KEY>` (018 contract §5).
  Widget _rowTitle(AppStrings strings, String key) {
    final listing = Listing.parse(key);
    final offline = listing != null &&
        _feed.statusOf(listing.market) == LiveStatus.reconnecting;
    return Row(
      children: [
        Flexible(child: Text(listing?.symbol ?? key)),
        if (listing?.market.kind == MarketKind.perpetual)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              strings.perpetualMark,
              key: ValueKey('row-perp-$key'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        if (offline)
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Semantics(
              key: ValueKey('row-offline-$key'),
              label: strings.rowNotLive,
              child: Icon(
                Icons.cloud_off,
                size: 14,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ),
      ],
    );
  }

  /// One row; [manualIndex] is its place in the manual order, [manual]
  /// whether the list is shown in that order (moving is only offered then).
  Widget _row(
    AppStrings strings,
    String symbol, {
    required int index,
    required int manualIndex,
    required int length,
    required bool manual,
  }) {
    final price = _feed.prices[symbol];
    final list = _list;
    return Column(
      key: ValueKey('row-$symbol'),
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: CoinAvatar(
            key: ValueKey('avatar-$symbol'),
            symbol: symbol,
            size: WatchlistScreen.avatarSize,
            feed: widget.icons,
            showSource: true,
          ),
          title: _rowTitle(strings, symbol),
          // Wraps the change below the price on narrow screens.
          subtitle: Wrap(
            spacing: 12,
            children: [
              Text(price == null ? '—' : formatPrice(price)),
              _ChangeText(symbol: symbol, change: _feed.changes[symbol]),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: ValueKey('remove-$symbol'),
                tooltip: strings.remove,
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _remove(symbol),
              ),
              PopupMenuButton<_RowAction>(
                key: Key('row-menu-$symbol'),
                tooltip: strings.rowMenu,
                onSelected: (action) => switch (action) {
                  _RowAction.moveUp =>
                    widget.state.moveSymbol(list, symbol, manualIndex - 1),
                  _RowAction.moveDown =>
                    widget.state.moveSymbol(list, symbol, manualIndex + 1),
                  _RowAction.editGroups => _editGroups(symbol),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: const Key('move-up'),
                    value: _RowAction.moveUp,
                    enabled: manual && manualIndex > 0,
                    child: Text(strings.moveUp),
                  ),
                  PopupMenuItem(
                    key: const Key('move-down'),
                    value: _RowAction.moveDown,
                    enabled: manual && manualIndex < length - 1,
                    child: Text(strings.moveDown),
                  ),
                  PopupMenuItem(
                    key: const Key('edit-groups'),
                    value: _RowAction.editGroups,
                    child: Text(strings.groups),
                  ),
                ],
              ),
              if (manual)
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
            ],
          ),
          onTap: () => _openChart(symbol),
        ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _buildList(AppStrings strings) {
    final list = _list;
    final manualOrder = widget.state.symbolsOf(list);
    if (manualOrder.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            list.isAll ? strings.emptyWatchlistHint : strings.emptyGroupHint,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final sort = widget.state.sortOf(list);
    final rows = _order(manualOrder, sort);
    final Widget view;
    if (sort.isManual) {
      view = ReorderableListView.builder(
        buildDefaultDragHandles: false,
        itemCount: rows.length,
        onReorderItem: (from, to) =>
            widget.state.moveSymbol(list, rows[from], to),
        itemBuilder: (context, index) => ReorderableDelayedDragStartListener(
          key: ValueKey('drag-${rows[index]}'),
          index: index,
          child: _row(
            strings,
            rows[index],
            index: index,
            manualIndex: index,
            length: rows.length,
            manual: true,
          ),
        ),
      );
    } else {
      view = ListView.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) => _row(
          strings,
          rows[index],
          index: index,
          manualIndex: manualOrder.indexOf(rows[index]),
          length: rows.length,
          manual: false,
        ),
      );
    }
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: RefreshIndicator(onRefresh: _feed.refresh, child: view),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_feed, widget.state]),
      builder: (context, _) {
        final strings = AppStrings.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(strings.watchlistTitle),
            actions: [
              if (_feed.status == LiveStatus.reconnecting)
                Tooltip(
                  key: const Key('live-offline'),
                  message: strings.liveReconnecting,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.cloud_off),
                  ),
                ),
              _sortButton(strings),
              IconButton(
                key: const Key('alerts-button'),
                tooltip: strings.alerts,
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () => Navigator.of(context)
                    .pushNamed(const AlertsRoute().location),
              ),
              IconButton(
                tooltip: strings.refresh,
                icon: const Icon(Icons.refresh),
                onPressed: _feed.refresh,
              ),
              _appMenu(strings),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            key: const Key('add-symbol'),
            tooltip: strings.addSymbol,
            onPressed: _addSymbol,
            child: const Icon(Icons.add),
          ),
          body: Column(
            children: [
              _listChips(strings),
              // One banner per market whose prices failed, naming it with
              // its own error; its retry reloads that market only (018).
              for (final market in Market.values)
                if (_feed.errorOf(market) case final error?)
                  MaterialBanner(
                    key: ValueKey('prices-error-${market.id}'),
                    content: Text(strings.pricesError(
                      strings.marketName(market),
                      strings.errorText(error),
                    )),
                    actions: [
                      TextButton(
                        key: ValueKey('prices-retry-${market.id}'),
                        onPressed: () => _feed.refreshMarket(market),
                        child: Text(strings.retry),
                      ),
                    ],
                  ),
              Expanded(child: _buildList(strings)),
            ],
          ),
        );
      },
    );
  }
}

/// Asks for a group name; owns its text controller, so it lives as long as
/// the dialog (closing animation included).
class _GroupNameDialog extends StatefulWidget {
  const _GroupNameDialog({
    required this.title,
    required this.initial,
    required this.onSave,
  });

  final String title;
  final String initial;

  /// Returns the error of a refused name; the dialog then stays open.
  final Future<GroupNameError?> Function(String name) onSave;

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);
  GroupNameError? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final error = await widget.onSave(_controller.text);
    if (!mounted) {
      return;
    }
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const Key('group-name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: WatchGroup.maxNameLength,
        decoration: InputDecoration(
          labelText: strings.groupName,
          errorText: switch (_error) {
            null => null,
            GroupNameError.empty => strings.groupNameEmpty,
            GroupNameError.tooLong =>
              strings.groupNameTooLong(WatchGroup.maxNameLength),
            GroupNameError.duplicate => strings.groupNameDuplicate,
          },
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          key: const Key('group-name-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        TextButton(
          key: const Key('group-name-save'),
          onPressed: _save,
          child: Text(strings.save),
        ),
      ],
    );
  }
}

/// The change of one symbol since 00:00 UTC: `+2.35%` in the chart's rising
/// colour, `-1.20%` in its falling colour, `0.00%` in the neutral colour,
/// "—" while unknown.
class _ChangeText extends StatelessWidget {
  const _ChangeText({required this.symbol, required this.change});

  final String symbol;
  final double? change;

  @override
  Widget build(BuildContext context) {
    final value = change;
    final neutral = Theme.of(context).colorScheme.onSurfaceVariant;
    if (value == null) {
      return Text('—', key: Key('change-$symbol'));
    }
    final color = switch (percentSign(value)) {
      1 => CandleChartPainter.bull,
      -1 => CandleChartPainter.bear,
      _ => neutral,
    };
    return Text(
      formatPercent(value),
      key: Key('change-$symbol'),
      style: TextStyle(color: color),
    );
  }
}
