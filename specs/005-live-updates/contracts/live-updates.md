# Contract: Live Updates

**Feature**: [../spec.md](../spec.md) | **Data model**: [../data-model.md](../data-model.md)

Three interfaces: the data source interface the pages depend on, the external Binance stream the app
consumes, and the user-visible behavior of the two pages.

## 1. `MarketRepository` live interface

```dart
abstract class MarketRepository {
  // existing: fetchCandles(), fetchPrices()

  /// Live changes of the candles of [symbol] / [interval].
  Stream<LiveEvent<CandleUpdate>> watchCandles(String symbol, String interval);

  /// Live last prices of [symbols].
  Stream<LiveEvent<PriceUpdate>> watchPrices(Set<String> symbols);
}
```

Guarantees every implementation gives:

1. The stream is single-subscription and connects only when listened to; cancelling the subscription
   closes the connection and stops all retries.
2. The first event of a live source is `LiveStatusChanged(connecting)`; afterwards a status event is
   emitted only when the status changes. After every successful connect except the first one (after
   `reconnecting`, and after the quiet replacement of guarantee 5) the stream emits `LiveResumed`, after
   the status event if there is one; receivers catch up on it, since messages may have been missed.
3. The stream never emits an error and never ends while subscribed, except a source without live data,
   which returns `Stream.empty()` (ends at once, no events).
4. Updates are emitted in the order received; malformed messages are skipped silently.
5. Reconnect waits: 1, 2, 4, 8, 16, 30 s, then 30 s repeatedly; back to 1 s after a connection has
   delivered a message. A connection silent for 60 s is replaced without a status event unless the
   replacement fails; a successful replacement still emits `LiveResumed` (guarantee 2).

Test double (`FakeRepository` in `test/support/fake_repository.dart`, used by `test/widget/app_flow_test.dart` and the feed tests): `watchCandles` /
`watchPrices` return streams fed by `StreamController`s the test owns, or `Stream.empty()` by default, so
the existing tests keep their meaning.

## 2. Binance market stream (consumed)

- Base: `wss://data-stream.binance.vision` (public, no key), combined form
  `/stream?streams=<name>[/<name>...]`, the symbol part of each name in lower case (`btcusdt@miniTicker`;
  the stream type keeps its documented spelling).
- Chart: `<symbol>@kline_<interval>` with `interval` ∈ `15m`, `1h`, `4h`, `1d`, `1w` (same strings as REST).
- Watchlist: `<symbol>@miniTicker` per symbol.

Message (combined wrapper) → parsed value:

| Payload `data.e` | Fields used | Result |
| --- | --- | --- |
| `kline` | `s` symbol; `k.i` interval; `k.t` start ms (UTC); `k.o`, `k.h`, `k.l`, `k.c`, `k.v`, `k.V` (decimal strings); `k.x` finished | `CandleUpdate(symbol, interval, Candle(time: t, open..volume, takerBuyVolume: V), closed: x)` |
| `24hrMiniTicker` | `s` symbol; `c` last price (decimal string) | `PriceUpdate(symbol, c)` |
| anything else, or invalid JSON / types | — | `null` (skipped) |

Parsers are top-level functions in `lib/data/binance_stream.dart` (`parseKlineMessage()`,
`parseMiniTickerMessage()`), unit-tested with recorded sample messages, like `parseKlines()` today.

## 3. User-visible behavior

### Chart page

| Situation | Behavior |
| --- | --- |
| Live update of the newest candle | candle, last price label, indicators and legends change; view unchanged |
| New candle, view aligned (offset ≤ 0) | appended at the right; the same empty area (if any) stays to its right |
| New candle, view scrolled back (offset > 0) | candles in view do not move |
| Crosshair held | stays on the same candle |
| Interval switch / refresh button / open | load; view reset (aligned, no empty area, no crosshair) |
| Status `reconnecting` | not-live indication: app bar icon `Key('live-offline')`, tooltip `AppStrings.liveReconnecting`; data stays |
| Status `live` after `reconnecting` | the not-live indication disappears |
| `LiveResumed` (after `reconnecting` or a quiet replacement) | catch-up fills missed candles; view kept |
| App hidden → shown | live stopped while hidden; catch-up on show |
| Drag right past the newest candle | empty area up to half of the chart width; only grid lines, level / zero lines and separators in it, in every pane; no time labels in it |
| Crosshair in the empty area | no candle selected; legends show the newest candle |

### Watchlist page

| Situation | Behavior |
| --- | --- |
| Live price of a listed symbol | its row shows `formatPrice(price)` |
| Symbol added / removed | subscription follows the watchlist |
| Pull to refresh | fetch as today; live updates continue |
| A chart or the symbol search pushed on top | live stopped; catch-up when the watchlist is current again |
| Status `reconnecting` | not-live indication `Key('live-offline')` as on the chart page |
| `LiveResumed` | catch-up: prices fetched again |

### Text

`AppStrings.liveReconnecting` in `AppStringsZhHant` and `AppStringsEn`; no other new text.
