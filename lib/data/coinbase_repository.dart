/// Coinbase spot (018 research D5, D6, contract §3 Coinbase). No API key.
///
/// REST goes to the Exchange API (`api.exchange.coinbase.com`), whose
/// answers allow every origin: the Advanced Trade REST API answers browsers
/// of a few origins only (found by the 018 integration run). The Exchange API
/// has no 4-hour or weekly candles, so those are built from hours and days.
/// Live data comes from the Advanced Trade WebSocket.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../models/candle.dart';
import '../models/day_open.dart';
import '../models/listing.dart';
import 'coinbase_stream.dart';
import 'live_connection.dart';
import 'market_repository.dart';
import 'trade_candle.dart';

/// The app's intervals: the granularity asked from the Exchange API (in
/// seconds) and the period of the app's candle (4 h built from hours, 1 w
/// from days).
const Map<String, ({int granularity, Duration step})> coinbaseIntervals = {
  '15m': (granularity: 900, step: Duration(minutes: 15)),
  '1h': (granularity: 3600, step: Duration(hours: 1)),
  '4h': (granularity: 3600, step: Duration(hours: 4)),
  '1d': (granularity: 86400, step: Duration(days: 1)),
  '1w': (granularity: 86400, step: Duration(days: 7)),
};

/// The decoded JSON of an answer; an object with a `message` (the Exchange
/// API's rejection) or a body that is not JSON is a status error.
Object? _json(String body) {
  final Object? value;
  try {
    value = jsonDecode(body);
  } on FormatException {
    throw MarketDataException.status(200, body);
  }
  if (value is Map<String, dynamic> && value.containsKey('message')) {
    throw MarketDataException.status(200, body);
  }
  return value;
}

double? _number(Object? value) => switch (value) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

/// The last price of every product of a `products` answer that is online
/// and tradable, from the `products/stats` answer (`stats_24hour.last`).
Map<String, double> parseCoinbaseProducts(String products, String stats) {
  final list = _json(products);
  final byId = _json(stats);
  if (list is! List || byId is! Map<String, dynamic>) {
    throw MarketDataException.status(200, list is List ? stats : products);
  }
  return {
    for (final p in list.whereType<Map<String, dynamic>>())
      if (p['id'] case final String id
          when p['status'] == 'online' &&
              p['trading_disabled'] != true &&
              Listing.of(Market.coinbaseSpot, id) != null)
        if (byId[id] case {'stats_24hour': {'last': final Object? last}})
          if (_number(last) case final price?) id: price,
  };
}

/// The candles of a `candles` answer (rows `[time, low, high, open, close,
/// volume]`, newest first there), oldest first.
List<Candle> parseCoinbaseCandles(String body) {
  final rows = _json(body);
  if (rows is! List) {
    throw MarketDataException.status(200, body);
  }
  return [
    for (final row in rows)
      if (row is List && row.length >= 6)
        if ((
          row[0],
          _number(row[1]),
          _number(row[2]),
          _number(row[3]),
          _number(row[4]),
          _number(row[5]),
        )
            case (
              final num time,
              final double low,
              final double high,
              final double open,
              final double close,
              final double volume,
            ))
          Candle(
            time: DateTime.fromMillisecondsSinceEpoch(time.toInt() * 1000,
                isUtc: true),
            open: open,
            high: high,
            low: low,
            close: close,
            volume: volume,
          ),
  ]..sort((a, b) => a.time.compareTo(b.time));
}

/// [candles] (oldest first) combined into candles of [step] by
/// [periodStart] (weeks from Monday 00:00 UTC): the first open, the highest
/// high, the lowest low, the last close and the summed volume. The oldest
/// period is left out when its first candle is not at the period's start (it
/// would miss its beginning). Candles already of [step] come back as they
/// are.
List<Candle> aggregateCandles(List<Candle> candles, Duration step) {
  final out = <Candle>[];
  for (final c in candles) {
    final start = periodStart(c.time, step);
    final last = out.lastOrNull;
    if (last != null && last.time == start) {
      out[out.length - 1] = Candle(
        time: start,
        open: last.open,
        high: math.max(last.high, c.high),
        low: math.min(last.low, c.low),
        close: c.close,
        volume: last.volume + c.volume,
      );
    } else if (last != null || c.time.toUtc() == start) {
      out.add(Candle(
        time: start,
        open: c.open,
        high: c.high,
        low: c.low,
        close: c.close,
        volume: c.volume,
      ));
    }
  }
  return out;
}

/// Coinbase spot.
class CoinbaseRepository implements MarketRepository {
  CoinbaseRepository({
    http.Client? client,
    this.baseUrl = 'https://api.exchange.coinbase.com',
    this.streamUrl = 'wss://advanced-trade-ws.coinbase.com',
    Future<LiveSocket> Function(Uri uri)? connect,
    DateTime Function()? now,
  })  : _client = client ?? http.Client(),
        _connect = connect ?? connectWebSocket,
        _now = now ?? DateTime.now;

  final String baseUrl;
  final String streamUrl;
  final http.Client _client;

  /// Opens one live connection (replaced in tests).
  final Future<LiveSocket> Function(Uri uri) _connect;
  final DateTime Function() _now;

  /// The most candles one request may ask for.
  static const int candlesPerRequest = 300;

  /// The most candle requests at once (the public limit is 10 per second).
  static const int requestsAtOnce = 5;

  /// The most day-open requests at once.
  static const int dayOpenConcurrency = 4;

  /// The wait before a failed live-candle seed is asked again.
  static const Duration seedRetry = Duration(seconds: 5);

  /// The wait after a period's end before its finished candle is fetched
  /// when no later trade has ended it.
  static const Duration closeDelay = Duration(seconds: 2);

  @override
  Future<Map<String, double>> fetchPrices() async {
    final bodies =
        await Future.wait([_get('products'), _get('products/stats')]);
    return parseCoinbaseProducts(bodies[0], bodies[1]);
  }

  /// At most [limit] candles, oldest first: the base candles of the
  /// interval in windows of [candlesPerRequest] aligned to candle starts,
  /// newest first in batches of [requestsAtOnce] (stopping after a batch with
  /// an empty window: the product's history starts there), joined without
  /// duplicates and combined into the interval's period.
  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) async {
    final iv = coinbaseIntervals[interval];
    if (iv == null) {
      throw ArgumentError.value(interval, 'interval', 'not offered');
    }
    final g = Duration(seconds: iv.granularity);
    final factor = iv.step.inSeconds ~/ iv.granularity;
    // One period more, for an oldest period left out as incomplete.
    final windows = ((limit + 1) * factor / candlesPerRequest).ceil();
    final now = _now().toUtc();
    final current = periodStart(now, g);
    final byStart = <DateTime, Candle>{};
    for (var i = 0; i < windows; i += requestsAtOnce) {
      final answers = await Future.wait([
        for (var j = i; j < math.min(i + requestsAtOnce, windows); j++)
          () {
            final last = current.subtract(g * (candlesPerRequest * j));
            return _candles(
              symbol,
              iv.granularity,
              last.subtract(g * (candlesPerRequest - 1)),
              j == 0 ? now : last,
            );
          }(),
      ]);
      for (final answer in answers) {
        for (final c in answer) {
          byStart[c.time] = c;
        }
      }
      if (answers.any((a) => a.isEmpty)) {
        break;
      }
    }
    final base = byStart.values.toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    final candles = aggregateCandles(base, iv.step);
    return candles.length > limit
        ? candles.sublist(candles.length - limit)
        : candles;
  }

  /// The open of each product's daily candle of the current UTC day, at most
  /// [dayOpenConcurrency] requests at once; a rejected or unreachable product
  /// is left out, and when none could be fetched the most telling error is
  /// thrown ([MarketDataException.telling]).
  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) async {
    final now = _now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final all = symbols.toList();
    final out = <String, DayOpen>{};
    MarketDataException? error;
    for (var i = 0; i < all.length; i += dayOpenConcurrency) {
      await Future.wait([
        for (final symbol in all.skip(i).take(dayOpenConcurrency))
          () async {
            try {
              final candles = await _candles(symbol, 86400, today, now);
              final open = candles.where((c) => c.time == today).firstOrNull;
              if (open != null && open.open > 0) {
                out[symbol] = DayOpen(open: open.open, start: today);
              }
            } on MarketDataException catch (e) {
              error = MarketDataException.telling(error, e);
            }
          }(),
      ]);
    }
    final failure = error;
    if (out.isEmpty && failure != null) {
      throw failure;
    }
    return out;
  }

  /// Last prices of the watched products from the `ticker` channel, with
  /// heartbeats, both subscribed after every connect.
  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) {
    if (symbols.isEmpty) {
      return const Stream.empty();
    }
    return LiveConnection<List<PriceUpdate>>(
      connect: () => _connect(Uri.parse(streamUrl)),
      parse: (message) {
        final prices = [
          for (final p in parseCoinbaseTickerMessage(message))
            if (symbols.contains(p.symbol)) p,
        ];
        return prices.isEmpty ? null : prices;
      },
      subscribe: () =>
          [coinbaseSubscribe('ticker', symbols), coinbaseHeartbeats],
    ).stream.expand((event) => switch (event) {
          LiveUpdate(value: final prices) => [
              for (final p in prices) LiveUpdate(p),
            ],
          LiveStatusChanged(:final status) => [
              LiveStatusChanged<PriceUpdate>(status),
            ],
          LiveResumed() => [const LiveResumed<PriceUpdate>()],
        });
  }

  /// Live candles folded from the `market_trades` channel (research D6).
  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(String symbol, String interval) {
    final iv = coinbaseIntervals[interval];
    if (iv == null) {
      return const Stream.empty();
    }
    return _CoinbaseCandles(this, symbol, interval, iv.granularity, iv.step)
        .stream;
  }

  /// The candles of [interval]'s period between [start] and [end] in one
  /// request: base candles of [granularity] combined into [step].
  Future<List<Candle>> _recent(
    String product,
    int granularity,
    Duration step,
    DateTime start,
    DateTime end,
  ) async =>
      aggregateCandles(await _candles(product, granularity, start, end), step);

  Future<List<Candle>> _candles(
    String product,
    int granularity,
    DateTime start,
    DateTime end,
  ) async =>
      parseCoinbaseCandles(await _get('products/$product/candles', {
        'granularity': '$granularity',
        'start': '${start.millisecondsSinceEpoch ~/ 1000}',
        'end': '${end.millisecondsSinceEpoch ~/ 1000}',
      }));

  Future<String> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$baseUrl/$path').replace(queryParameters: query);
    final http.Response res;
    try {
      res = await _client.get(uri);
    } on http.ClientException catch (e) {
      throw MarketDataException.network(e.message);
    }
    if (res.statusCode != 200) {
      throw MarketDataException.status(res.statusCode, res.body);
    }
    return res.body;
  }
}

/// The live candle of one product and interval (research D6): after every
/// connect the newest candle is fetched (the seed; trades wait for it), each
/// later trade is folded into it with [foldTrade], and when a period ends (a
/// trade of a later period, or [CoinbaseRepository.closeDelay] after its end)
/// its candle is fetched once more and emitted `closed` before the next one,
/// so the finished volume is the exchange's own.
class _CoinbaseCandles {
  _CoinbaseCandles(
    this._repo,
    this._symbol,
    this._interval,
    this._granularity,
    this._step,
  );

  final CoinbaseRepository _repo;
  final String _symbol;
  final String _interval;
  final int _granularity;
  final Duration _step;

  late final StreamController<LiveEvent<CandleUpdate>> _out =
      StreamController(onListen: _start, onCancel: _stop);

  Stream<LiveEvent<CandleUpdate>> get stream => _out.stream;

  StreamSubscription<LiveEvent<List<Trade>>>? _live;
  bool _stopped = false;

  /// Counts connects; answers of an earlier connect are dropped.
  int _generation = 0;

  /// The newest candle and whether its period has been closed.
  Candle? _newest;
  bool _newestClosed = false;

  /// False while the seed or a finished candle is being fetched; trades
  /// wait in [_buffer] meanwhile.
  bool _ready = false;
  final List<Trade> _buffer = [];

  Timer? _retryTimer;
  Timer? _closeTimer;

  void _start() {
    _live = LiveConnection<List<Trade>>(
      connect: () => _repo._connect(Uri.parse(_repo.streamUrl)),
      parse: (message) {
        final trades = [
          for (final t in parseCoinbaseTradeMessage(message))
            if (t.product == _symbol) t.trade,
        ];
        return trades.isEmpty ? null : trades;
      },
      subscribe: () {
        _onConnect();
        return [
          coinbaseSubscribe('market_trades', [_symbol]),
          coinbaseHeartbeats,
        ];
      },
    ).stream.listen((event) {
      switch (event) {
        case LiveUpdate(value: final trades):
          _fold(trades);
        case LiveStatusChanged(:final status):
          _out.add(LiveStatusChanged(status));
        case LiveResumed():
          _out.add(const LiveResumed());
      }
    });
  }

  /// Returns the live connection's cancel future to the caller, as a stream
  /// transformer does: left unawaited here, the next pump on the testWidgets
  /// clock never returns.
  Future<void>? _stop() {
    _stopped = true;
    _retryTimer?.cancel();
    _closeTimer?.cancel();
    return _live?.cancel();
  }

  void _onConnect() {
    _generation++;
    _ready = false;
    _buffer.clear();
    _retryTimer?.cancel();
    _closeTimer?.cancel();
    unawaited(_seed(_generation));
  }

  bool _current(int generation) => !_stopped && generation == _generation;

  void _emit(Candle candle, {bool closed = false}) => _out.add(LiveUpdate(
        CandleUpdate(
          symbol: _symbol,
          interval: _interval,
          candle: candle,
          closed: closed,
        ),
      ));

  Future<void> _seed(int generation) async {
    final now = _repo._now().toUtc();
    final current = periodStart(now, _step);
    final List<Candle> candles;
    try {
      candles = await _repo._recent(
          _symbol, _granularity, _step, current.subtract(_step), now);
    } on MarketDataException {
      if (_current(generation)) {
        _retryTimer = Timer(
            CoinbaseRepository.seedRetry, () => unawaited(_seed(generation)));
      }
      return;
    }
    if (!_current(generation)) {
      return;
    }
    final seed = candles.lastOrNull;
    _newest = seed;
    _newestClosed = seed != null && seed.time.isBefore(current);
    if (seed != null) {
      _emit(seed, closed: _newestClosed);
      _scheduleClose();
    }
    _resume();
  }

  /// Ready again: folds the trades that waited, in time order.
  void _resume() {
    _ready = true;
    final waiting = [..._buffer]..sort((a, b) => a.time.compareTo(b.time));
    _buffer.clear();
    _fold(waiting);
  }

  void _fold(List<Trade> trades) {
    for (final trade in trades) {
      if (!_ready) {
        _buffer.add(trade);
        continue;
      }
      final newest = _newest;
      final start = periodStart(trade.time, _step);
      if (newest == null) {
        // No candle known yet (a product without recent candles): the
        // trade opens one.
        _open(Candle(
          time: start,
          open: trade.price,
          high: trade.price,
          low: trade.price,
          close: trade.price,
          volume: trade.size,
        ));
      } else if (start.isAfter(newest.time)) {
        if (_newestClosed) {
          _open(foldTrade(newest, trade, _step)!);
        } else {
          // The open period has ended: close it first.
          _buffer.add(trade);
          _beginClose();
        }
      } else if (start == newest.time && !_newestClosed) {
        final folded = foldTrade(newest, trade, _step)!;
        _newest = folded;
        _emit(folded);
      }
      // Earlier trades, and late ones of a closed period, are ignored.
    }
  }

  void _open(Candle candle) {
    _newest = candle;
    _newestClosed = false;
    _emit(candle);
    _scheduleClose();
  }

  void _scheduleClose() {
    _closeTimer?.cancel();
    final newest = _newest;
    if (newest == null || _newestClosed) {
      return;
    }
    final end = newest.time.add(_step).add(CoinbaseRepository.closeDelay);
    final wait = end.difference(_repo._now().toUtc());
    _closeTimer = Timer(wait.isNegative ? Duration.zero : wait, () {
      if (_ready && !_newestClosed && identical(_newest, newest)) {
        _beginClose();
      }
    });
  }

  void _beginClose() {
    _ready = false;
    _closeTimer?.cancel();
    unawaited(_close(_generation, _newest!));
  }

  Future<void> _close(int generation, Candle open) async {
    var finished = open;
    try {
      final candles = await _repo._recent(_symbol, _granularity, _step,
          open.time, open.time.add(_step).subtract(const Duration(seconds: 1)));
      finished = candles.where((c) => c.time == open.time).firstOrNull ?? open;
    } on MarketDataException {
      // The folded candle stands.
    }
    if (!_current(generation)) {
      return;
    }
    _newest = finished;
    _newestClosed = true;
    _emit(finished, closed: true);
    _resume();
  }
}
