import 'package:material_ui/material_ui.dart';

import '../data/market_repository.dart';
import '../state/app_state.dart';
import '../util/format.dart';
import 'chart_screen.dart';
import 'symbol_search_screen.dart';

/// 首頁：自選商品清單。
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
  Map<String, double> _prices = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final prices = await widget.repository.fetchPrices();
      if (!mounted) {
        return;
      }
      setState(() {
        _prices = prices;
        _error = null;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = e.toString());
    }
  }

  Future<void> _addSymbol() async {
    final symbols = _prices.keys.toList()..sort();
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$symbol 已在自選清單中')),
    );
  }

  void _openChart(String symbol) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChartScreen(
          symbol: symbol,
          state: widget.state,
          repository: widget.repository,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      appBar: AppBar(
        title: const Text('自選商品'),
        actions: [
          IconButton(
            tooltip: '重新整理',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-symbol'),
        tooltip: '加入商品',
        onPressed: _addSymbol,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          if (error != null)
            MaterialBanner(
              content: Text('無法取得報價：$error'),
              actions: [
                TextButton(onPressed: _refresh, child: const Text('重試')),
              ],
            ),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.state,
              builder: (context, _) {
                final watchlist = widget.state.watchlist;
                if (watchlist.isEmpty) {
                  return const Center(child: Text('按右下角「＋」加入商品'));
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    itemCount: watchlist.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final symbol = watchlist[index];
                      final price = _prices[symbol];
                      return ListTile(
                        title: Text(symbol),
                        subtitle:
                            Text(price == null ? '—' : formatPrice(price)),
                        trailing: IconButton(
                          key: ValueKey('remove-$symbol'),
                          tooltip: '移除',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => widget.state.removeSymbol(symbol),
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
  }
}
