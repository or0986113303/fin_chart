---

description: "Task list for 005-live-updates"
---

# Tasks: Live Updates

**Input**: Design documents from `/specs/005-live-updates/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/live-updates.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2, US3, US4)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)
- Every Edit / Write leaves the Dart file analyzable (`CLAUDE.md` workflow step 6): a new class is first
  written as a skeleton whose public API (from `data-model.md`) compiles and whose bodies throw
  `UnimplementedError`, so the tests written next compile and fail at run time. An abstract member added
  to `MarketRepository` is added in the same step as its implementations in `BinanceRepository` and
  `FakeRepository`.
- Time-dependent tests (waits, silence) run in `testWidgets` and advance time with `tester.pump(duration)`
  (research Decision 11); no `fake_async`.

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass." It is satisfied only by its own run.
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and structure the feature needs

- [X] T001 Add `web_socket: ^1.0.1` to `dependencies` in `pubspec.yaml` and run `flutter pub get` through the project environment (`source scripts/_env.sh`), updating `pubspec.lock` (reason: research.md Decision 1, Constitution IV); confirm only `web_socket` is added to the lock file
- [X] T002 Move `FakeRepository` unchanged from `test/widget/app_flow_test.dart` to the new `test/support/fake_repository.dart` and import it from `app_flow_test.dart` (plan.md Project Structure); no test or assertion changes
- [X] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass; the assertion report must list nothing

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Live event types, the repository interface, the pure merge, the message parsers and the basic
connection, which US1–US3 all use

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T004 Add `LiveStatus`, sealed `LiveEvent<T>` with `LiveUpdate<T>`, `LiveStatusChanged<T>` and `LiveResumed<T>`, `CandleUpdate`, `PriceUpdate` (data-model.md "Live events": `LiveUpdate.value`, `LiveStatusChanged.status`, `CandleUpdate.symbol`, `CandleUpdate.interval`, `CandleUpdate.candle`, `CandleUpdate.closed`, `PriceUpdate.symbol`, `PriceUpdate.price`) and the abstract `watchCandles()` / `watchPrices()` (data-model.md "`MarketRepository` additions") to `lib/data/market_repository.dart`; in the same step add `watchCandles()` / `watchPrices()` returning `Stream.empty()` to `lib/data/binance_repository.dart` and to `test/support/fake_repository.dart`
- [X] T005 Extend `FakeRepository` in `test/support/fake_repository.dart` with test-owned live streams: `enableLive()` creates single-subscription `StreamController<LiveEvent<CandleUpdate>>` / `StreamController<LiveEvent<PriceUpdate>>` per call, records the arguments of each `watch*` call and whether the subscription was cancelled, and lets tests make `fetchCandles` / `fetchPrices` wait on a `Completer` (to test buffering) or throw; without `enableLive()` both `watch*` keep returning `Stream.empty()` (contracts/live-updates.md section 1, "Test double")
- [X] T006 [P] Create the skeleton `lib/data/candle_merge.dart` with `mergeCandle()` and `mergeCandles()` (data-model.md "Merge") throwing `UnimplementedError`
- [X] T007 [P] Create the skeleton `lib/data/binance_stream.dart` with `binanceStreamUri(Iterable<String> streams, {String base})`, `parseKlineMessage(String)` → `CandleUpdate?` and `parseMiniTickerMessage(String)` → `PriceUpdate?` (contracts/live-updates.md section 2) throwing `UnimplementedError`
- [X] T008 [P] Create the skeleton `lib/data/live_connection.dart` with `LiveSocket` (data-model.md `LiveSocket.messages`, `LiveSocket.close`) and `LiveConnection<T>` (data-model.md "`LiveConnection`" inputs `connect`, `parse`, `backoff`, `silenceTimeout`) exposing `Stream<LiveEvent<T>> get stream`, throwing `UnimplementedError`
- [X] T009 [P] Write `test/data/candle_merge_test.dart`: empty list → `[update]`; same time → newest replaced, length unchanged; later → appended; earlier → `null`; the result is never the input instance; `mergeCandles` with an empty buffer returns a new list equal to `fetched`, applies buffered updates in order and skips older ones; an update with `takerBuyVolume: null` replaces the newest candle with `takerBuyVolume` `null` (spec Edge Cases: Delta/CVD show "—") (spec FR-002, FR-010; research Decision 6)
- [X] T010 [P] Write `test/data/binance_stream_test.dart` with recorded sample messages: combined-wrapper kline → `CandleUpdate` with all `Candle` fields, `takerBuyVolume` from `k.V`, `closed` from `k.x`, UTC start time; miniTicker → `PriceUpdate` from `c`; symbol comparison in upper case; invalid JSON, unknown `e`, missing field, wrong type → `null`; `binanceStreamUri` lowercases the symbol part of each name and joins them with `/` under `/stream?streams=` of `wss://data-stream.binance.vision`
- [X] T011 [P] Write the basic cases of `test/data/live_connection_test.dart` with a fake connect function backed by `StreamController<String>`: first event `LiveStatusChanged(connecting)`, then `live` after `connect()` completes; each message parsed and emitted as `LiveUpdate`, `null` parses skipped; cancelling the subscription calls `LiveSocket.close()`; `connect()` is not called before the stream is listened to; the first successful connect emits no `LiveResumed` (contracts/live-updates.md section 1, guarantees 1–4)
- [X] T012 Run `scripts/test.sh test/data` and confirm the new tests fail with `UnimplementedError` only
- [X] T013 [P] Implement `mergeCandle()` / `mergeCandles()` in `lib/data/candle_merge.dart` (data-model.md "Merge")
- [X] T014 [P] Implement the parsers and `binanceStreamUri()` in `lib/data/binance_stream.dart` (contracts/live-updates.md section 2; reuse the decimal parsing of `Candle.fromBinance` semantics; never throw)
- [X] T015 Implement the connect / parse / status / cancel path of `LiveConnection` in `lib/data/live_connection.dart` (data-model.md state diagram: `connecting` → `live`, messages, cancel); reconnecting is left for US3 (T043): on loss the stream emits `LiveStatusChanged(reconnecting)` and stops for now
- [X] T016 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - The chart follows the market (Priority: P1) 🎯 MVP

**Goal**: the newest candle, new candles, indicators and legends change live; view, zoom and crosshair are
kept; switching interval or leaving the page drops old updates.

**Independent Test**: with `FakeRepository.enableLive()`, push updates for the newest and the next candle
while the chart is open; the legend shows them, a candle is appended, a scrolled-back view and a held
crosshair do not move, and updates of the previous interval are not shown (quickstart section 1, spec US1).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T017 [P] [US1] Create the skeleton `lib/state/candle_feed.dart` with `CandleFeed` (data-model.md "`CandleFeed`": `CandleFeed.interval`, `CandleFeed.candles`, `CandleFeed.error`, `CandleFeed.loading`, `CandleFeed.status`, `CandleFeed.viewResetCount`, `start()`, `select()`, `reload()`, `pause()`, `resume()`, `dispose()`) throwing `UnimplementedError`
- [X] T018 [P] [US1] Create the skeleton `lib/widgets/chart_viewport.dart` with `ChartViewport` (data-model.md "`ChartViewport`": `ChartViewport.visible`, `ChartViewport.offset`, `minVisible`, `minOffset`, `maxOffset`, `clamp`, `pan`, `zoom`, `follow`, `indexAt`) throwing `UnimplementedError`
- [X] T019 [P] [US1] Write `test/state/candle_feed_test.dart` (US1 part) with `FakeRepository`: `start()` subscribes before it fetches; updates during a pending fetch are buffered and merged afterwards (no gap: an update for the candle after the fetched newest is appended); a live update with no fetch running replaces / appends and notifies; `viewResetCount` increments once per successful load and not per live update; updates with another symbol or interval are dropped; `select()` cancels the old subscription, and a slow fetch of the old interval that completes later is discarded (FR-005); a load failure sets `error`, keeps `candles` `null`, and live updates are not shown until `reload()` succeeds; after a failed load, updates that arrive while no fetch runs are dropped, not buffered (the buffer is empty when `reload()` starts) (data-model.md "`CandleFeed`" rules); `dispose()` cancels the subscription
- [X] T020 [P] [US1] Write `test/widget/chart_viewport_test.dart` (US1 part, `follow`): aligned view (offset 0) stays at offset 0 after an append; scrolled-back view (offset 30) becomes 31 after one append; a catch-up whose list starts later keeps the same newest-anchored offset; `selected` moves with the old newest candle's index and becomes `null` when it falls outside; old newest time missing in the new list → reset (offset 0, selected `null`) (research Decision 7; data-model.md "Rules of `follow`")
- [X] T021 [US1] Extend `test/widget/app_flow_test.dart` with a group `live chart`: open BTCUSDT with `enableLive()`; push a `CandleUpdate` for the newest candle with a new close → `Key('price-legend')` shows the new close after `pump`, and the legend text of the first enabled moving average (found by its label) shows a different value than before (FR-003); push the next candle → still aligned (the legend shows the new candle); scroll back by dragging, push another update → the legend of a held long-press crosshair keeps the same candle's time; switch the interval chip → the old stream is cancelled and an update pushed on it changes nothing
- [X] T022 [US1] Run `scripts/test.sh test/state test/widget` and confirm the new tests fail (`UnimplementedError`, missing behavior) and only for that reason

### Implementation for User Story 1

- [X] T023 [US1] Implement `ChartViewport.clamp()`, `pan()`, `zoom()`, `indexAt()` with today's limits (offset ≥ 0; `indexAt` as today's `_indexAt`) and `follow()` in `lib/widgets/chart_viewport.dart` (data-model.md "`ChartViewport`"); the negative offset is added in US4 (T052)
- [X] T024 [US1] Implement the US1 part of `CandleFeed` in `lib/state/candle_feed.dart`: subscribe-then-fetch, request id, buffering, `mergeCandles` / `mergeCandle`, symbol / interval filter, `viewResetCount`, `status` from `LiveStatusChanged`, `select()`, `reload()`, `dispose()` (data-model.md "`CandleFeed`": `CandleFeed.interval`, `CandleFeed.candles`, `CandleFeed.error`, `CandleFeed.loading`, `CandleFeed.status`, `CandleFeed.viewResetCount`, rules and flowchart; research Decision 5); `pause()` / `resume()` and catch-up are US3 (T044)
- [X] T025 [US1] Change `lib/widgets/candle_chart.dart`: add `int viewResetCount` (default 0) to `CandleChart`; keep `ChartViewport` in `_CandleChartState` instead of `_visible` / `_offset`; in `didUpdateWidget` reset only when `viewResetCount` changed, otherwise apply `ChartViewport.follow()` to the view and `_selected`; gestures call `pan` / `zoom` / `indexAt`
- [X] T026 [US1] Implement `watchCandles()` in `lib/data/binance_repository.dart`: `LiveConnection` over `binanceStreamUri(['<symbol>@kline_<interval>'])`, `parseKlineMessage`, and a default connector that wraps `package:web_socket` `WebSocket.connect()` (text events → `messages`, close / error → done) into a `LiveSocket`; add the optional constructor parameters `streamBaseUrl` and `connect` (for tests) (contracts/live-updates.md sections 1–2)
- [X] T027 [US1] Add `test/data/binance_repository_test.dart` cases for `watchCandles()` with an injected connector: the requested URI is `wss://data-stream.binance.vision/stream?streams=btcusdt@kline_1h`; a sample kline message arrives as `LiveUpdate<CandleUpdate>`
- [X] T028 [US1] Change `lib/screens/chart_screen.dart` to own a `CandleFeed` (created in `initState`, `start()`, disposed in `dispose`): build from `feed.candles` / `feed.error` / `feed.loading` through a `ListenableBuilder`; the interval chip calls `feed.select()` (URL update unchanged); refresh and retry call `feed.reload()`; pass `feed.viewResetCount` to `CandleChart`; remove `_requestId`, `_candles`, `_error`, `_loading`
- [X] T029 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently (manual:
quickstart section 2 steps 3–4 on the web)

---

## Phase 4: User Story 2 - Watchlist prices follow the market (Priority: P2)

**Goal**: watchlist rows show live prices; added symbols start, removed ones stop; pull to refresh keeps
working.

**Independent Test**: with `enableLive()`, push `PriceUpdate`s for listed symbols on the home page; the rows
show them; adding a symbol resubscribes with it; pull to refresh fetches and live updates continue
(spec US2).

### Tests for User Story 2

- [X] T030 [P] [US2] Create the skeleton `lib/state/price_feed.dart` with `PriceFeed` (data-model.md "`PriceFeed`": `PriceFeed.prices`, `PriceFeed.error`, `PriceFeed.status`, `setSymbols()`, `refresh()`, `pause()`, `resume()`, `dispose()`) throwing `UnimplementedError`
- [X] T031 [P] [US2] Write `test/state/price_feed_test.dart` (US2 part): `setSymbols` subscribes with the set and fetches; a price update overlays `prices` and notifies; a buffered price during a pending fetch wins over the fetched value; `setSymbols` with the same set does nothing, with another set cancels and resubscribes; an empty set subscribes to nothing; `refresh()` fetches without cancelling the subscription; a fetch error sets `error` as today; `prices` keeps symbols outside the watchlist (used by the symbol search)
- [X] T032 [US2] Extend `test/widget/app_flow_test.dart` with a group `live watchlist`: with `enableLive()`, a pushed BTCUSDT price shows as `formatPrice(price)` in its row; adding SOLUSDT through the search makes the next `watchPrices` call include it; removing a symbol resubscribes without it; pull to refresh keeps the subscription
- [X] T033 [US2] Run `scripts/test.sh test/state test/widget` and confirm the new tests fail for the expected reason only

### Implementation for User Story 2

- [X] T034 [US2] Implement `PriceFeed` (US2 part) in `lib/state/price_feed.dart` (data-model.md "`PriceFeed`": `PriceFeed.prices`, `PriceFeed.error`, `PriceFeed.status`, `setSymbols()`, `refresh()`; research Decision 5); `pause()` / `resume()` are US3 (T044)
- [X] T035 [US2] Implement `watchPrices()` in `lib/data/binance_repository.dart`: `<symbol>@miniTicker` per symbol in one `binanceStreamUri`, `parseMiniTickerMessage`; empty set → `Stream.empty()`; add the matching cases to `test/data/binance_repository_test.dart` (URI with two symbols, one sample message; a set of 50 symbols opens one connection whose URI lists all 50 `@miniTicker` streams, spec SC-005)
- [X] T036 [US2] Change `lib/screens/watchlist_screen.dart` to own a `PriceFeed`: `setSymbols(state.watchlist.toSet())` initially and from an `AppState` listener when the watchlist changes; rows read `feed.prices`; `RefreshIndicator` calls `feed.refresh()`; the symbol search reads `feed.prices.keys`; the error text comes from `feed.error`; dispose both
- [X] T037 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently (manual: quickstart section 2 step 2)

---

## Phase 5: User Story 3 - Losing and regaining the connection (Priority: P3)

**Goal**: not-live indication, automatic reconnect with backoff and silent retry, catch-up without gaps after a
reconnect or when a page is shown again; only visible pages are live.

**Independent Test**: cut and restore a fake connection while the chart is open; the icon appears and
disappears, missed candles are filled in, the view is kept; the watchlist pauses under a chart and catches
up when shown (spec US3).

### Tests for User Story 3

- [X] T038 [P] [US3] Extend `test/data/live_connection_test.dart` (in `testWidgets`, time advanced by `tester.pump`): socket closed → `reconnecting` immediately; retries after 1, 2, 4, 8, 16, 30, 30 s (assert `connect()` call count at each step); a message on a new connection resets the wait to 1 s; failed first connect → `reconnecting`; 60 s without a message → socket closed and reopened with no status event, and `reconnecting` only if that reconnect fails; `LiveResumed` follows every successful reconnect: after `reconnecting` (after `LiveStatusChanged(live)`) and after a successful quiet replacement (with no status event); cancel during a wait stops all retries (data-model.md "`LiveConnection`" `LiveConnection.backoff`, `LiveConnection.silenceTimeout` and state diagram; contracts/live-updates.md guarantees 2 and 5)
- [X] T039 [P] [US3] Extend `test/state/candle_feed_test.dart`: `LiveResumed` starts a catch-up fetch, also when no status event preceded it (quiet replacement, spec FR-009), that merges missed candles without incrementing `viewResetCount` and without setting `loading`; a catch-up failure keeps `candles` and sets no `error`; `LiveStatusChanged(live)` alone starts no fetch; `pause()` cancels the subscription and discards a fetch still running (its later result changes nothing); `resume()` resubscribes and catches up; a feed whose `watchCandles` is `Stream.empty()` keeps `status == null` (research Decision 12)
- [X] T040 [P] [US3] Extend `test/state/price_feed_test.dart`: `LiveResumed` refetches prices (catch-up); `pause()` / `resume()` cancel and resubscribe with catch-up
- [X] T041 [US3] Extend `test/widget/app_flow_test.dart` with a group `connection`: a pushed `LiveStatusChanged(reconnecting)` shows `Key('live-offline')` on the chart page with tooltip `zh.liveReconnecting`; `LiveStatusChanged(live)` removes it and the following `LiveResumed` triggers a catch-up fetch; the same on the watchlist page; opening a chart cancels the watchlist subscription and going back resubscribes; in English the tooltip is the English text; a repository without live streams never shows the icon
- [X] T042 [US3] Run `scripts/test.sh test/data test/state test/widget` and confirm the new tests fail for the expected reason only

### Implementation for User Story 3

- [X] T043 [US3] Implement reconnecting in `lib/data/live_connection.dart`: backoff list with a repeating last value, reset after a delivered message, silence timer with the quiet retry, `LiveResumed` after every successful connect but the first (research Decision 4; data-model.md "`LiveConnection`": `LiveConnection.backoff`, `LiveConnection.silenceTimeout`, state diagram; contracts/live-updates.md guarantees 2 and 5)
- [X] T044 [US3] Implement catch-up and `pause()` / `resume()` in `lib/state/candle_feed.dart` and `lib/state/price_feed.dart` (data-model.md "`CandleFeed`" rules on catch-up on `LiveResumed` and on `pause()` discarding a running fetch, "`PriceFeed`"; research Decisions 5 and 9)
- [X] T045 [US3] Add `liveReconnecting` to `AppStrings` in `lib/l10n/app_strings.dart` and implement it in `lib/l10n/app_strings_zh_hant.dart` and `lib/l10n/app_strings_en.dart` (data-model.md "Strings"); add one assertion per language to `test/l10n/app_strings_test.dart` that `liveReconnecting` is not empty
- [X] T046 [US3] Show the not-live indication (`Icons.cloud_off`, `Key('live-offline')`, tooltip `strings.liveReconnecting`) in the app bars of `lib/screens/chart_screen.dart` and `lib/screens/watchlist_screen.dart` while the feed status is `LiveStatus.reconnecting` (research Decision 10)
- [X] T047 [US3] Wire visibility: both screens create an `AppLifecycleListener` (`onHide` → `pause()`, `onShow` → `resume()`); `WatchlistScreen` pauses / resumes in `didChangeDependencies` from `ModalRoute.isCurrentOf(context)`; `ChartScreen` stays live while the indicator sheet is open (research Decision 9)
- [X] T048 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1–3 work (manual: quickstart section 2 steps 6–8)

---

## Phase 6: User Story 4 - Empty space to the right of the newest candle (Priority: P4)

**Goal**: drag past the newest candle into an empty area of at most half the chart width with only grid
lines; no crosshair candle there; live updates keep the area; loads reset it.

**Independent Test**: drag right on a chart; the newest candle moves left, the drag stops at the limit, a
long press in the empty area shows the newest candle's legend, an interval switch resets the view
(spec US4).

### Tests for User Story 4

- [X] T049 [P] [US4] Extend `test/widget/chart_viewport_test.dart`: `minOffset(visible) == -visible / 2`; `pan` and `zoom` never go below it, also when zooming in shrinks `visible`; with fewer candles than `minVisible` the limit still holds; `indexAt` returns `null` right of the newest candle and the newest index just left of it; `follow` keeps a negative offset unchanged after an append (data-model.md `ChartViewport.minOffset`, `ChartViewport.indexAt`; spec FR-015, FR-017, FR-018)
- [X] T050 [US4] Extend `test/widget/app_flow_test.dart` with a group `empty area`: drag the chart to the right by more than its width → the legend still shows the newest candle and a further drag changes nothing; a long press in the right quarter of the chart shows the newest candle's time in the legend; a pushed new candle (with `enableLive()`) keeps the legend on the newest candle; tapping another interval chip resets the view (a long press at the far right selects the newest candle again)
- [X] T051 [US4] Run `scripts/test.sh test/widget` and confirm the new tests fail for the expected reason only

### Implementation for User Story 4

- [X] T052 [US4] Allow the negative offset in `lib/widgets/chart_viewport.dart` (`minOffset`, `clamp`, `indexAt` returning `null` in the empty area) (data-model.md "`ChartViewport`": `ChartViewport.minOffset`, `ChartViewport.offset`, `ChartViewport.indexAt`; research Decision 8)
- [X] T053 [US4] In `lib/widgets/candle_chart.dart`, handle `indexAt() == null` (no selection, legend falls back to the newest candle) and check that `CandleChartPainter` draws nothing right of the newest candle with `end > count` while grid, level / zero lines and separators span the full width; verify by a widget test or, if a painter assertion is not practical, by the manual quickstart section 2 step 5 recorded in `format-comparison.md`
- [X] T054 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories are independently functional

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T055 Update `specs/architecture.md` as listed in plan.md Design Delta: component diagram (feeds, `LiveConnection`, Binance WebSocket), Design Principles, chart loading flow, new "Live update" and "Reconnect and catch up" flows, "Painting the chart" (empty area), class diagrams, Decision Log
- [X] T056 Transition period: update `format-comparison.md` (actual implementation scope, effort, Verdict) and the Decision Log of `legacy-design.md`
- [X] T057 Update `CLAUDE.md`: Market Data (stream URL and names, no longer "not implemented"), Async loading (`CandleFeed` request id), Chart coordinates (negative offset, `ChartViewport`, `viewResetCount`), architecture tree (new files, `test/support/`), Tests (`FakeRepository` location, `enableLive()`), Roadmap (item 1 done), and `specs/README.md` index row
- [X] T058 Build both targets (spec FR-011): `flutter build apk --debug` and `flutter build web` through the project environment (`source scripts/_env.sh`) both succeed; on failure read the build output, explain the root cause and fix (2026-11-23: the APK build first failed because `android/` was missing; generated with `flutter create`, side effects handled as recorded in plan.md Project Structure; both builds pass)
- [ ] T059 Manual validation: quickstart section 2 on the web (all steps), section 3 on Android if a device is available, and section 4 if time allows; record the results in `format-comparison.md`
- [X] T060 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including the outdated Next items of the previous note (constitution v1.0.1 already done, transition format kept)
- [X] T061 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

## Phase 8: User Story 5 - Starting an Android emulator (Priority: P5, added 2026-11-23)

**Goal**: `scripts/emulator.sh` starts the platform's emulator (WSL → Windows SDK, Linux → Linux SDK),
lists devices, reports missing parts without installing (contracts/emulator-script.md).

**Independent Test**: `scripts/test_emulator.sh` with fake SDKs and fake emulator programs (spec US5).

- [X] T062 [US5] Write `scripts/test_emulator.sh`: throwaway SDKs under a temporary directory with fake `emulator` / `emulator.exe` programs that print their arguments and the devices of `FAKE_AVDS`; cases: WSL dry run starts the Windows emulator with the first device; a named device; an unknown device fails listing the devices; `--list`; Linux dry run with a readable / writable fake KVM device; Linux with missing emulator, no device, or KVM not accessible each fail naming the part and its fix (all three at once listed); unsupported platform exits 2; a real (non dry) start runs the fake detached and writes `.dev/logs/emulator-latest.log` in a temporary project copy (contracts/emulator-script.md)
- [X] T063 [US5] Run `scripts/test_emulator.sh` and confirm it fails only because `scripts/emulator.sh` does not exist yet
- [X] T064 [US5] Implement `scripts/emulator.sh` (contracts/emulator-script.md: detection order, SDK lookup, checks, detached start, messages, exit codes)
- [X] T065 [US5] Run `scripts/test_emulator.sh` from `scripts/check.sh` with its own result line and log `.dev/logs/emulator-tests-latest.log`
- [X] T066 [US5] Documents: `CLAUDE.md` (Common Commands, logs), `specs/architecture.md` (development checks subgraph, decision log), quickstart section 3 (start the emulator with the script), `docs/SESSION_LOG.md` note
- [X] T067 [US5] Manual: under WSL on the owner's machine, `scripts/emulator.sh --list` shows `Pixel_API_36` and `scripts/emulator.sh` opens it (SC-008)
- [X] T068 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

### Revision (2026-11-23, owner decision B: Linux emulator under WSL, F5 debugging)

- [X] T069 [US5] Update `scripts/test_emulator.sh` for the revised contract: WSL defaults to the Linux emulator (and checks KVM), `--windows` uses the Windows one, `--windows` on Linux and `--windows --wait` exit 2, the WSL report mentions `--windows`; `--wait` with a fake adb: an already booted emulator starts nothing, otherwise the AVD is started and the script returns once the fake reports `sys.boot_completed` 1, a missing adb is reported, a boot that never completes times out with exit 1; the default WSL emulator options include `-gpu swiftshader_indirect`
- [X] T070 [US5] Run `scripts/test_emulator.sh` and confirm only the new and changed cases fail
- [X] T071 [US5] Implement the revision in `scripts/emulator.sh` (contracts/emulator-script.md), including the UTF-8 read of Windows environment variables through `powershell.exe`
- [X] T072 [US5] VS Code: task "Android: start the emulator and wait" in `dev_config/vscode/tasks.json`; launch configuration "fin_chart: Android emulator (debug)" with `"deviceId": "emulator"` and that `preLaunchTask` in `dev_config/vscode/launch.json` (replacing "Android (connected device)"); mirror with `scripts/install_dev_config.sh -y`
- [X] T073 [US5] Documents: contract (done with the revision), `CLAUDE.md` (Common Commands, "Running ... from VS Code"), quickstart section 3, `docs/SESSION_LOG.md`
- [ ] T074 [US5] One-time setup on the owner's machine: `sdkmanager "emulator" "system-images;android-36;google_apis;x86_64"` and `avdmanager create avd` (done by the assistant, no sudo), `sudo usermod -aG kvm "$USER"` and `wsl --shutdown` (owner); then F5 with "fin_chart: Android emulator (debug)" debugs the app on the emulator (SC-008)
- [X] T075 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

### Physical device (2026-11-23, owner request: F5 on a device and on the emulator)

- [X] T076 [US5] Write `scripts/test_android_device.sh` with a fake adb (devices from `FAKE_DEVICES`, `connect` / `pair` recorded) and a fake usbipd (contracts/android-device-script.md): `--list` shows only non-emulator devices; `--check ID` passes for a ready phone, fails for `emulator-5554`, `web-server`, an empty id, `unauthorized` and `no permissions` with their fixes; `--check` without an id passes with exactly one ready phone; with no device it reconnects the remembered address, otherwise prints the wireless and USB instructions; `connect` remembers the address; `pair` passes host and code to adb; `usb` without usbipd prints the winget command, with a BUSID calls `attach --wsl --busid`, and outside WSL says it is not needed; bad arguments exit 2
- [X] T077 [US5] Run it and confirm it fails only because `scripts/android_device.sh` does not exist
- [X] T078 [US5] Implement `scripts/android_device.sh`
- [X] T079 [US5] Run `scripts/test_android_device.sh` from `scripts/check.sh` (result line, log `.dev/logs/android-device-tests-latest.log`)
- [X] T080 [US5] VS Code: task "Android: check the selected device", launch configuration "fin_chart: Android device (debug)" (`deviceId: "${command:flutter.getSelectedDeviceId}"`), `dart.flutterSelectDeviceWhenConnected: true` in `dev_config/vscode/`; mirror with `scripts/install_dev_config.sh -y`
- [X] T081 [US5] Documents: `CLAUDE.md` (Common Commands, "Running ... from VS Code"), quickstart section 3, architecture, `docs/SESSION_LOG.md`
- [ ] T082 [US5] Owner: connect a phone (wireless: `scripts/android_device.sh pair` / `connect`; or USB through usbipd) and press F5 with "fin_chart: Android device (debug)"
- [X] T083 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **US1 (Phase 3)**: after Phase 2
- **US2 (Phase 4)**: after Phase 2; independent of US1 except that both edit `binance_repository.dart` and `app_flow_test.dart` (do them in order)
- **US3 (Phase 5)**: after US1 and US2 (it extends both feeds and both screens)
- **US4 (Phase 6)**: after US1 (it needs `ChartViewport` and the `CandleChart` changes); independent of US2 / US3
- **Documentation and Handoff (Phase 7)**: after all stories

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Pure functions before feeds, feeds before screens and widgets
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T006–T008 (skeletons) and T009–T011 (tests) touch different files; T013 and T014 likewise
- US1: T017 / T018 skeletons and T019 / T020 tests
- US2: T030 / T031
- US3: T038–T040 (three different test files)
- US4 can proceed in parallel with US2 / US3 after US1, if desired

### Parallel example (Phase 2)

```text
T006 candle_merge.dart skeleton   T007 binance_stream.dart skeleton   T008 live_connection.dart skeleton
T009 candle_merge_test.dart       T010 binance_stream_test.dart       T011 live_connection_test.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user (note: until US3, a dropped
   connection only shows as "stops updating"; the icon and recovery come with US3)

### Incremental Delivery

1. Setup + Foundational → foundation ready
2. US1 → live chart → report
3. US2 → live watchlist → report
4. US3 → reconnect, catch-up, visibility → report
5. US4 → empty area → report
6. Documentation and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
