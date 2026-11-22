# Research: Live Updates

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md) | **Date**: 2026-11-21

Each decision lists what was chosen, why, and the alternatives that were considered.

## Decision 1: WebSocket package — `web_socket` (dart-lang)

- **Decision**: add `web_socket: ^1.0.1` as the only new runtime dependency.
- **Rationale** (Constitution IV):
  - The SDK alone is not enough for both target platforms: `dart:io` `WebSocket` does not exist on the
    web, and the browser `WebSocket` (`package:web`) does not exist on Android. A conditional import
    of two hand-written adapters would duplicate what the package already does.
  - `web_socket` is published by the Dart team (repository `dart-lang/http`, `pkgs/web_socket`), the
    same family as the `http` package already in use. Its only dependency is `web`, which is already in
    `pubspec.lock` (through `shared_preferences_web`), so the lock file gains one package.
  - Its API is small: `WebSocket.connect(uri)` → `events` (`TextDataReceived`, `BinaryDataReceived`,
    `CloseReceived`) and `close()`; both platforms answer the server's ping frames themselves.
- **Alternatives considered**:
  - `web_socket_channel` 3.x (also dart-lang): built on `web_socket`, adds `async`, `crypto` and
    `stream_channel`; its `StreamChannel` abstraction is not needed because the app only receives.
  - Hand-written conditional import over `dart:io` and `package:web`: no new package, but two
    platform implementations to maintain and test, which is exactly what the package already covers.

## Decision 2: Binance streams — combined stream URL, `kline` and `miniTicker`

- **Decision**: connect to `wss://data-stream.binance.vision/stream?streams=<s1>/<s2>/...` (the
  combined-stream form, messages wrapped as `{"stream": ..., "data": ...}`), with lowercase symbols:
  - chart: one stream `<symbol>@kline_<interval>`;
  - watchlist: one `<symbol>@miniTicker` per watchlist symbol; an empty watchlist opens no connection.
  A change of the subscribed set closes the connection and opens a new one with the new URL.
- **Rationale**: the kline payload `k` carries everything a `Candle` needs (`t` start time, `o`, `h`,
  `l`, `c`, `v`, `V` taker buy base volume, `x` finished flag), so live candles have the same fields as
  loaded ones (Delta/CVD keep working). `miniTicker` field `c` is the last price, the same value
  `/api/v3/ticker/price` returns. The combined form gives one URL shape for one or many streams.
  Reconnecting on a set change is rare (adding / removing a symbol) and avoids tracking
  `SUBSCRIBE` / `UNSUBSCRIBE` request ids; it reuses the reconnect path that must exist anyway.
- **Limits that apply**: a connection lasts at most 24 hours (handled as a drop, spec edge case);
  at most 1024 streams per connection (the watchlist is far below); at most 300 connection attempts per
  5 minutes per IP (the backoff in Decision 4 stays far below); update speed 2000 ms for kline and
  1000 ms for miniTicker. SC-005 (watchlist within 2 seconds) is met; SC-001 allows 3 seconds for the chart
  because the 2000 ms kline push period plus network latency would exceed 2 seconds for a share of updates.
- **Alternatives considered**:
  - `!miniTicker@arr` (all symbols every second): thousands of entries per message for a watchlist of a
    few symbols; wasteful on mobile data.
  - `<symbol>@trade` for the chart: more messages and the candle would have to be built locally,
    without taker buy volume per candle being straightforward.
  - Live `SUBSCRIBE` / `UNSUBSCRIBE` messages: fewer reconnects, but request/response bookkeeping and
    a second code path for little gain.

## Decision 3: where the live logic lives — feeds in `lib/state/`, transport in `lib/data/`

- **Decision**:
  - `MarketRepository` gains `watchCandles(symbol, interval)` and `watchPrices(symbols)`, both returning
    `Stream<LiveEvent<...>>` (sealed: an update or a status change).
  - `lib/data/live_connection.dart` holds the reconnecting connection, independent of Binance: it takes a
    `connect` function returning a `LiveSocket` (messages + close) and a `parse` function.
    `BinanceRepository` supplies the Binance URL, the `web_socket` connector and the parsers.
  - `lib/state/candle_feed.dart` (`CandleFeed`) and `lib/state/price_feed.dart` (`PriceFeed`) are
    `ChangeNotifier`s that combine loading, live updates, catching up and pausing for one page.
    The screens only listen to them and call `reload()` / `pause()` / `resume()`.
  - Merging is a pure function in `lib/data/candle_merge.dart`.
- **Rationale** (Constitution II): every rule of the spec (merge by start time, ignore stale updates,
  buffer during a load, catch up after reconnect, drop updates of a previous interval) becomes testable
  without the UI and without the network, using a fake repository whose live streams are
  `StreamController`s. The screens stay thin, as the current conventions want, and the `_requestId`
  rule moves with the loading into `CandleFeed`.
- **Alternatives considered**:
  - All logic in `ChartScreen` / `WatchlistScreen` state: the smallest change, but every rule could only
    be tested through widget tests.
  - Live state in `AppState`: `AppState` holds settings that are stored; live data is per page and not
    stored, and the chart of one symbol does not belong in global state.

## Decision 4: connection loss, reconnect and silence

- **Decision**:
  - Loss is detected when the socket closes, errors or fails to connect. The stream then emits
    `LiveStatus.reconnecting` immediately (spec FR-008: indication within 10 seconds) and reconnects
    after 1, 2, 4, 8, 16, 30, 30, ... seconds; the wait goes back to 1 second after a connection has
    delivered a message.
  - A connection that stays open but delivers nothing for 60 seconds is closed and reopened **without**
    emitting `reconnecting`; the status changes only if that reconnect fails. Reason: a half-open
    connection (mobile network change) can otherwise go unnoticed, but a quiet symbol must not make the
    indication flicker.
  - Every successful connect except the first emits `LiveResumed` (after a `reconnecting` and after the
    quiet replacement alike), and the feed catches up on it (Decision 5). A catch-up tied to the status
    change alone would miss the candles lost on a half-open connection, because the quiet replacement
    changes no status (spec FR-009).
- **Rationale**: matches FR-008 / SC-003 (back within 30 seconds of the network returning, because no
  wait is longer than 30 seconds); far below Binance's connection-attempt limit. Cost of the quiet
  replacement: on a symbol silent for minutes, one replacement and one catch-up fetch (`klines`, limit
  1000, or `ticker/price`) per 60 seconds per page, which is a small fraction of Binance's REST request
  weight limit per minute.
- **Alternatives considered**: a fixed 5-second retry (hammers the server during long outages); an
  application-level ping (Binance market streams do not answer custom pings; the transport already
  answers server pings).

## Decision 5: loading and catching up without gaps

- **Decision**: `CandleFeed` opens the live stream **before** it fetches the candles. Updates that arrive
  while a fetch is running are buffered; when the fetch returns, the buffered updates are merged into the
  result in arrival order (`mergeCandle`, Decision 6). The same procedure is used for:
  - a **load** (open the page, switch interval, refresh button): the view is reset
    (`CandleFeed.viewResetCount` increments);
  - a **catch-up** (on `LiveResumed`, after returning to the foreground): the view is kept.
  `PriceFeed` does the same with `fetchPrices()` and price updates (a buffered price wins over the
  fetched one only when it arrived after the fetch started, which is every buffered price).
- **Rationale**: opening the stream after the fetch would lose a candle that finishes between the two;
  buffering closes that window (spec FR-009, SC-002). A request counter (the current `_requestId` rule)
  discards a fetch whose interval or symbol is no longer selected (FR-005).
- **Alternatives considered**: fetching only the missing candles with `startTime` (less data, but a
  second fetch shape and the newest candle still needs correcting); never catching up and relying on the
  stream (gaps after every drop).

## Decision 6: merge rule

- **Decision**: `mergeCandle(candles, update)` returns a new list or `null` (ignored):
  same start time as the newest → replace it; later → append it; earlier → `null` (FR-010).
  `mergeCandles(fetched, buffered)` folds `mergeCandle` over the buffer. A non-null result is always a new
  `List` instance, so the chart's identity check sees a change. Updates whose symbol or interval differ
  from the feed's are dropped before merging.
- **Rationale**: start time is the identity of a candle at the data source; Binance never sends an older
  candle on a kline stream, so the "earlier" branch only guards against reordering after a catch-up.
  Copying up to ~1000 candles every 2 seconds and recomputing the indicators is well within budget (the
  chart already recomputes everything on every settings change).
- **Alternatives considered**: mutating the list in place (breaks the identity-based change detection
  and makes the reset/keep decision ambiguous).

## Decision 7: keeping the view — `viewResetCount` and anchoring by the newest candle's time

- **Decision**: `CandleChart` gets `int viewResetCount`. The chart resets zoom position, crosshair and
  empty area only when this number changes (loads, FR-019), not whenever the candle list changes. When
  the list changes without a reset, a pure `ChartViewport.follow(...)` keeps the view:
  - it finds the previous newest candle's time in the new list; `shift` = how many candles now follow it;
  - offset ≤ 0 (aligned, possibly with an empty area): unchanged, so the newest candle and the same empty
    area stay in place (FR-004, FR-018);
  - offset > 0 (scrolled back): `offset += shift`, so the same candles stay in view;
  - crosshair index: moved by the change of the previous newest candle's index, so it stays on the same
    candle even when a catch-up dropped old candles at the start.
- **Rationale**: the chart cannot tell a live update from a load by looking at the list; an explicit
  counter is simple and testable. Anchoring by time covers both appends and catch-ups whose fetched list
  starts later (the request limit is 1000 candles).
- **Alternatives considered**: comparing the first candle's time (fails after a catch-up drops old
  candles); a separate `appendCandle` API on the chart (the chart would hold data state).

## Decision 8: empty area to the right (US4) — negative offset

- **Decision**: `offset` may go below zero down to `-visible / 2` (half of the chart width in candles);
  the drag and the zoom clamp it to `[-visible / 2, maxOffset]`. The clamping moves into a pure
  `ChartViewport` (`lib/widgets/chart_viewport.dart`) so the limits are unit-tested.
  `_indexAt()` returns `null` right of the newest candle, so the crosshair selects nothing there (FR-017)
  and the legends fall back to the newest candle.
- **Rationale**: the painter already computes `end = count - offset` and draws only indices `first..last`
  with `last <= count - 1`; with `end > count` nothing is drawn right of the newest candle, while the grid
  lines, the level / zero lines and the pane separators are drawn across the full chart width already
  (FR-016). Time labels are drawn per candle, so the empty area has none (spec edge case). The price
  range is computed from `first..last` only (spec edge case).
- **Alternatives considered**: a separate "right margin" parameter (two numbers describing one position).

## Decision 9: visibility and lifecycle

- **Decision**:
  - `WatchlistScreen` is live only while its route is current (`ModalRoute.isCurrentOf(context)`, checked
    in `didChangeDependencies`); when a chart or the symbol search is pushed on top it pauses
    (`PriceFeed.pause()`), and when it is current again it resumes and catches up.
  - `ChartScreen` stays live while it is mounted, including while the indicator bottom sheet is open
    (the user is still looking at the chart).
  - Both pages listen to `AppLifecycleListener` (Flutter SDK): `onHide` → `pause()`, `onShow` →
    `resume()` (catch up). On the web, a hidden tab is reported as hidden.
- **Rationale**: spec assumption "only pages in view need to be live" and FR-009; no route observer has
  to be threaded through `FinChartApp`.
- **Alternatives considered**: a `RouteObserver` with `RouteAware` (needs the observer registered in
  `MaterialApp` and passed down); keeping the watchlist live under the chart (a second connection for
  data nobody sees).

## Decision 10: the not-live indication

- **Decision**: while a feed's status is `reconnecting`, the page's app bar shows an icon
  (`Icons.cloud_off`, key `live-offline`) with the tooltip `AppStrings.liveReconnecting`
  (zh-Hant / en). Nothing is shown while `connecting`, `live`, or when the source offers no live stream.
- **Rationale**: small and non-blocking (spec assumption); the app bar exists on both pages; the text
  follows the language setting like every other text.
- **Alternatives considered**: a banner or snackbar (blocks content, repeats on every flap); a colored dot
  next to the price (unclear meaning, needs a legend).

## Decision 11: testing time-dependent behavior without new packages

- **Decision**: tests of the reconnect waits and the silence timeout run inside `testWidgets` and advance
  time with `tester.pump(duration)`, whose fake clock also drives `Timer` and `Future.delayed` in the code
  under test. Pure logic (merge, viewport) uses plain `test`.
- **Rationale**: no `fake_async` dev dependency is needed (Constitution IV); the project already uses
  `testWidgets` widely.
- **Alternatives considered**: `package:fake_async` as a dev dependency (official, already a transitive
  dependency of `flutter_test`, but one more declared package); injecting a clock into every class
  (more parameters for the same effect).

## Decision 12: a data source without live updates

- **Decision**: a `MarketRepository` that cannot stream returns `Stream.empty()` from both `watch*`
  methods. A feed whose live stream ends without ever emitting a status shows no indication and behaves
  as today (FR-012, spec edge case).
- **Rationale**: no capability flag is needed; `FakeRepository` in the existing widget tests can return
  empty streams, so those tests keep their current meaning.
