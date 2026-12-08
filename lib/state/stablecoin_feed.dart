import 'package:flutter/foundation.dart';

import '../data/onchain_repository.dart';
import '../models/stablecoin.dart';

/// The stablecoin issuance and redemption as the feed has it (024
/// data-model.md "StablecoinState").
sealed class StablecoinState {
  const StablecoinState();
}

/// No series yet: never loaded, the first load runs, or no repository.
final class StablecoinLoading extends StablecoinState {
  const StablecoinLoading();
}

/// A series; kept while a later load runs or fails.
final class StablecoinReady extends StablecoinState {
  const StablecoinReady(this.series);

  final StablecoinSeries series;
}

/// The last load failed and there is no earlier series.
final class StablecoinFailed extends StablecoinState {
  const StablecoinFailed(this.error);

  final Object error;
}

/// The daily stablecoin issuance and redemption for the whole app (024
/// research D4): one series shared by every chart, loaded again only while
/// a coin lacks yesterday (at most hourly) or on a retry. Nothing is stored
/// on disk.
class StablecoinFeed extends ChangeNotifier {
  StablecoinFeed({OnChainRepository? repository, DateTime Function()? now})
      : _repository = repository,
        _now = now ?? DateTime.now;

  final OnChainRepository? _repository;
  final DateTime Function() _now;

  /// The least time between loads while yesterday is missing.
  static const Duration retryAfter = Duration(hours: 1);

  StablecoinSeries? _series;
  Object? _error;
  DateTime? _attemptedAt;
  Future<void>? _inFlight;
  bool _disposed = false;

  /// The current state.
  StablecoinState get state {
    if (_series case final series?) {
      return StablecoinReady(series);
    }
    if (_error case final error? when _inFlight == null) {
      return StablecoinFailed(error);
    }
    return const StablecoinLoading();
  }

  /// Loads when there is no series yet, or when some coin lacks yesterday
  /// (UTC) and the last attempt is at least [retryAfter] old; shares a load
  /// in flight.
  Future<void> ensure() {
    if (_repository == null) {
      return Future.value();
    }
    if (_inFlight case final running?) {
      return running;
    }
    final series = _series;
    if (series == null) {
      return _load();
    }
    final now = _now().toUtc();
    final yesterday = DateTime.utc(now.year, now.month, now.day)
        .subtract(const Duration(days: 1));
    final complete = Stablecoin.values.every((coin) {
      final days = series[coin];
      return days != null && days.keys.any((day) => !day.isBefore(yesterday));
    });
    final attempted = _attemptedAt;
    if (complete ||
        (attempted != null && now.difference(attempted) < retryAfter)) {
      return Future.value();
    }
    return _load();
  }

  /// Loads now; shares a load in flight.
  Future<void> retry() => _load();

  Future<void> _load() {
    final repository = _repository;
    if (repository == null) {
      return Future.value();
    }
    if (_inFlight case final running?) {
      return running;
    }
    final load = () async {
      try {
        _series = await repository.fetchStablecoinDays();
        _error = null;
      } on Object catch (e) {
        _error = e;
      } finally {
        _attemptedAt = _now().toUtc();
        _inFlight = null;
      }
      _changed();
    }();
    _inFlight = load;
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
