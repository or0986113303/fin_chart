import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/candle_merge.dart';
import '../data/market_repository.dart';
import '../models/candle.dart';

/// Candles of one symbol for the chart page: loads, live updates, catching
/// up and pausing, without gaps or updates of a previous interval.
///
/// The live stream is opened before every fetch; updates that arrive while a
/// fetch runs are buffered and merged into its result, so no candle is lost
/// between the two. A request id discards fetches that are no longer current.
class CandleFeed extends ChangeNotifier {
  CandleFeed({
    required this.repository,
    required this.symbol,
    required String interval,
  }) : _interval = interval;

  final MarketRepository repository;
  final String symbol;

  String _interval;
  List<Candle>? _candles;
  Object? _error;
  bool _loading = false;
  LiveStatus? _status;
  int _viewResetCount = 0;

  StreamSubscription<LiveEvent<CandleUpdate>>? _subscription;
  int _requestId = 0;
  bool _fetching = false;
  final List<Candle> _buffer = [];
  bool _disposed = false;
  bool _paused = false;

  /// The selected interval.
  String get interval => _interval;

  /// `null` until the first successful load.
  List<Candle>? get candles => _candles;

  /// Error of the last load; cleared when a load starts.
  Object? get error => _error;

  /// Whether a load (not a catch-up) is running.
  bool get loading => _loading;

  /// `null` when the source has no live data or the feed is not started.
  LiveStatus? get status => _status;

  /// Incremented when a load succeeds; the chart resets its view on a change.
  int get viewResetCount => _viewResetCount;

  /// Subscribes to live updates, then loads.
  void start() {
    _subscribe();
    unawaited(_fetch(load: true));
  }

  /// Switches to [interval]: drops the old updates, subscribes, loads.
  void select(String interval) {
    if (interval == _interval) {
      return;
    }
    _interval = interval;
    _requestId++;
    _fetching = false;
    _buffer.clear();
    _subscribe();
    unawaited(_fetch(load: true));
  }

  /// Loads again (refresh button, retry); keeps the subscription.
  Future<void> reload() => _fetch(load: true);

  /// Stops live updates (page hidden): cancels the subscription and discards
  /// a fetch that is still running.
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
    _loading = false;
    notifyListeners();
  }

  /// Resumes live updates and catches up (page shown again); loads instead
  /// when no load has succeeded yet.
  void resume() {
    if (!_paused || _disposed) {
      return;
    }
    _paused = false;
    _subscribe();
    unawaited(_fetch(load: _candles == null));
  }

  void _subscribe() {
    unawaited(_subscription?.cancel());
    _status = null;
    _subscription = repository.watchCandles(symbol, _interval).listen(_onEvent);
  }

  void _onEvent(LiveEvent<CandleUpdate> event) {
    switch (event) {
      case LiveUpdate(:final value):
        _onUpdate(value);
      case LiveStatusChanged(:final status):
        _status = status;
        notifyListeners();
      case LiveResumed():
        _onResumed();
    }
  }

  /// A new connection may have missed messages: catch up. During a load the
  /// load starts again (its fetch may predate the gap); after a failed load
  /// the error page stays until the user retries.
  void _onResumed() {
    if (_loading) {
      unawaited(_fetch(load: true));
    } else if (_candles != null) {
      unawaited(_fetch(load: false));
    }
  }

  void _onUpdate(CandleUpdate update) {
    if (update.symbol.toUpperCase() != symbol.toUpperCase() ||
        update.interval != _interval) {
      return;
    }
    if (_fetching) {
      _buffer.add(update.candle);
      return;
    }
    final candles = _candles;
    if (candles == null) {
      // No load has succeeded and none is running: the next load fetches it.
      return;
    }
    final merged = mergeCandle(candles, update.candle);
    if (merged != null) {
      _candles = merged;
      notifyListeners();
    }
  }

  /// Fetches the candles; a [load] shows progress and errors and resets the
  /// view, a catch-up does neither.
  Future<void> _fetch({required bool load}) async {
    final id = ++_requestId;
    _fetching = true;
    if (load) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    final List<Candle> result;
    try {
      result = await repository.fetchCandles(symbol, _interval);
    } catch (e) {
      if (_disposed || id != _requestId) {
        return;
      }
      _fetching = false;
      if (load) {
        _buffer.clear();
        _loading = false;
        _error = e;
      } else if (_candles case final candles?) {
        // A failed catch-up keeps the current candles plus what arrived.
        _candles = mergeCandles(candles, _buffer);
        _buffer.clear();
      }
      notifyListeners();
      return;
    }
    if (_disposed || id != _requestId) {
      return;
    }
    _candles = mergeCandles(result, _buffer);
    _buffer.clear();
    _fetching = false;
    if (load) {
      _loading = false;
      _viewResetCount++;
    }
    notifyListeners();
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
