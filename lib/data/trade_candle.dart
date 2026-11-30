/// Live candles folded from trades (018 research D6): Coinbase publishes no
/// candle stream, so its newest candle is built from its trade stream on top
/// of a candle fetched over REST.
///
/// Pure Dart: no Flutter import.
library;

import '../models/candle.dart';

/// One trade: when, at what price and how much of the base asset.
class Trade {
  const Trade({required this.time, required this.price, required this.size});

  final DateTime time;
  final double price;
  final double size;

  @override
  String toString() => 'Trade($time $price x $size)';
}

/// The length of one week, whose periods start on Monday 00:00 UTC.
const Duration _week = Duration(days: 7);

/// The UTC start of the period of [interval] that contains [time]: weekly
/// periods start on Monday 00:00 UTC, the others are whole multiples of
/// [interval] since the epoch.
DateTime periodStart(DateTime time, Duration interval) {
  final ms = time.toUtc().millisecondsSinceEpoch;
  if (interval == _week) {
    // The epoch, 1970-01-01, was a Thursday; Monday 1969-12-29 is 3 days
    // before it.
    const mondayOffset = Duration(days: 3);
    final shifted = ms + mondayOffset.inMilliseconds;
    final start = shifted - shifted % _week.inMilliseconds;
    return DateTime.fromMillisecondsSinceEpoch(
      start - mondayOffset.inMilliseconds,
      isUtc: true,
    );
  }
  final step = interval.inMilliseconds;
  return DateTime.fromMillisecondsSinceEpoch(ms - ms % step, isUtc: true);
}

/// [newest] with [trade] folded in: the same candle with a new high, low,
/// close and volume when the trade is in its period, a new candle at the
/// trade's period start when it is later; null without a seed ([newest]
/// null) or for a trade before [newest]'s period.
Candle? foldTrade(Candle? newest, Trade trade, Duration interval) {
  if (newest == null) {
    return null;
  }
  final start = periodStart(trade.time, interval);
  final current = newest.time.toUtc();
  if (start.isBefore(current)) {
    return null;
  }
  if (start.isAfter(current)) {
    return Candle(
      time: start,
      open: trade.price,
      high: trade.price,
      low: trade.price,
      close: trade.price,
      volume: trade.size,
    );
  }
  return Candle(
    time: newest.time,
    open: newest.open,
    high: trade.price > newest.high ? trade.price : newest.high,
    low: trade.price < newest.low ? trade.price : newest.low,
    close: trade.price,
    volume: newest.volume + trade.size,
  );
}
