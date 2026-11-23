import 'package:material_ui/material_ui.dart';

import '../data/market_repository.dart';
import '../l10n/app_strings.dart';
import '../models/app_language.dart';
import '../state/app_state.dart';
import '../state/price_feed.dart';
import '../routing/app_routes.dart';
import '../util/format.dart';
import 'symbol_search_screen.dart';

/// Entries of the app bar menu.
enum _MenuAction { language }

/// Home screen: the watchlist.
class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({
    super.key,
    required this.state,
    required this.repository,
  });

  final AppState state;
  final MarketRepository repository;

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  /// Fetched and live prices; follows the watchlist.
  late final PriceFeed _feed = PriceFeed(repository: widget.repository);

  /// Reports the app being hidden (background, hidden browser tab) or shown.
  AppLifecycleListener? _lifecycle;

  /// Whether this page is the top route (not covered by a chart or the
  /// symbol search) and whether the app is visible; live only when both.
  bool _routeCurrent = true;
  bool _appVisible = true;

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

  Future<void> _addSymbol() async {
    final symbols = _feed.prices.keys.toList()..sort();
    final symbol = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => SymbolSearchScreen(symbols: symbols),
      ),
    );
    if (symbol == null) {
      return;
    }
    final added = await widget.state.addSymbol(symbol);
    if (!mounted) {
      return;
    }
    if (added) {
      return;
    }
    final strings = AppStrings.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.symbolAlreadyInWatchlist(symbol))),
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

  /// Opens the chart by route name so the browser URL identifies it and a
  /// page reload can restore it.
  void _openChart(String symbol) {
    Navigator.of(context).pushNamed<void>(ChartRoute(symbol).location);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _feed,
      builder: (context, _) {
        final strings = AppStrings.of(context);
        final error = _feed.error;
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
              IconButton(
                tooltip: strings.refresh,
                icon: const Icon(Icons.refresh),
                onPressed: _feed.refresh,
              ),
              PopupMenuButton<_MenuAction>(
                key: const Key('app-menu'),
                tooltip: strings.menuTooltip,
                onSelected: (action) => switch (action) {
                  _MenuAction.language => _chooseLanguage(),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: const Key('menu-language'),
                    value: _MenuAction.language,
                    child: Text(strings.language),
                  ),
                ],
              ),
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
              if (error != null)
                MaterialBanner(
                  key: const Key('prices-error'),
                  content: Text(strings.pricesError(strings.errorText(error))),
                  actions: [
                    TextButton(
                      onPressed: _feed.refresh,
                      child: Text(strings.retry),
                    ),
                  ],
                ),
              Expanded(
                child: ListenableBuilder(
                  listenable: widget.state,
                  builder: (context, _) {
                    final watchlist = widget.state.watchlist;
                    if (watchlist.isEmpty) {
                      return Center(child: Text(strings.emptyWatchlistHint));
                    }
                    final prices = _feed.prices;
                    return RefreshIndicator(
                      onRefresh: _feed.refresh,
                      child: ListView.separated(
                        itemCount: watchlist.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final symbol = watchlist[index];
                          final price = prices[symbol];
                          return ListTile(
                            title: Text(symbol),
                            subtitle: Text(
                              price == null ? '—' : formatPrice(price),
                            ),
                            trailing: IconButton(
                              key: ValueKey('remove-$symbol'),
                              tooltip: strings.remove,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () =>
                                  widget.state.removeSymbol(symbol),
                            ),
                            onTap: () => _openChart(symbol),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
