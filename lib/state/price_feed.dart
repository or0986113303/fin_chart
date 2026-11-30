import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/market_hub.dart';
import '../data/market_repository.dart';
import '../models/day_open.dart';
import '../models/listing.dart';

/// Prices for the watchlist page: the price of every watched listing and its
/// change since 00:00 UTC, keyed by listing key, per market (018 research
/// D9, D10).
///
/// Per market in use there is one live stream, one price fetch and one
/// day-open loop. Repositories speak source symbols, this feed speaks
/// listing keys: keys are turned into `Listing.symbol` for the repository and
/// its answers back into keys of that market; a source symbol not watched is
/// dropped.
///
/// Like `CandleFeed`, a market's live stream is opened before every fetch
/// and the prices that arrive during the fetch are applied after it, so a
/// buffered (newer) price wins over the fetched one.
///
/// Day opens are fetched after every price fetch of a market (whatever its
/// result), only for rows without an open of the current UTC day, and merged;
/// a failed fetch, or rows still missing after a successful one, are retried
/// after [dayOpenRetryDelays]; every row is fetched again shortly after
/// every 00:00 UTC.
class PriceFeed extends ChangeNotifier {
  PriceFeed({required this.hub, DateTime Function()? now})
      : now = now ?? DateTime.now;

  /// The repositories of the offered markets.
  final MarketHub hub;

  /// The clock (replaced in tests); used in UTC.
  final DateTime Function() now;

  /// Waits before the retries of a day-open fetch that failed or left rows
  /// missing; after the last one, day opens of an earlier day are dropped.
  static const List<Duration> dayOpenRetryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  /// How long after 00:00 UTC the day opens are fetched again.
  static const Duration afterMidnight = Duration(seconds: 1);

  Map<String, double> _prices = const {};
  Map<String, DayOpen> _dayOpens = const {};

  Set<String>? _symbols;
  final Map<Market, _MarketFeed> _markets = {};
  bool _disposed = false;
  bool _paused = false;

  /// The prices of the watched listings, overlaid with live prices.
  Map<String, double> get prices => _prices;

  /// The first error of the last price fetch of a market in use, in [Market]
  /// order; day-open failures never set it.
  Object? get error => [
        for (final m in _inUse)
          if (m.error case final error?) error,
      ].firstOrNull;

  /// The worst status of the markets in use (`reconnecting` if any is);
  /// `null` when nothing is subscribed.
  LiveStatus? get status {
    final statuses = {for (final m in _inUse) m.status};
    for (final s in const [
      LiveStatus.reconnecting,
      LiveStatus.connecting,
      LiveStatus.live,
    ]) {
      if (statuses.contains(s)) {
        return s;
      }
    }
    return null;
  }

  /// The status of [market]'s live stream; null when the market is not in
  /// use or nothing was reported yet (018 research D10).
  LiveStatus? statusOf(Market market) => _markets[market]?.status;

  /// The error of the last price fetch of [market], or null when it
  /// succeeded or the market is not in use.
  Object? errorOf(Market market) => _markets[market]?.error;

  /// The day opens of the watched listings. Kept while a fetch is retried;
  /// those of an earlier UTC day are dropped once the retries gave up.
  Map<String, DayOpen> get dayOpens => _dayOpens;

  /// The change in percent since 00:00 UTC of every listing with a price and
  /// a day open.
  Map<String, double> get changes => {
        for (final MapEntry(key: key, value: open) in _dayOpens.entries)
          if (dayChangePercent(_prices[key], open) case final change?)
            key: change,
      };

  Iterable<_MarketFeed> get _inUse => [
        for (final market in Market.values)
          if (_markets[market] case final m?) m,
      ];

  /// Follows the listing [keys] live; per market whose listings changed it
  /// resubscribes and fetches. While paused the set is only remembered for
  /// [resume].
  void setSymbols(Set<String> keys) {
    final current = _symbols;
    if (current != null && setEquals(current, keys)) {
      return;
    }
    _symbols = Set.of(keys);
    if (_paused) {
      return;
    }
    _apply(restartAll: false);
  }

  /// Fetches every market in use again (pull to refresh); keeps the
  /// subscriptions.
  Future<void> refresh() => Future.wait([for (final m in _inUse) _fetch(m)]);

  /// Fetches [market]'s prices again (its error banner's retry, 018
  /// 2026-11-30); keeps the subscriptions; a market not in use does nothing.
  Future<void> refreshMarket(Market market) async {
    final m = _markets[market];
    if (m != null) {
      await _fetch(m);
    }
  }

  /// Stops live updates (page not visible): cancels the subscriptions, the
  /// day-open timers and discards fetches that are still running.
  void pause() {
    if (_paused || _disposed) {
      return;
    }
    _paused = true;
    for (final m in _markets.values) {
      m.stop();
    }
    notifyListeners();
  }

  /// Resumes live updates and catches up (page visible again).
  void resume() {
    if (!_paused || _disposed) {
      return;
    }
    _paused = false;
    _apply(restartAll: true);
  }

  /// Brings the market feeds in line with the current keys: markets no longer
  /// used are stopped and their rows dropped; markets whose listings changed
  /// (all of them with [restartAll]) resubscribe and fetch.
  void _apply({required bool restartAll}) {
    final byMarket = <Market, Set<Listing>>{};
    for (final key in _symbols ?? const <String>{}) {
      if (Listing.parse(key) case final listing?) {
        (byMarket[listing.market] ??= {}).add(listing);
      }
    }
    for (final market in [..._markets.keys]) {
      if (!byMarket.containsKey(market)) {
        _markets.remove(market)!.stop();
      }
    }
    final watched = {
      for (final listings in byMarket.values)
        for (final l in listings) l.key,
    };
    _prices = {
      for (final e in _prices.entries)
        if (watched.contains(e.key)) e.key: e.value,
    };
    _dayOpens = {
      for (final e in _dayOpens.entries)
        if (watched.contains(e.key)) e.key: e.value,
    };
    for (final MapEntry(key: market, value: listings) in byMarket.entries) {
      final existing = _markets[market];
      if (existing != null &&
          !restartAll &&
          setEquals(existing.listings, listings)) {
        continue;
      }
      existing?.stop();
      final m = _markets[market] = _MarketFeed(
        market,
        hub.repositoryOf(market),
        listings,
      );
      _subscribe(m);
      unawaited(_fetch(m));
    }
    notifyListeners();
  }

  void _subscribe(_MarketFeed m) {
    m.subscription = m.repository
        .watchPrices({for (final l in m.listings) l.symbol}).listen(
            (event) => _onEvent(m, event));
  }

  void _onEvent(_MarketFeed m, LiveEvent<PriceUpdate> event) {
    if (m.stopped) {
      return;
    }
    switch (event) {
      case LiveUpdate(:final value):
        _onUpdate(m, value);
      case LiveStatusChanged(:final status):
        m.status = status;
        notifyListeners();
      case LiveResumed():
        // A new connection may have missed prices: catch up.
        unawaited(_fetch(m));
    }
  }

  void _onUpdate(_MarketFeed m, PriceUpdate update) {
    final key = m.keyOf(update.symbol);
    if (key == null) {
      return;
    }
    if (m.fetching) {
      m.buffer[key] = update.price;
      return;
    }
    _prices = {..._prices, key: update.price};
    notifyListeners();
  }

  Future<void> _fetch(_MarketFeed m) async {
    if (m.stopped) {
      return;
    }
    final id = ++m.requestId;
    m.fetching = true;
    Map<String, double>? fetched;
    Object? error;
    try {
      final result = await m.repository.fetchPrices();
      fetched = {
        for (final MapEntry(key: symbol, value: price) in result.entries)
          if (m.keyOf(symbol) case final key?) key: price,
      };
    } catch (e) {
      error = e;
    }
    if (_disposed || m.stopped || id != m.requestId) {
      return;
    }
    // A successful fetch replaces the market's prices; a failed one keeps
    // them. Buffered live prices win either way.
    final base = fetched ??
        {
          for (final key in m.keys)
            if (_prices[key] case final price?) key: price,
        };
    _prices = {
      for (final e in _prices.entries)
        if (!m.keys.contains(e.key)) e.key: e.value,
      ...base,
      ...m.buffer,
    };
    m.buffer.clear();
    m.fetching = false;
    m.error = error;
    notifyListeners();
    _startDayOpens(m);
  }

  /// A fresh day-open fetch with a full set of retries; cancels pending
  /// retries and the midnight timer.
  void _startDayOpens(_MarketFeed m) {
    m.stopDayOpens();
    m.dayRetries = 0;
    unawaited(_fetchDayOpens(m, everyRow: false));
  }

  /// Fetches the day opens of the market's rows without an open of the
  /// current UTC day ([everyRow]: of every row) and merges the answer.
  Future<void> _fetchDayOpens(_MarketFeed m, {required bool everyRow}) async {
    final id = ++m.dayRequestId;
    final today = now();
    final wanted = {
      for (final key in m.keys)
        if (everyRow || !(_dayOpens[key]?.isFor(today) ?? false)) key,
    };
    if (wanted.isEmpty) {
      m.dayRetries = 0;
      _armMidnight(m);
      return;
    }
    final Map<String, DayOpen> answer;
    try {
      answer = await m.repository.fetchDayOpens({
        for (final l in m.listings)
          if (wanted.contains(l.key)) l.symbol,
      });
    } catch (_) {
      if (_disposed || m.stopped || id != m.dayRequestId) {
        return;
      }
      _onDayOpensMissing(m);
      return;
    }
    if (_disposed || m.stopped || id != m.dayRequestId) {
      return;
    }
    final merged = {
      for (final MapEntry(key: symbol, value: open) in answer.entries)
        if (m.keyOf(symbol) case final key? when wanted.contains(key))
          key: open,
    };
    if (merged.isNotEmpty) {
      _dayOpens = {..._dayOpens, ...merged};
      notifyListeners();
    }
    // An answer with an open of an earlier day counts as missing too.
    if (merged.values.where((open) => open.isFor(today)).length <
        wanted.length) {
      _onDayOpensMissing(m);
      return;
    }
    m.dayRetries = 0;
    _armMidnight(m);
  }

  /// A day-open fetch failed or left rows missing: retried after the next
  /// delay of [dayOpenRetryDelays]; after the last, opens of an earlier day
  /// are dropped and only the midnight fetch remains.
  void _onDayOpensMissing(_MarketFeed m) {
    if (m.dayRetries < dayOpenRetryDelays.length) {
      final delay = dayOpenRetryDelays[m.dayRetries++];
      m.dayRetryTimer = Timer(delay, () {
        m.dayRetryTimer = null;
        unawaited(_fetchDayOpens(m, everyRow: false));
      });
      return;
    }
    // Given up: an open of an earlier day would show a wrong change.
    final today = now();
    final stale = {
      for (final key in m.keys)
        if (_dayOpens[key] case final open? when !open.isFor(today)) key,
    };
    _armMidnight(m);
    if (stale.isNotEmpty) {
      _dayOpens = {
        for (final e in _dayOpens.entries)
          if (!stale.contains(e.key)) e.key: e.value,
      };
      notifyListeners();
    }
  }

  /// Schedules a fetch of every row for [afterMidnight] past the next
  /// 00:00 UTC.
  void _armMidnight(_MarketFeed m) {
    m.midnightTimer?.cancel();
    final utc = now().toUtc();
    final next = DateTime.utc(utc.year, utc.month, utc.day + 1);
    m.midnightTimer = Timer(next.difference(utc) + afterMidnight, () {
      m.midnightTimer = null;
      m.dayRetries = 0;
      unawaited(_fetchDayOpens(m, everyRow: true));
    });
  }

  @override
  void dispose() {
    _disposed = true;
    for (final m in _markets.values) {
      m.stop();
    }
    super.dispose();
  }
}

/// The state of one market in use: its watched listings, live subscription,
/// fetch bookkeeping and day-open timers.
class _MarketFeed {
  _MarketFeed(this.market, this.repository, Set<Listing> listings)
      : listings = Set.unmodifiable(listings),
        keys = {for (final l in listings) l.key},
        _keyOf = {for (final l in listings) l.symbol: l.key};

  final Market market;
  final MarketRepository repository;
  final Set<Listing> listings;
  final Set<String> keys;

  /// Source symbol → listing key of the watched listings.
  final Map<String, String> _keyOf;

  StreamSubscription<LiveEvent<PriceUpdate>>? subscription;
  LiveStatus? status;
  Object? error;
  bool stopped = false;

  int requestId = 0;
  bool fetching = false;
  final Map<String, double> buffer = {};

  int dayRequestId = 0;
  int dayRetries = 0;
  Timer? dayRetryTimer;
  Timer? midnightTimer;

  /// The listing key of a source [symbol] of this market, or null when it is
  /// not watched.
  String? keyOf(String symbol) {
    final key = Listing.of(market, symbol)?.key;
    return key != null && keys.contains(key) ? key : _keyOf[symbol];
  }

  void stopDayOpens() {
    dayRequestId++;
    dayRetryTimer?.cancel();
    dayRetryTimer = null;
    midnightTimer?.cancel();
    midnightTimer = null;
  }

  /// Cancels everything and discards running fetches; the feed is replaced
  /// by a new one when the market is used again.
  void stop() {
    stopped = true;
    requestId++;
    unawaited(subscription?.cancel());
    subscription = null;
    status = null;
    stopDayOpens();
  }
}
