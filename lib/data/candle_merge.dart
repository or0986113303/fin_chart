import '../models/candle.dart';

/// Applies one live [update] to [candles] by start time.
///
/// Empty list → `[update]`; same start time as the newest candle → a copy
/// with the newest replaced; later → a copy with [update] appended; earlier →
/// `null` (ignored). A non-null result is always a new list.
List<Candle>? mergeCandle(List<Candle> candles, Candle update) {
  if (candles.isEmpty) {
    return [update];
  }
  final newest = candles.last.time;
  if (update.time == newest) {
    return [...candles.take(candles.length - 1), update];
  }
  if (update.time.isAfter(newest)) {
    return [...candles, update];
  }
  return null;
}

/// Applies [buffered] updates in order to [fetched] with [mergeCandle],
/// keeping the current list when a step returns `null`. Always returns a new
/// list.
List<Candle> mergeCandles(List<Candle> fetched, Iterable<Candle> buffered) {
  var result = List<Candle>.of(fetched);
  for (final update in buffered) {
    result = mergeCandle(result, update) ?? result;
  }
  return result;
}
