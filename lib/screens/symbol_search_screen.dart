import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/market_hub.dart';
import '../l10n/app_strings.dart';
import '../models/listing.dart';
import '../models/market_source.dart';
import '../state/coin_icon_feed.dart';
import '../widgets/coin_avatar.dart';

/// The listings of [catalogs] (source symbols per market) whose symbol or
/// coin contains [query], ignoring case on both sides (Hyperliquid `kPEPE`),
/// narrowed to [source] and [kind] when given; in [Market] order and the
/// catalog's own order, at most [max] (018 research D11).
List<Listing> searchListings(
  Map<Market, List<String>> catalogs,
  String query, {
  MarketSource? source,
  MarketKind? kind,
  int max = 100,
}) {
  final q = query.trim().toLowerCase();
  final out = <Listing>[];
  for (final market in Market.values) {
    final symbols = catalogs[market];
    if (symbols == null ||
        (source != null && market.source != source) ||
        (kind != null && market.kind != kind)) {
      continue;
    }
    for (final symbol in symbols) {
      final listing = Listing.of(market, symbol);
      if (listing == null) {
        continue;
      }
      if (q.isEmpty ||
          symbol.toLowerCase().contains(q) ||
          (listing.coin?.toLowerCase().contains(q) ?? false)) {
        out.add(listing);
        if (out.length >= max) {
          return out;
        }
      }
    }
  }
  return out;
}

/// Searches every offered market for a listing to add to the watchlist
/// (018 research D11). Pops with the chosen listing key; typed text confirmed
/// without a result is a Binance spot symbol.
class SymbolSearchScreen extends StatefulWidget {
  const SymbolSearchScreen({super.key, required this.hub, this.icons});

  /// The markets whose catalogs are searched.
  final MarketHub hub;

  /// Coin icons of the results (017); badges only without one.
  final CoinIconFeed? icons;

  @override
  State<SymbolSearchScreen> createState() => _SymbolSearchScreenState();
}

class _SymbolSearchScreenState extends State<SymbolSearchScreen> {
  static const int _maxResults = 100;

  /// The coin avatar size of a result (017 research D9).
  static const double _avatarSize = 32;

  String _query = '';
  MarketSource? _source;
  MarketKind? _kind;

  /// The loaded catalogs (sorted source symbols) and the markets whose
  /// catalog failed, kept for the screen's lifetime.
  final Map<Market, List<String>> _catalogs = {};
  final Set<Market> _failed = {};

  @override
  void initState() {
    super.initState();
    for (final market in widget.hub.markets) {
      unawaited(_load(market));
    }
  }

  Future<void> _load(Market market) async {
    try {
      final prices = await widget.hub.repositoryOf(market).fetchPrices();
      if (!mounted) {
        return;
      }
      setState(() {
        _catalogs[market] = prices.keys.toList()..sort();
        _failed.remove(market);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _failed.add(market));
    }
  }

  void _retry(Market market) {
    setState(() => _failed.remove(market));
    unawaited(_load(market));
  }

  void _submit(String value) {
    final symbol = value.trim().toUpperCase();
    if (symbol.isNotEmpty) {
      Navigator.of(context).pop(symbol);
    }
  }

  String _marketName(AppStrings strings, Market market) =>
      strings.sourceAndKind(
          market.source.displayName, strings.marketKind(market.kind));

  Widget _chips(AppStrings strings) {
    final sources = [
      for (final s in MarketSource.values)
        if (widget.hub.markets.any((m) => m.source == s)) s,
    ];
    Widget chip(String key, String label, bool selected, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            key: ValueKey(key),
            label: Text(label),
            selected: selected,
            onSelected: (_) => onTap(),
          ),
        );
    // One row of sources and one of market kinds, each scrolling on its own.
    Widget row(List<Widget> chips) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: chips),
        );
    return Column(
      children: [
        row([
          chip('search-source-all', strings.searchAll, _source == null,
              () => setState(() => _source = null)),
          for (final s in sources)
            chip('search-source-${s.id}', s.displayName, _source == s,
                () => setState(() => _source = s)),
        ]),
        row([
          chip('search-kind-all', strings.searchAll, _kind == null,
              () => setState(() => _kind = null)),
          for (final k in MarketKind.values)
            chip('search-kind-${k.name}', strings.marketKind(k), _kind == k,
                () => setState(() => _kind = k)),
        ]),
      ],
    );
  }

  Widget _result(AppStrings strings, Listing listing) {
    final key = listing.key;
    return ListTile(
      key: ValueKey('search-result-$key'),
      leading: CoinAvatar(
        key: ValueKey('search-avatar-$key'),
        symbol: key,
        size: _avatarSize,
        feed: widget.icons,
        showSource: true,
      ),
      title: Row(
        children: [
          Flexible(child: Text(listing.symbol)),
          if (listing.market.kind == MarketKind.perpetual)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                strings.perpetualMark,
                key: ValueKey('search-perp-$key'),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
        ],
      ),
      subtitle: Text(_marketName(strings, listing.market)),
      onTap: () => Navigator.of(context).pop(key),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final matches = searchListings(
      _catalogs,
      _query,
      source: _source,
      kind: _kind,
      max: _maxResults,
    );
    final failed = [
      for (final m in Market.values)
        if (_failed.contains(m)) m,
    ];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('symbol-search-field'),
          autofocus: true,
          decoration: InputDecoration(
            hintText: strings.searchHint,
            border: InputBorder.none,
          ),
          onChanged: (value) => setState(() => _query = value),
          onSubmitted: _submit,
        ),
      ),
      body: Column(
        children: [
          _chips(strings),
          for (final market in failed)
            ListTile(
              key: ValueKey('search-failed-${market.id}'),
              dense: true,
              leading: const Icon(Icons.cloud_off),
              title: Text(strings.searchFailed(_marketName(strings, market))),
              trailing: TextButton(
                key: ValueKey('search-retry-${market.id}'),
                onPressed: () => _retry(market),
                child: Text(strings.searchRetry),
              ),
            ),
          Expanded(
            child: matches.isEmpty
                ? Center(child: Text(strings.searchNoMatch))
                : ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, index) =>
                        _result(strings, matches[index]),
                  ),
          ),
        ],
      ),
    );
  }
}
