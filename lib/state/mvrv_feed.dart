import 'package:flutter/foundation.dart';

import '../data/onchain_repository.dart';
import '../indicators/mvrv.dart';
import '../models/listing.dart';

/// The Coin Metrics asset of the listing key [key]: its base coin in lower
/// case, whatever the market (018 FR-007), or null without one.
String? mvrvAssetOf(String key) => Listing.parse(key)?.coin?.toLowerCase();

/// Whether a symbol's asset has MVRV values.
enum MvrvSupport { supported, unsupported, unknown }

/// The MVRV Z-Score of one asset as the feed has it.
sealed class MvrvState {
  const MvrvState();
}

/// Not loaded yet, or a load runs without an earlier series.
final class MvrvLoading extends MvrvState {
  const MvrvLoading();
}

/// The Z-Score per UTC day; kept while a later load runs or fails.
final class MvrvReady extends MvrvState {
  const MvrvReady(this.z);

  final Map<DateTime, double> z;
}

/// The last load failed and there is no earlier series.
final class MvrvFailed extends MvrvState {
  const MvrvFailed(this.error);

  final Object error;
}

/// The loads of one asset.
class _Entry {
  Map<DateTime, double>? z;
  Object? error;
  DateTime? attemptedAt;
  Future<void>? inFlight;
}

/// MVRV Z-Scores per asset for the whole app (012 research D3, D4): the
/// catalog of supported assets once per run, one series per asset shared by
/// every chart, loaded again only while yesterday's value is missing (at most
/// hourly) or on a retry. Nothing is stored on disk.
class MvrvFeed extends ChangeNotifier {
  MvrvFeed({OnChainRepository? repository, DateTime Function()? now})
      : _repository = repository,
        _now = now ?? DateTime.now;

  final OnChainRepository? _repository;
  final DateTime Function() _now;

  /// The least time between loads while yesterday's value is missing, and
  /// between catalog attempts after a failure.
  static const Duration retryAfter = Duration(hours: 1);

  Set<String>? _catalog;
  DateTime? _catalogFailedAt;
  Future<void>? _catalogLoad;
  final Map<String, _Entry> _entries = {};
  bool _disposed = false;

  /// Whether the base coin of the listing key [symbol] has MVRV values,
  /// whatever its market (018 FR-007).
  MvrvSupport support(String symbol) {
    final asset = mvrvAssetOf(symbol);
    if (_repository == null || asset == null) {
      return MvrvSupport.unsupported;
    }
    final catalog = _catalog;
    if (catalog == null) {
      return MvrvSupport.unknown;
    }
    return catalog.contains(asset)
        ? MvrvSupport.supported
        : MvrvSupport.unsupported;
  }

  /// Loads the catalog once per run; after a failure, again only when the
  /// failure is at least [retryAfter] old.
  Future<void> ensureCatalog() {
    if (_repository == null || _catalog != null) {
      return Future.value();
    }
    final failedAt = _catalogFailedAt;
    if (failedAt != null && _now().difference(failedAt) < retryAfter) {
      return Future.value();
    }
    return _loadCatalog();
  }

  Future<void> _loadCatalog() {
    final repository = _repository;
    if (repository == null) {
      return Future.value();
    }
    return _catalogLoad ??= () async {
      try {
        final catalog = await repository.fetchMvrvAssets();
        _catalog = catalog;
        _catalogFailedAt = null;
      } on Object {
        _catalogFailedAt = _now();
      } finally {
        _catalogLoad = null;
      }
      _changed();
    }();
  }

  /// Loads [asset] when there is no series yet, or when the series lacks
  /// yesterday (UTC) and the last attempt is at least [retryAfter] old.
  Future<void> ensure(String asset) {
    if (_repository == null) {
      return Future.value();
    }
    final entry = _entries[asset];
    if (entry == null || entry.z == null) {
      return _load(asset);
    }
    if (entry.inFlight case final running?) {
      return running;
    }
    final now = _now().toUtc();
    final yesterday = DateTime.utc(now.year, now.month, now.day)
        .subtract(const Duration(days: 1));
    final newest = entry.z!.keys
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final complete = newest != null && !newest.isBefore(yesterday);
    final attempted = entry.attemptedAt;
    if (complete ||
        (attempted != null && now.difference(attempted) < retryAfter)) {
      return Future.value();
    }
    return _load(asset);
  }

  /// Loads [asset] now, and a failed catalog too.
  Future<void> retry(String asset) async {
    final catalog =
        _catalog == null && _catalogFailedAt != null ? _loadCatalog() : null;
    await _load(asset);
    await catalog;
  }

  /// The state of [asset].
  MvrvState stateOf(String asset) {
    final entry = _entries[asset];
    if (entry == null) {
      return const MvrvLoading();
    }
    if (entry.z case final z?) {
      return MvrvReady(z);
    }
    if (entry.error case final error? when entry.inFlight == null) {
      return MvrvFailed(error);
    }
    return const MvrvLoading();
  }

  Future<void> _load(String asset) {
    final repository = _repository;
    if (repository == null) {
      return Future.value();
    }
    final entry = _entries.putIfAbsent(asset, _Entry.new);
    if (entry.inFlight case final running?) {
      return running;
    }
    final load = () async {
      try {
        final days = await repository.fetchMvrvDays(asset);
        entry
          ..z = mvrvZScore(days)
          ..error = null;
      } on Object catch (e) {
        entry.error = e;
      } finally {
        entry
          ..attemptedAt = _now().toUtc()
          ..inFlight = null;
      }
      _changed();
    }();
    entry.inFlight = load;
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
