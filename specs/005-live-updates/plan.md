# Implementation Plan: Live Updates

**Branch**: `005-live-updates` | **Date**: 2026-11-21 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/005-live-updates/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The chart and the watchlist follow the market over Binance's public WebSocket streams, and the chart
can be dragged past the newest candle into an empty area.

1. **Transport (data layer)**: `MarketRepository` gains `watchCandles()` and `watchPrices()`, returning
   `Stream<LiveEvent<...>>` (updates and status changes). `LiveConnection` turns a connect function into
   a reconnecting stream (waits 1 → 30 s, silent-connection retry after 60 s); `BinanceRepository`
   connects with the `web_socket` package (dart-lang) to the combined-stream URL with `kline` and
   `miniTicker` streams and parses messages with testable top-level functions.
2. **Feeds (state layer)**: `CandleFeed` and `PriceFeed` (`ChangeNotifier`, one per page) open the live
   stream before fetching, buffer updates during a fetch and merge them by start time (pure
   `mergeCandle()`), drop updates of a previous symbol or interval, catch up after every reconnect
   (`LiveResumed`, including the quiet replacement of a silent connection) or when the page is shown again, and expose the status for the not-live indication. Screens only listen and forward
   user actions and lifecycle events (`AppLifecycleListener`, current route for the watchlist).
3. **Chart view (US1, US4)**: `CandleChart` resets its view only when `viewResetCount` changes (loads);
   other list changes are followed by the pure `ChartViewport.follow()`, which keeps an aligned view
   aligned and a scrolled-back view on the same candles. `ChartViewport` also allows a negative offset
   down to half of the visible candles (the empty area); the painter already draws nothing right of the
   newest candle and draws grid lines across the full width, and the crosshair selects nothing there.

Decisions and alternatives: [research.md](research.md). Entities and state transitions:
[data-model.md](data-model.md). Interfaces: [contracts/live-updates.md](contracts/live-updates.md).
Validation: [quickstart.md](quickstart.md).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, **new: `web_socket`
^1.0.1** (dart-lang; one WebSocket API for Android and Web; its only dependency `web` is already in the
lock file; research Decision 1)

**Storage**: N/A (no new `SettingsStore` keys; live data is per page and not stored)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh`. Reconnect timing is tested inside
`testWidgets` with `tester.pump(duration)` (no `fake_async` dependency, research Decision 11); live
streams in tests are `StreamController`s of `FakeRepository`

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: live candle changes on screen within 3 s and watchlist prices within 2 s (spec
SC-001 / SC-005; Binance pushes kline every 2000 ms, miniTicker every 1000 ms); merging and
recomputing indicators for ≤ ~1000 candles per update (the chart already recomputes on every settings
change); watchlists up to 50 symbols on one connection

**Constraints**: public Binance market data only, no API key; at most 300 connection attempts per 5 min
per IP (backoff stays far below); a connection lasts at most 24 h; Android release builds need the
INTERNET permission (`bootstrap.sh` already adds it); no new user setting (FR-014)

**Scale/Scope**: 6 new `lib/` files (`binance_stream.dart`, `live_connection.dart`, `candle_merge.dart`,
`candle_feed.dart`, `price_feed.dart`, `chart_viewport.dart`); 8 changed `lib/` files
(`market_repository.dart`, `binance_repository.dart`, `chart_screen.dart`, `watchlist_screen.dart`,
`candle_chart.dart`, `app_strings.dart`, `app_strings_zh_hant.dart`, `app_strings_en.dart`); 6 new test
files and `app_flow_test.dart` extended; `pubspec.yaml` / `pubspec.lock`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `005-live-updates`; Design Delta below is complete; design confirmed by the user before implementation | pass: US5 (emulator script) decided by the owner on 2026-11-23 through four questions (in 005, WSL → Windows emulator, start only, report missing parts on Linux); design summarized to the owner on 2026-11-21 (six points: `web_socket`, kline / miniTicker streams, feeds with buffering, backoff and silent retry, visibility rules, negative offset with `viewResetCount`); the owner confirmed it by starting `/speckit-tasks` without changes |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: merge, parsing and viewport math are pure functions; reconnect logic takes an injected connect function; feeds are `ChangeNotifier`s tested with a fake repository; widget tests cover the pages; the real network is checked manually (quickstart 2–3) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing tests keep their assertions; `FakeRepository` gains the two `watch*` methods returning empty streams by default, so existing flows keep their meaning |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass: one package, `web_socket` (dart-lang), reason in research Decision 1; `web_socket_channel` and `fake_async` rejected |

Post-design re-check (after Phase 1): unchanged, all gates pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram, "Opening a chart and loading
candles", "Painting the chart", class diagrams, Design Principles), `specs/legacy/web-route-restore.md`
(chart route, unchanged), `specs/003-i18n-language-setting/contracts/language-selector.md` (texts through
`AppStrings`, followed), `CLAUDE.md` (Market Data, Async loading, Chart coordinates conventions)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Screens call `MarketRepository` (REST only); `ChartScreen` loads candles itself with `_requestId`; `WatchlistScreen` fetches prices itself | New state components `CandleFeed`, `PriceFeed` between screens and repository; new data components `LiveConnection` and the Binance stream parsers; new external system "Binance WebSocket" | add `lib/state/candle_feed.dart`, `lib/state/price_feed.dart`, `lib/data/live_connection.dart`, `lib/data/binance_stream.dart`, `lib/data/candle_merge.dart`, `lib/widgets/chart_viewport.dart`; change `chart_screen.dart`, `watchlist_screen.dart`, `binance_repository.dart`, `market_repository.dart` |
| Flows | "Opening a chart and loading candles": fetch → `setState`; view reset on every new list | Subscribe → fetch with buffering → merge; live updates merged without a reset; catch-up after reconnect / show; new flows "Live update", "Reconnect and catch up"; "Painting the chart": visible range may end right of the newest candle | flow diagrams in `architecture.md` updated / added (from data-model.md) |
| Classes | `MarketRepository { fetchCandles, fetchPrices }`; `CandleChart { candles, overlays, bands, subPanes, pricePaneIndex, showTime }`; `_CandleChartState` holds `_visible`, `_offset`, clamping and `_indexAt` | `MarketRepository` + `watchCandles`, `watchPrices`; new `LiveEvent` (sealed: `LiveUpdate`, `LiveStatusChanged`, `LiveResumed`), `LiveStatus`, `CandleUpdate`, `PriceUpdate`, `LiveSocket`, `LiveConnection`, `CandleFeed`, `PriceFeed`, `ChartViewport`; `CandleChart` + `int viewResetCount`; `_CandleChartState` delegates clamping, `indexAt` and `follow` to `ChartViewport`; `AppStrings` + `liveReconnecting` | `BinanceRepository` + `streamBaseUrl` and an injectable socket connector (tests); `FakeRepository` (tests) implements `watch*` |
| Stored data | keys in "Stored Data" | unchanged | none |
| Development scripts, physical device (US5, 2026-11-23) | Android launch configuration without `deviceId` (falls back to the web server) | `scripts/android_device.sh` (list, check the VS Code selection, wireless pair / connect, usbipd attach) and a separate launch configuration on the selected device | add `scripts/android_device.sh`, `scripts/test_android_device.sh`, `contracts/android-device-script.md`; change `scripts/check.sh`, `dev_config/vscode/{launch,tasks,settings}.json` |
| Development scripts (US5, added 2026-11-23) | `scripts/` has checks, tests and setup scripts; no emulator tooling; `bootstrap.sh` installs no emulator | `scripts/emulator.sh` starts the platform's emulator (WSL → Windows SDK, Linux → Linux SDK), reports missing parts, installs nothing; `scripts/test_emulator.sh` tests it with fake SDKs; `scripts/check.sh` runs those tests like the language-check tests | add `scripts/emulator.sh`, `scripts/test_emulator.sh`, `contracts/emulator-script.md`; change `scripts/check.sh` (new result line, log `.dev/logs/emulator-tests-latest.log`); `CLAUDE.md` Common Commands; `architecture.md` development checks subgraph |

**Conflicts with the current design**:

- `CLAUDE.md` "Async loading" says `ChartScreen` drops stale responses with `_requestId`: the rule moves
  to `CandleFeed` (same mechanism). Justification: loading and live merging share the same request
  guard and buffer; keeping them in one testable class is Principle II. The convention text is updated.
- `CLAUDE.md` "Chart coordinates" says `offset` = candles scrolled out to the right, 0 = aligned: it may
  now be negative (empty area of `-offset` candles, at least `-visible / 2`). The convention text is
  updated.
- `CLAUDE.md` "Market Data" lists the live stream as "not implemented yet": updated to the combined-stream
  URL and the two stream names.

**`specs/architecture.md` update required**: yes: component diagram (feeds, `LiveConnection`, Binance
WebSocket), Design Principles (live data through feeds), the chart loading flow, new live update /
reconnect flows, "Painting the chart" (empty area), class diagrams (`MarketRepository`, live event types,
feeds, `ChartViewport`, `CandleChart.viewResetCount`), Decision Log.

## Project Structure

### Documentation (this feature)

```text
specs/005-live-updates/
├── plan.md              # This file
├── research.md          # Decisions 1–12
├── data-model.md        # entities, LiveConnection state diagram, feed flow, viewport rules
├── quickstart.md        # automated and manual validation
├── contracts/
│   └── live-updates.md  # repository interface, Binance stream, page behavior
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Transition period
└── format-comparison.md # Transition period
```

### Source Code (repository root)

```text
lib/
├── data/
│   ├── market_repository.dart   # + LiveStatus, LiveEvent, CandleUpdate, PriceUpdate, watchCandles(), watchPrices()
│   ├── binance_repository.dart  # + watch* over LiveConnection and web_socket
│   ├── binance_stream.dart      # new: stream URL builder, parseKlineMessage(), parseMiniTickerMessage()
│   ├── live_connection.dart     # new: LiveSocket, LiveConnection (reconnect, backoff, silence)
│   └── candle_merge.dart        # new: mergeCandle(), mergeCandles()
├── state/
│   ├── candle_feed.dart         # new
│   └── price_feed.dart          # new
├── screens/
│   ├── chart_screen.dart        # uses CandleFeed, lifecycle, not-live indication
│   └── watchlist_screen.dart    # uses PriceFeed, route + lifecycle, not-live indication
├── widgets/
│   ├── chart_viewport.dart      # new: pure viewport math (limits, follow, indexAt)
│   └── candle_chart.dart        # viewResetCount, ChartViewport, crosshair null in the empty area
└── l10n/                        # + liveReconnecting in AppStrings, AppStringsZhHant, AppStringsEn

test/
├── data/      # candle_merge_test, binance_stream_test, live_connection_test
├── state/     # candle_feed_test, price_feed_test
├── support/   # fake_repository.dart: FakeRepository moved out of app_flow_test.dart, + controllable live streams
└── widget/    # chart_viewport_test; app_flow_test (live flows)
```

`FakeRepository` moves from `test/widget/app_flow_test.dart` to `test/support/fake_repository.dart`
(unchanged REST behavior, plus `StreamController`-backed `watchCandles` / `watchPrices` that return
`Stream.empty()` unless a test enables them), so the feed tests and the widget tests share one fake.
Moving it changes no assertion.

Added during T058 (owner decision, 2026-11-23): the repository had no `android/` platform folder (only
`web/`), so `flutter build apk` could not run here. `android/` was generated with
`flutter create --platforms=android --org com.example --project-name fin_chart .` and committed (19 files;
`local.properties`, `*.iml`, `GeneratedPluginRegistrant.java` and the Gradle wrapper jar / scripts stay
ignored). Follow-up of the generator's side effects: the generated `test/widget_test.dart` (refers to a
missing `MyApp`) was deleted; its addition of `android/**` to the analyzer excludes in
`analysis_options.yaml` was first reverted (Constitution III), but Flutter's `AnalysisOptionsMigration`
(`flutter_tools/lib/src/migrations/analysis_options_migration.dart`) adds it again on every `flutter pub get`
or build while `android/` exists, with no opt-out; the owner approved keeping `android/**` on 2026-11-23,
like the existing `web/**` (`android/` holds no Dart files, so no Dart code leaves the analysis); `.metadata` keeps the new android platform entry; the `INTERNET` permission was added to
`android/app/src/main/AndroidManifest.xml` (the generator adds it only to the debug / profile manifests,
and release builds need it for REST and WebSocket).

**Structure Decision**: single Flutter project as before; live data follows the existing layers
(transport in `data/`, page state in `state/`, pure math next to its widget), so a new market adds only a
`MarketRepository` implementation with its own `watch*` methods (FR-012).

## Complexity Tracking

No constitution violations to justify.
