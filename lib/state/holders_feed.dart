import 'package:flutter/foundation.dart';

import '../data/holder_supply_repository.dart';
import '../data/market_repository.dart';
import '../models/holder_supply.dart';

/// One series of the holder feed as it stands (029 data-model.md
/// "HoldersFeed.stateOf").
sealed class HoldersState {
  const HoldersState();
}

/// No series yet: never asked for, or the first load runs.
final class HoldersLoading extends HoldersState {
  const HoldersLoading();
}

/// A series; kept while a later load runs or fails.
final class HoldersReady extends HoldersState {
  const HoldersReady(this.series);

  final HolderSeries series;
}

/// The last load failed (or there is no source) and there is no series.
final class HoldersFailed extends HoldersState {
  const HoldersFailed(this.error);

  final Object error;
}

/// The daily holder supply for the whole app (029 research D5), one series
/// per coin and form, shared by every chart. A series is loaded only when a
/// chart asks for it (`ensure()`); a failed load is tried again by
/// `ensure()` only after [retryAfter], or at once by `retry()`.
class HoldersFeed extends ChangeNotifier {
  HoldersFeed({HolderSupplyRepository? repository, DateTime Function()? now})
      : _repository = repository,
        _now = now ?? DateTime.now;

  final HolderSupplyRepository? _repository;
  final DateTime Function() _now;

  /// The least time between loads of a series that failed.
  static const Duration retryAfter = Duration(hours: 1);

  /// The error of every series when the app has no holder source.
  static const MarketDataException noSource =
      MarketDataException.network('no holder source');

  final Map<(HolderCoin, HolderForm), HolderSeries> _series = {};
  final Map<(HolderCoin, HolderForm), Object> _errors = {};
  final Map<(HolderCoin, HolderForm), DateTime> _attemptedAt = {};
  final Map<(HolderCoin, HolderForm), Future<void>> _inFlight = {};
  bool _disposed = false;

  /// The state of [coin] in [form].
  HoldersState stateOf(HolderCoin coin, HolderForm form) {
    final key = (coin, form);
    if (_series[key] case final series?) {
      return HoldersReady(series);
    }
    if (_repository == null) {
      return const HoldersFailed(noSource);
    }
    if (_errors[key] case final error? when !_inFlight.containsKey(key)) {
      return HoldersFailed(error);
    }
    return const HoldersLoading();
  }

  /// Loads [coin] in [form] when there is no series yet and no load failed
  /// within [retryAfter]; shares a load in flight. Never needs awaiting.
  Future<void> ensure(HolderCoin coin, HolderForm form) {
    final key = (coin, form);
    if (_repository == null || !coin.supports(form)) {
      return Future.value();
    }
    if (_inFlight[key] case final running?) {
      return running;
    }
    final attempted = _attemptedAt[key];
    if (_series.containsKey(key) ||
        (attempted != null &&
            _now().toUtc().difference(attempted) < retryAfter)) {
      return Future.value();
    }
    return _load(coin, form);
  }

  /// Loads [coin] in [form] now; shares a load in flight.
  Future<void> retry(HolderCoin coin, HolderForm form) {
    if (_repository == null || !coin.supports(form)) {
      return Future.value();
    }
    return _inFlight[(coin, form)] ?? _load(coin, form);
  }

  Future<void> _load(HolderCoin coin, HolderForm form) {
    final repository = _repository!;
    final key = (coin, form);
    final load = () async {
      try {
        final days = await repository.fetchDays(coin, form);
        _series[key] = HolderSeries(coin: coin, form: form, days: days);
        _errors.remove(key);
      } on Object catch (e) {
        _errors[key] = e;
      } finally {
        _attemptedAt[key] = _now().toUtc();
        _inFlight.remove(key);
      }
      _changed();
    }();
    _inFlight[key] = load;
    _changed();
    return load;
  }

  void _changed() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
