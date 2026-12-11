import 'package:flutter/foundation.dart';

import '../data/holder_supply_repository.dart';
import '../data/market_repository.dart';
import '../data/settings_store.dart';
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
/// per coin and form, shared by every chart.
///
/// A series is loaded only when a chart asks for it (`ensure()`): the stored
/// days first (`holders.<coin>.<form>`), then the source when the newest day
/// is older than expected (yesterday for BTC, eight days ago for ETH) and
/// the last try was at least [retryAfter] ago, from the newest day minus
/// [overlap]; `retry()` asks at once. Every request counts against
/// [budgetPerHour] and [budgetPerDay] for the whole app, stored with
/// `holdersRequests`, so a restart keeps counting.
class HoldersFeed extends ChangeNotifier {
  HoldersFeed({
    HolderSupplyRepository? repository,
    SettingsStore? store,
    DateTime Function()? now,
  })  : _repository = repository,
        _store = store ?? SettingsStore(),
        _now = now ?? DateTime.now;

  final HolderSupplyRepository? _repository;
  final SettingsStore _store;
  final DateTime Function() _now;

  /// The least time between two loads of a series by `ensure()`.
  static const Duration retryAfter = Duration(hours: 1);

  /// How far before the newest stored day a refresh starts, so days the
  /// source revised are taken again.
  static const int overlap = 7;

  /// Requests the app makes at most within an hour and within a day.
  static const int budgetPerHour = 6;
  static const int budgetPerDay = 12;

  /// The error of every series when the app has no holder source.
  static const MarketDataException noSource =
      MarketDataException.network('no holder source');

  /// The error of a load the budget leaves no room for (nothing requested).
  static const MarketDataException budgetUsed =
      MarketDataException.network('holder request budget used');

  /// The error of a series without stored days whose stored last try is
  /// less than [retryAfter] old (after a restart); `retry()` asks at once.
  static const MarketDataException triedRecently =
      MarketDataException.network('holder series tried within the hour');

  final Map<(HolderCoin, HolderForm), HolderSeries> _series = {};
  final Map<(HolderCoin, HolderForm), Object> _errors = {};
  final Map<(HolderCoin, HolderForm), DateTime> _attemptedAt = {};
  final Map<(HolderCoin, HolderForm), Future<void>> _inFlight = {};
  final Set<(HolderCoin, HolderForm)> _restored = {};
  Future<List<DateTime>>? _requestTimes;
  Future<Map<(HolderCoin, HolderForm), DateTime>>? _storedAttempts;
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

  /// Shows the stored days of [coin] in [form] and refreshes them when due
  /// (see the class); shares a load in flight. Never needs awaiting.
  Future<void> ensure(HolderCoin coin, HolderForm form) =>
      _run(coin, form, force: false);

  /// Loads [coin] in [form] now, within the budget; shares a load in flight.
  Future<void> retry(HolderCoin coin, HolderForm form) =>
      _run(coin, form, force: true);

  Future<void> _run(HolderCoin coin, HolderForm form, {required bool force}) {
    final repository = _repository;
    final key = (coin, form);
    if (repository == null || !coin.supports(form)) {
      return Future.value();
    }
    if (_inFlight[key] case final running?) {
      return running;
    }
    if (!force && _restored.contains(key) && !_due(coin, form)) {
      return Future.value();
    }
    final run = () async {
      try {
        if (_restored.add(key)) {
          final stored = await _store.loadHolderSeries(coin, form);
          if (stored != null && !_series.containsKey(key)) {
            _series[key] = stored;
            _changed();
          }
          final tried = (await _attempts())[key];
          final known = _attemptedAt[key];
          if (tried != null && (known == null || tried.isAfter(known))) {
            _attemptedAt[key] = tried;
          }
          if (!force && !_due(coin, form)) {
            if (!_series.containsKey(key) && !_errors.containsKey(key)) {
              // Tried within the hour before a restart: unavailable with
              // the retry rather than loading for up to an hour.
              _errors[key] = triedRecently;
            }
            return;
          }
        }
        await _fetch(repository, coin, form);
      } finally {
        _inFlight.remove(key);
        _changed();
      }
    }();
    _inFlight[key] = run;
    _changed();
    return run;
  }

  /// The stored last try per series, read once per run and kept up to date
  /// by `_fetch()`.
  Future<Map<(HolderCoin, HolderForm), DateTime>> _attempts() =>
      _storedAttempts ??= _store.loadHolderAttempts();

  /// Whether `ensure()` asks the source for [coin] in [form]: no series or
  /// one older than expected, and no try within [retryAfter].
  bool _due(HolderCoin coin, HolderForm form) {
    final now = _now().toUtc();
    final attempted = _attemptedAt[(coin, form)];
    if (attempted != null && now.difference(attempted) < retryAfter) {
      return false;
    }
    final latest = _series[(coin, form)]?.latest;
    final lag = coin == HolderCoin.btc ? 1 : 8;
    return latest == null ||
        latest.day.isBefore(DateTime.utc(now.year, now.month, now.day - lag));
  }

  Future<void> _fetch(
    HolderSupplyRepository repository,
    HolderCoin coin,
    HolderForm form,
  ) async {
    final key = (coin, form);
    final now = _now().toUtc();
    _attemptedAt[key] = now;
    // Every try is stored, a refused one too, so a restart keeps the hour.
    final attempts = await _attempts();
    attempts[key] = now;
    await _store.saveHolderAttempts(Map.of(attempts));
    final cost = repository.requestCount(coin, form);
    final times = await (_requestTimes ??= _store.loadHolderRequests());
    times.removeWhere(
      (t) => t.isAfter(now) || now.difference(t) >= const Duration(days: 1),
    );
    final lastHour =
        times.where((t) => now.difference(t) < const Duration(hours: 1)).length;
    if (lastHour + cost > budgetPerHour || times.length + cost > budgetPerDay) {
      _errors[key] = budgetUsed;
      return;
    }
    times.addAll(List.filled(cost, now));
    await _store.saveHolderRequests(List.of(times));
    final series = _series[key];
    final newest = series?.latest?.day;
    try {
      final days = await repository.fetchDays(
        coin,
        form,
        from: newest == null
            ? null
            : DateTime.utc(newest.year, newest.month, newest.day - overlap),
      );
      final merged = series == null
          ? HolderSeries(coin: coin, form: form, days: days)
          : series.merge(days);
      _series[key] = merged;
      _errors.remove(key);
      await _store.saveHolderSeries(merged);
    } on Object catch (e) {
      _errors[key] = e;
    }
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
