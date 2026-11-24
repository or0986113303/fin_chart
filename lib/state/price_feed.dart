import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/market_repository.dart';
import '../models/day_open.dart';

/// Prices for the watchlist page: the fetched prices of every symbol,
/// overlaid with live prices of the watchlist symbols, and the change of
/// each watchlist symbol since 00:00 UTC.
///
/// Like `CandleFeed`, the live stream is opened before every fetch and the
/// prices that arrive during the fetch are applied after it, so a buffered
/// (newer) price wins over the fetched one.
///
/// The day opens are fetched after every price fetch (whatever its result),
/// retried after [dayOpenRetryDelays] when the fetch fails, and fetched
/// again shortly after every 00:00 UTC.
class PriceFeed extends ChangeNotifier {
  PriceFeed({required this.repository, DateTime Function()? now})
      : now = now ?? DateTime.now;

  final MarketRepository repository;

  /// The clock (replaced in tests); used in UTC.
  final DateTime Function() now;

  /// Waits before the retries of a failed day-open fetch; after the last one
  /// fails, day opens of an earlier day are dropped.
  static const List<Duration> dayOpenRetryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  /// How long after 00:00 UTC the day opens are fetched again.
  static const Duration afterMidnight = Duration(seconds: 1);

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

  Map<String, DayOpen> _dayOpens = const {};
  int _dayRequestId = 0;
  int _dayRetries = 0;
  Timer? _dayRetryTimer;
  Timer? _midnightTimer;

  /// All prices from the last fetch, overlaid with live prices (the symbol
  /// search reads the keys).
  Map<String, double> get prices => _prices;

  /// Error of the last price fetch; day-open failures never set it.
  Object? get error => _error;

  /// `null` when the source has no live data or nothing is subscribed.
  LiveStatus? get status => _status;

  /// The day opens of the current symbols. Kept while a failed fetch is
  /// retried; those of an earlier UTC day are dropped once the retries gave
  /// up.
  Map<String, DayOpen> get dayOpens => _dayOpens;

  /// The change in percent since 00:00 UTC of every symbol with a price and
  /// a day open.
  Map<String, double> get changes => {
        for (final MapEntry(key: symbol, value: open) in _dayOpens.entries)
          if (dayChangePercent(_prices[symbol], open) case final change?)
            symbol: change,
      };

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

  /// Stops live updates (page not visible): cancels the subscription, the
  /// day-open timers and discards fetches that are still running.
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
    _stopDayOpens();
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
      _startDayOpens();
      return;
    }
    if (_disposed || id != _requestId) {
      return;
    }
    _applyBuffer(result);
    _error = null;
    notifyListeners();
    _startDayOpens();
  }

  /// [base] overlaid with the buffered live prices; ends the buffering.
  void _applyBuffer(Map<String, double> base) {
    _prices = {...base, ..._buffer};
    _buffer.clear();
    _fetching = false;
  }

  /// A fresh day-open fetch with a full set of retries; cancels pending
  /// retries and the midnight timer.
  void _startDayOpens() {
    _stopDayOpens();
    _dayRetries = 0;
    unawaited(_fetchDayOpens());
  }

  /// Cancels the day-open timers and discards a running day-open fetch.
  void _stopDayOpens() {
    _dayRequestId++;
    _dayRetryTimer?.cancel();
    _dayRetryTimer = null;
    _midnightTimer?.cancel();
    _midnightTimer = null;
  }

  Future<void> _fetchDayOpens() async {
    final id = ++_dayRequestId;
    final symbols = _symbols ?? const <String>{};
    final Map<String, DayOpen> result;
    try {
      result = await repository.fetchDayOpens(symbols);
    } catch (_) {
      if (_disposed || id != _dayRequestId) {
        return;
      }
      _onDayOpensFailed();
      return;
    }
    if (_disposed || id != _dayRequestId) {
      return;
    }
    _dayOpens = result;
    _dayRetries = 0;
    _armMidnight();
    notifyListeners();
  }

  void _onDayOpensFailed() {
    if (_dayRetries < dayOpenRetryDelays.length) {
      final delay = dayOpenRetryDelays[_dayRetries++];
      _dayRetryTimer = Timer(delay, () {
        _dayRetryTimer = null;
        unawaited(_fetchDayOpens());
      });
      return;
    }
    // Given up: an open of an earlier day would show a wrong change.
    final today = now();
    final kept = {
      for (final entry in _dayOpens.entries)
        if (entry.value.isFor(today)) entry.key: entry.value,
    };
    _armMidnight();
    if (kept.length != _dayOpens.length) {
      _dayOpens = kept;
      notifyListeners();
    }
  }

  /// Schedules a fresh day-open fetch for [afterMidnight] past the next
  /// 00:00 UTC.
  void _armMidnight() {
    _midnightTimer?.cancel();
    final utc = now().toUtc();
    final next = DateTime.utc(utc.year, utc.month, utc.day + 1);
    _midnightTimer = Timer(next.difference(utc) + afterMidnight, () {
      _midnightTimer = null;
      _dayRetries = 0;
      unawaited(_fetchDayOpens());
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _stopDayOpens();
    super.dispose();
  }
}
