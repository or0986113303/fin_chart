# Data Model: Live Updates

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

Nothing new is stored: no `SettingsStore` key is added or changed. All entities below live in memory
while a page is open.

## Live events (`lib/data/market_repository.dart`)

| Type | Fields | Notes |
| --- | --- | --- |
| `LiveStatus` (enum) | `connecting`, `live`, `reconnecting` | `connecting`: first attempt running; `live`: a connection is open; `reconnecting`: lost, waiting or retrying (the only state shown to the user) |
| `LiveEvent<T>` (sealed) | — | element type of every live stream |
| `LiveUpdate<T>` | `T value` | one parsed message |
| `LiveStatusChanged<T>` | `LiveStatus status` | emitted only when the status changes |
| `LiveResumed<T>` | — | emitted after every successful connect except the first one of the subscription (after a `reconnecting` and after a quiet replacement of a silent connection alike): messages may have been missed, so the receiver catches up |
| `CandleUpdate` | `String symbol`, `String interval`, `Candle candle`, `bool closed` | one kline message; `closed` = the candle is finished (`x`) |
| `PriceUpdate` | `String symbol`, `double price` | one miniTicker message (`c`) |

Validation (parsers, `lib/data/binance_stream.dart`): a message that is not JSON, not a kline /
miniTicker payload, or has a field of the wrong type yields `null` and is skipped; it never closes the
stream. Symbols are compared in upper case.

## `MarketRepository` additions

| Member | Returns | Rule |
| --- | --- | --- |
| `watchCandles(String symbol, String interval)` | `Stream<LiveEvent<CandleUpdate>>` | single-subscription; cancelling closes the connection; `Stream.empty()` if the source has no live data |
| `watchPrices(Set<String> symbols)` | `Stream<LiveEvent<PriceUpdate>>` | same; an empty set returns `Stream.empty()` |

## `LiveConnection` (`lib/data/live_connection.dart`)

Turns a connect function into a reconnecting `Stream<LiveEvent<T>>`.

| Input | Meaning |
| --- | --- |
| `Future<LiveSocket> Function() connect` | opens one connection; throws on failure |
| `T? Function(String message) parse` | `null` skips the message |
| `List<Duration> backoff` | default 1, 2, 4, 8, 16, 30 s; the last value repeats |
| `Duration silenceTimeout` | default 60 s |

`LiveSocket`: `Stream<String> messages` (done when the socket closes), `Future<void> close()`.

State transitions (one stream subscription):

```mermaid
stateDiagram-v2
  [*] --> connecting: listen
  connecting --> live: connect() succeeded
  connecting --> reconnecting: connect() failed
  live --> live: message (parse, emit update, reset backoff, restart silence timer)
  live --> silentRetry: no message for silenceTimeout
  silentRetry --> live: connect() succeeded (LiveResumed, no status event)
  silentRetry --> reconnecting: connect() failed
  live --> reconnecting: socket closed or error
  reconnecting --> reconnecting: wait backoff[n], connect() failed, n+1
  reconnecting --> live: connect() succeeded (LiveStatusChanged(live), then LiveResumed)
  connecting --> [*]: cancel
  live --> [*]: cancel (close socket)
  reconnecting --> [*]: cancel (stop waiting)
```

`silentRetry` is internal: the last emitted status stays `live` while it runs. `LiveStatusChanged` is
emitted on every change of the emitted status, so a feed sees `connecting → live`, and later
`live → reconnecting → live`. `LiveResumed` is emitted independently of the status: after every
successful connect other than the first, so a quiet replacement, which changes no status, still makes the
feed catch up (spec FR-009).

## Merge (`lib/data/candle_merge.dart`, pure)

- `List<Candle>? mergeCandle(List<Candle> candles, Candle update)`:
  empty list → `[update]`; `update.time == last.time` → copy with the last replaced;
  `update.time > last.time` → copy with `update` appended; otherwise `null`.
- `List<Candle> mergeCandles(List<Candle> fetched, Iterable<Candle> buffered)`: folds `mergeCandle`,
  keeping the current list when a step returns `null`; always returns a new list.

## `CandleFeed` (`lib/state/candle_feed.dart`, `ChangeNotifier`)

| Member | Meaning |
| --- | --- |
| `CandleFeed({repository, symbol, interval})` | does not start until `start()` |
| `String interval` | the selected interval |
| `List<Candle>? candles` | `null` until the first successful load |
| `Object? error` | error of the last load; cleared when a load starts |
| `bool loading` | a load (not a catch-up) is running |
| `LiveStatus? status` | `null` = no live data (empty stream) or not started |
| `int viewResetCount` | incremented when a load succeeds; passed to `CandleChart` |
| `start()` | subscribe, then load |
| `select(String interval)` | cancel the old subscription, increment the request id, subscribe, load |
| `reload()` | load again (refresh button, retry); keeps the subscription |
| `pause()` / `resume()` | cancel / re-subscribe and catch up (lifecycle) |
| `dispose()` | cancel everything |

Rules:

- A request id guards every fetch; a result whose id is not current is discarded (FR-005).
- While a fetch runs, updates are buffered; afterwards `candles = mergeCandles(result, buffer)`.
- With no fetch running and `candles` non-null, an update sets
  `candles = mergeCandle(candles, update.candle)` when the result is non-null (before the first
  successful load, updates are buffered only while a fetch runs; see the load failure rule below).
- Updates with another symbol or interval are dropped.
- `LiveResumed`, and `resume()`, start a catch-up: a fetch like a load,
  but `loading` stays false, `viewResetCount` is unchanged, and a failure keeps the current candles
  with the updates buffered meanwhile merged in (the error is not shown; the next reconnect retries).
  A `LiveResumed` during a load starts the load again (its fetch may predate the gap); after a failed
  load (`candles == null`, no fetch running) it does nothing: the error page stays until the user retries.
- A load failure sets `error` (error page with retry, as today) and clears the buffer; while no fetch is
  running and `candles` is `null`, updates are dropped, because the next load's fetch contains them
  (spec edge case: nothing live is shown until a load succeeds; the buffer never grows without a fetch).
- `pause()` increments the request id, so a fetch still running is discarded, and clears the buffer;
  `resume()` then starts a catch-up, or a load when `candles` is still `null`.

```mermaid
flowchart TD
  S["start() / select(iv) / resume()"] --> SUB["subscribe watchCandles(symbol, iv)"]
  SUB --> F["fetch: id = ++requestId, buffering = true"]
  F --> R{"id still current?"}
  R -- no --> X["discard"]
  R -- yes --> OK{"succeeded?"}
  OK -- yes --> M["candles = mergeCandles(result, buffer)<br/>buffer cleared, buffering = false"]
  M --> V{"load (not catch-up)?"}
  V -- yes --> VR["viewResetCount++"]
  V -- no --> N["notify"]
  VR --> N
  OK -- no --> E{"load?"}
  E -- yes --> ER["error = e, buffer cleared, notify"]
  E -- no --> KEEP["keep candles"]
  U["LiveUpdate(c)"] --> B{"buffering?"}
  B -- yes --> BUF["buffer.add(c)"]
  B -- no --> CN{"candles == null?"}
  CN -- yes --> DROP["drop (the next load fetches it)"]
  CN -- no --> MC["mergeCandle(candles, c) → notify if non-null"]
  ST["LiveResumed"] --> F
```

## `PriceFeed` (`lib/state/price_feed.dart`, `ChangeNotifier`)

| Member | Meaning |
| --- | --- |
| `Map<String, double> prices` | all prices from the last fetch, overlaid with live prices |
| `Object? error` | error of the last fetch, as today |
| `LiveStatus? status` | as in `CandleFeed` |
| `setSymbols(Set<String>)` | resubscribe and fetch when the set differs (watchlist changed); an empty set subscribes to nothing but still fetches (the symbol search needs the keys); while paused the set is only remembered for `resume()` |
| `refresh()` | pull to refresh: fetch, merge buffer, keep the subscription |
| `pause()` / `resume()` | as in `CandleFeed` (route not current, app hidden); `pause()` discards a running fetch |

A `LiveResumed` starts a catch-up (`fetchPrices()` merged with the buffered prices), as in `CandleFeed`.

`prices` keeps the full symbol map because the symbol search reads its keys, as today.

## `ChartViewport` (`lib/widgets/chart_viewport.dart`, pure)

| Member | Meaning |
| --- | --- |
| `minVisible = 10` | as today |
| `double visible`, `double offset` | offset < 0 = empty area of `-offset` candles to the right of the newest |
| `minOffset(visible) = -visible / 2` | the empty area limit (FR-015) |
| `maxOffset(count) = max(0, count - minVisible)` | as today |
| `clamp(count)` | visible into `[minVisible, max(minVisible, count)]`, then offset into `[minOffset, maxOffset]` |
| `pan(dxInCandles, count)` / `zoom(visible, count)` | return a clamped copy |
| `follow(oldCandles, newCandles, selected)` | the view and crosshair index after a list change without reset (research Decision 7) |
| `int? indexAt(double dx, double chartWidth, int count)` | `null` right of the newest candle (FR-017) |

Rules of `follow`: find `j` = index of the old newest candle's time in the new list (not found → treat
as a reset: offset 0, selected `null`); `shift = newCount - 1 - j`; offset ≤ 0 → unchanged;
offset > 0 → `offset + shift`; `selected` → `selected + (j - (oldCount - 1))`, `null` if it falls
outside the new list.

## Strings (`lib/l10n/`)

| Member | zh-Hant / en (final wording in the implementation) | Used by |
| --- | --- | --- |
| `liveReconnecting` | "not live, reconnecting" in each language | tooltip and semantics label of the not-live indication on both pages |
