import 'dart:async';
import 'dart:math' as math;

import 'package:fin_chart/data/market_hub.dart';
import 'package:fin_chart/data/market_repository.dart';
import 'package:fin_chart/models/candle.dart';
import 'package:fin_chart/models/day_open.dart';
import 'package:fin_chart/models/listing.dart';

/// A hub that offers only Binance spot, served by [repository] (018: the
/// feeds take a [MarketHub]; tests of one market use this).
MarketHub binanceHub(MarketRepository repository) =>
    MarketHub({Market.binanceSpot: repository});

/// Market data source for tests: sine-wave candles (one per day from
/// 2024-01-01 UTC), fixed prices, and, after [enableLive], live streams the
/// test feeds itself.
class FakeRepository implements MarketRepository {
  FakeRepository({this.candleCount = 300});

  /// Number of candles [fetchCandles] returns; tests may raise it to simulate
  /// candles that finished in the meantime.
  int candleCount;

  /// When set, [fetchPrices] throws it.
  Object? pricesError;

  /// When set, [fetchCandles] throws it.
  Object? candlesError;

  /// When set, [fetchCandles] waits for it before answering (to test
  /// buffering during a fetch).
  Completer<void>? candlesGate;

  /// When set, [fetchPrices] waits for it before answering.
  Completer<void>? pricesGate;

  /// Overrides the prices [fetchPrices] returns.
  Map<String, double> prices = {
    'BTCUSDT': 50000,
    'ETHUSDT': 2500,
    'SOLUSDT': 150,
  };

  /// Number of [fetchCandles] / [fetchPrices] calls so far.
  int candleFetches = 0;
  int priceFetches = 0;

  /// Every call in order: `fetchCandles`, `fetchPrices`, `watchCandles`,
  /// `watchPrices` (live calls only after [enableLive]).
  final calls = <String>[];

  /// Arguments of each [fetchCandles] call (`symbol`, `interval`).
  final candleFetchArgs = <(String, String)>[];

  bool _live = false;

  /// Arguments of each [watchCandles] call (`symbol`, `interval`).
  final candleWatchArgs = <(String, String)>[];

  /// One controller per [watchCandles] call, in call order.
  final candleStreams = <StreamController<LiveEvent<CandleUpdate>>>[];

  /// Whether the subscription of the matching [candleStreams] entry was
  /// cancelled.
  final candleCancelled = <bool>[];

  /// Arguments of each [watchPrices] call.
  final priceWatchArgs = <Set<String>>[];

  /// One controller per [watchPrices] call, in call order.
  final priceStreams = <StreamController<LiveEvent<PriceUpdate>>>[];

  /// Whether the subscription of the matching [priceStreams] entry was
  /// cancelled.
  final priceCancelled = <bool>[];

  /// Makes [watchCandles] / [watchPrices] return test-owned streams instead
  /// of `Stream.empty()`.
  void enableLive() => _live = true;

  /// The candle at [index] of the fake data, optionally with another close.
  static Candle candleAt(int index, {double? close, double? volume}) {
    final start = DateTime.utc(2024);
    final base = math.sin(index / 10) * 10;
    final c = close ?? 102 + base;
    return Candle(
      time: start.add(Duration(days: index)),
      open: 100 + base,
      high: math.max(115 + base, c),
      low: math.min(90 + base, c),
      close: c,
      volume: volume ?? 1,
      // Alternating delta: +0.5 on even candles, -0.5 on odd ones.
      takerBuyVolume: index.isEven ? 0.75 : 0.25,
    );
  }

  /// Pushes a candle update on the latest candle stream.
  void pushCandle(
    Candle candle, {
    String symbol = 'BTCUSDT',
    String interval = '1d',
    bool closed = false,
  }) =>
      candleStreams.last.add(
        LiveUpdate(
          CandleUpdate(
            symbol: symbol,
            interval: interval,
            candle: candle,
            closed: closed,
          ),
        ),
      );

  /// Pushes a status change on the latest candle stream.
  void pushCandleStatus(LiveStatus status) =>
      candleStreams.last.add(LiveStatusChanged(status));

  /// Pushes [LiveResumed] on the latest candle stream.
  void pushCandleResumed() => candleStreams.last.add(const LiveResumed());

  /// Pushes a price update on the latest price stream.
  void pushPrice(String symbol, double price) => priceStreams.last
      .add(LiveUpdate(PriceUpdate(symbol: symbol, price: price)));

  /// Pushes a price update on every open price stream watching [symbol]
  /// (the watchlist's and the alert monitor's).
  void pushPriceToAll(String symbol, double price) {
    for (var i = 0; i < priceStreams.length; i++) {
      if (!priceCancelled[i] && priceWatchArgs[i].contains(symbol)) {
        priceStreams[i]
            .add(LiveUpdate(PriceUpdate(symbol: symbol, price: price)));
      }
    }
  }

  /// Pushes a status change on the latest price stream.
  void pushPriceStatus(LiveStatus status) =>
      priceStreams.last.add(LiveStatusChanged(status));

  /// Pushes [LiveResumed] on the latest price stream.
  void pushPriceResumed() => priceStreams.last.add(const LiveResumed());

  /// Whether fetched candles carry the taker buy volume; sources such as
  /// Hyperliquid and Coinbase have none (018).
  bool takerBuyVolume = true;

  @override
  Future<List<Candle>> fetchCandles(
    String symbol,
    String interval, {
    int limit = 1000,
  }) async {
    Candle shaped(Candle c) => takerBuyVolume
        ? c
        : Candle(
            time: c.time,
            open: c.open,
            high: c.high,
            low: c.low,
            close: c.close,
            volume: c.volume,
          );
    candleFetches++;
    calls.add('fetchCandles');
    candleFetchArgs.add((symbol, interval));
    final count = candleCount;
    final gate = candlesGate;
    if (gate != null) {
      await gate.future;
    }
    final error = candlesError;
    if (error != null) {
      throw error;
    }
    return [for (var i = 0; i < count; i++) shaped(candleAt(i))];
  }

  @override
  Future<Map<String, double>> fetchPrices() async {
    priceFetches++;
    calls.add('fetchPrices');
    final snapshot = Map.of(prices);
    final gate = pricesGate;
    if (gate != null) {
      await gate.future;
    }
    final error = pricesError;
    if (error != null) {
      throw error;
    }
    return snapshot;
  }

  /// The start of the current UTC day (start of the default day opens).
  static DateTime todayUtc() {
    final now = DateTime.now().toUtc();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// Overrides the day opens [fetchDayOpens] returns; by default every
  /// symbol of [prices] opened 2 % lower, so its change is `+2.00%`.
  Map<String, DayOpen>? dayOpens;

  /// Sets [dayOpens] so each symbol's current price in [prices] is
  /// [percents] of that symbol away from its day open.
  void setChanges(Map<String, double> percents) {
    dayOpens = {
      for (final MapEntry(key: symbol, value: percent) in percents.entries)
        if (prices[symbol] case final price?)
          symbol: DayOpen(open: price / (1 + percent / 100), start: todayUtc()),
    };
  }

  /// When set, [fetchDayOpens] throws it.
  Object? dayOpensError;

  /// Number of further [fetchDayOpens] calls that throw
  /// `MarketDataException.network` before answering again.
  int dayOpensFailures = 0;

  /// When set, [fetchDayOpens] waits for it before answering.
  Completer<void>? dayOpensGate;

  /// Arguments of each [fetchDayOpens] call.
  final dayOpenFetchArgs = <Set<String>>[];

  @override
  Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols) async {
    calls.add('fetchDayOpens');
    dayOpenFetchArgs.add(Set.of(symbols));
    final gate = dayOpensGate;
    if (gate != null) {
      await gate.future;
    }
    final error = dayOpensError;
    if (error != null) {
      throw error;
    }
    if (dayOpensFailures > 0) {
      dayOpensFailures--;
      throw const MarketDataException.network('fake day-open failure');
    }
    final source = dayOpens ??
        {
          for (final e in prices.entries)
            e.key: DayOpen(open: e.value / 1.02, start: todayUtc()),
        };
    return {
      for (final symbol in symbols)
        if (source[symbol] case final open?) symbol: open,
    };
  }

  @override
  Stream<LiveEvent<CandleUpdate>> watchCandles(
    String symbol,
    String interval,
  ) {
    if (!_live) {
      return const Stream.empty();
    }
    candleWatchArgs.add((symbol, interval));
    calls.add('watchCandles');
    final index = candleCancelled.length;
    candleCancelled.add(false);
    final controller = StreamController<LiveEvent<CandleUpdate>>(
      onCancel: () => candleCancelled[index] = true,
    );
    candleStreams.add(controller);
    return controller.stream;
  }

  @override
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols) {
    if (!_live) {
      return const Stream.empty();
    }
    priceWatchArgs.add(Set.of(symbols));
    calls.add('watchPrices');
    final index = priceCancelled.length;
    priceCancelled.add(false);
    final controller = StreamController<LiveEvent<PriceUpdate>>(
      onCancel: () => priceCancelled[index] = true,
    );
    priceStreams.add(controller);
    return controller.stream;
  }
}
