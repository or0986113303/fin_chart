import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/market_repository.dart';

/// Prices for the watchlist page: the fetched prices of every symbol,
/// overlaid with live prices of the watchlist symbols.
///
/// Like `CandleFeed`, the live stream is opened before every fetch and the
/// prices that arrive during the fetch are applied after it, so a buffered
/// (newer) price wins over the fetched one.
class PriceFeed extends ChangeNotifier {
  PriceFeed({required this.repository});

  final MarketRepository repository;

  Map<String, double> _prices = const {};
  Object? _error;
  LiveStatus? _status;

  Set<String>? _symbols;
  StreamSubscription<LiveEvent<PriceUpdate>>? _subscription;
  int _requestId = 0;
  bool _fetching = false;
  final Map<String, double> _buffer = {};
  bool _disposed = false;
  bool _paused = false;

  /// All prices from the last fetch, overlaid with live prices (the symbol
  /// search reads the keys).
  Map<String, double> get prices => _prices;

  /// Error of the last fetch.
  Object? get error => _error;

  /// `null` when the source has no live data or nothing is subscribed.
  LiveStatus? get status => _status;

  /// Follows [symbols] live; resubscribes and fetches when the set differs.
  /// While paused the set is only remembered for [resume].
  void setSymbols(Set<String> symbols) {
    final current = _symbols;
    if (current != null && setEquals(current, symbols)) {
      return;
    }
    _symbols = Set.of(symbols);
    if (_paused) {
      return;
    }
    _subscribe();
    unawaited(_fetch());
  }

  /// Fetches again (pull to refresh); keeps the subscription.
  Future<void> refresh() => _fetch();

  /// Stops live updates (page not visible): cancels the subscription and
  /// discards a fetch that is still running.
  void pause() {
    if (_paused || _disposed) {
      return;
    }
    _paused = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _requestId++;
    _fetching = false;
    _buffer.clear();
    _status = null;
    notifyListeners();
  }

  /// Resumes live updates and catches up (page visible again).
  void resume() {
    if (!_paused || _disposed) {
      return;
    }
    _paused = false;
    _subscribe();
    unawaited(_fetch());
  }

  void _subscribe() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _status = null;
    final symbols = _symbols;
    if (symbols == null || symbols.isEmpty) {
      return;
    }
    _subscription = repository.watchPrices(symbols).listen(_onEvent);
  }

  void _onEvent(LiveEvent<PriceUpdate> event) {
    switch (event) {
      case LiveUpdate(:final value):
        _onUpdate(value);
      case LiveStatusChanged(:final status):
        _status = status;
        notifyListeners();
      case LiveResumed():
        // A new connection may have missed prices: catch up.
        unawaited(_fetch());
    }
  }

  void _onUpdate(PriceUpdate update) {
    final symbol = update.symbol.toUpperCase();
    if (!(_symbols?.contains(symbol) ?? false)) {
      return;
    }
    if (_fetching) {
      _buffer[symbol] = update.price;
      return;
    }
    _prices = {..._prices, symbol: update.price};
    notifyListeners();
  }

  Future<void> _fetch() async {
    final id = ++_requestId;
    _fetching = true;
    final Map<String, double> result;
    try {
      result = await repository.fetchPrices();
    } catch (e) {
      if (_disposed || id != _requestId) {
        return;
      }
      _applyBuffer(_prices);
      _error = e;
      notifyListeners();
      return;
    }
    if (_disposed || id != _requestId) {
      return;
    }
    _applyBuffer(result);
    _error = null;
    notifyListeners();
  }

  /// [base] overlaid with the buffered live prices; ends the buffering.
  void _applyBuffer(Map<String, double> base) {
    _prices = {...base, ..._buffer};
    _buffer.clear();
    _fetching = false;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }
}
