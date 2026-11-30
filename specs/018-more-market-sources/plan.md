# Implementation Plan: More Market Sources (Bybit, Hyperliquid, Coinbase)

**Branch**: `018-more-market-sources` | **Date**: 2026-11-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/018-more-market-sources/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Five new markets join Binance spot: Bybit spot and linear perpetual, Hyperliquid spot and perpetual, and Coinbase spot,
all from public market data reachable from Android and the browser (measured on 2026-11-29). Every entry is a
**listing** (market + symbol as the source names it) addressed by a **listing key**: a Binance spot key is the bare
symbol stored today, every other key is `<market id>:<symbol>`. So all stored data of earlier versions stays valid as
Binance spot without any migration, and `AppState`, `SettingsStore` and their keys keep their `String` form. Each market
is one `MarketRepository` (the existing interface) collected in a `MarketHub`; `PriceFeed` and `AlertMonitor` work per
market, so one failing source affects only its own rows and alerts. `LiveConnection` learns subscribe messages and
keep-alive pings; Coinbase live candles are folded from trades. The search loads every market's catalog with source and
market filters. Research: [research.md](research.md) D1–D15; contract: [contracts/market-sources.md](contracts/market-sources.md).

**Owner decisions** (2026-11-29): outbound research requests to the three services were approved, and the integration
tests contact them; Coinbase offers all five intervals, so the disabled-interval story of the first draft was
dropped (spec "Clarifications"). Revised on 2026-11-29 after the integration run: Coinbase REST uses the Exchange API
(CORS `*`) on both platforms, with 4-hour candles built from hours and weekly candles from days (research D5).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`, `characters`,
`flutter_svg`; no new package

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; no new key, no format change (listing keys in
the existing places, research D1)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh`; new integration groups `bybit`, `hyperliquid`,
`coinbase`

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a 200-entry watchlist mixed over all six markets costs at most 1 ms more per row than a
200-entry Binance watchlist when built and scrolled, and its live price updates take at most 10 % longer (SC-004, the
017 budget form); the search filters several thousand symbols per keystroke without a dropped frame (at most 100
results); one market's failure adds no delay to the others (SC-003)

**Constraints**: public data only, no key; per-service limits (Bybit one topic per subscribe message and pings every
20 s; Hyperliquid only catalog coins subscribed, pings every 30 s, at most 2 day-open requests at once; Coinbase 300
candles per request on the Exchange API, at most 5 requests at once, heartbeats subscribed); old stored data and links untouched (FR-003)

**Scale/Scope**: models (`listing.dart` new, `market_source.dart`), data (three repositories with their stream parsers,
`market_hub.dart`, `trade_candle.dart`, `live_connection.dart`), state (`price_feed.dart`, `alert_monitor.dart`,
`mvrv_feed.dart`, `app_state.dart` validation), routing, screens (watchlist, search, chart, alerts), widgets
(`coin_avatar.dart`), `app.dart`, `main.dart`, `AppStrings` (3 files), three source icons

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass so far (spec on `018-more-market-sources`; service access and the Coinbase intervals confirmed on 2026-11-29; the whole design is confirmed after the dual design documents) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); manual checks only supplement | pass: parsers, keys, base coins and `foldTrade` are pure and unit tested on recorded fixtures; repositories with `MockClient` and fake sockets; feeds, search, rows, chart and alerts as widget tests with `FakeRepository` per market; wrappers: `BybitRepository HTTP / WebSocket` → `bybit`, `HyperliquidRepository HTTP / WebSocket` → `hyperliquid`, `CoinbaseRepository HTTP / WebSocket` → `coinbase`, `LiveSocket.send` of `connectWebSocket()` → all three (device and web) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing tests keep passing `repository: FakeRepository()` (Binance spot) unchanged; tests that construct `PriceFeed` / `AlertMonitor` / `MvrvFeed` / `CoinAvatar` directly change their constructor arguments, not their assertions |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package (`web_socket`'s `sendText`, `http` POST) |

Post-design re-check: unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (components, Startup and watchlist prices, Opening a chart, Live
updates, Alerts, Stored Data, Decision Log), `specs/005-live-updates/` (`LiveConnection`, feeds), `specs/007-per-symbol-settings/`
(per-symbol keys), `specs/008-watchlist-sort-groups/` (lists, day opens), `specs/009-chart-drawings-alerts/`
(`AlertMonitor`), `specs/012-mvrv-zscore/` (`baseAssetOf()`, `MvrvFeed`), `specs/014-integration-tests/` (wrapper
table), `specs/015-fix-web-day-opens/` (cross-origin lesson), `specs/017-market-sources-icons/` (`MarketSource`,
`listingOf()`, `CoinAvatar`, the deferred requirements)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | one `MarketRepository` (Binance) passed from `FinChartApp` to every screen and feed; `MarketSource.binance` only; the search receives the watchlist's symbol list | `MarketHub` of six markets; `BybitRepository` (2 markets), `HyperliquidRepository` (2), `CoinbaseRepository` (1); four `MarketSource` values with icons; the search loads catalogs through the hub | new `lib/models/listing.dart`, `lib/data/market_hub.dart`, `lib/data/bybit_repository.dart`, `lib/data/bybit_stream.dart`, `lib/data/hyperliquid_repository.dart`, `lib/data/hyperliquid_stream.dart`, `lib/data/coinbase_repository.dart`, `lib/data/coinbase_stream.dart`, `lib/data/trade_candle.dart`, `assets/sources/{bybit,hyperliquid,coinbase}.svg`; changed `lib/app.dart`, `lib/main.dart`, `lib/models/market_source.dart`, `lib/data/live_connection.dart`, `lib/state/price_feed.dart`, `lib/state/alert_monitor.dart`, `lib/state/mvrv_feed.dart`, `lib/state/app_state.dart`, `lib/routing/app_routes.dart`, `lib/screens/watchlist_screen.dart`, `lib/screens/symbol_search_screen.dart`, `lib/screens/chart_screen.dart`, `lib/screens/alerts_screen.dart`, `lib/widgets/coin_avatar.dart`, `lib/widgets/indicator_sheet.dart`, `lib/l10n/app_strings*.dart`, `pubspec.yaml` (no change: `assets/sources/` is already declared) |
| Flows | prices: one fetch, one stream, one day-open loop; alerts: one stream; live: connect by URL only | prices and alerts per market; live: connect, send subscriptions, keep alive; Coinbase candles: REST seed + trades + closing refetch; search: all catalogs at once, failures per market | `architecture.md`: Startup and watchlist prices (per market), Live updates (subscribe / keep-alive), new flow "Coinbase live candle", Symbol search |
| Classes | `String symbol` everywhere; `listingOf(symbol)` always Binance spot; `coinOf()` by quote suffix; `ChartRoute(symbol)`; `PriceFeed(repository)`; `MvrvFeed.support(symbol)`; `CoinAvatar(symbol)` | listing keys in the same `String` places; `Market`, `Listing` (`key`, `parse`, `coin`); `ChartRoute(key)` with the `/chart/<market id>/<symbol>` form; `PriceFeed(hub)` with `statusOf()` / `errorOf()`; `MvrvFeed` by asset; `CoinAvatar(listing:)`; `LiveSocket.send`, `LiveConnection.subscribe` / `keepAlive`; `foldTrade()`; `listingOf()` removed (replaced by `Listing.parse`) | as listed; `AppStrings`: `perpetualMark`, `searchAll`, `searchFailed()`, `searchRetry`, `listingTitle()`, `rowNotLive` |
| Stored data | `watchlist`, `groups`, `setup.<SYMBOL>`, `view.<SYMBOL>.<iv>`, `drawings.<SYMBOL>` hold Binance symbols | the same keys hold listing keys; Binance keys unchanged | no migration; older builds would show other markets' entries as invalid Binance symbols (not a supported downgrade) |

**Conflicts with the current design**: one. `architecture.md` and `CLAUDE.md` say "a new market is a new
`MarketRepository` implementation, without changing screens"; the repositories follow that, but the screens and feeds
change once to address listings instead of bare symbols (no screen calls a service directly). Justified: the identity of
an entry (FR-002) is new; after this change a further market is again a repository plus a `Market` value.
**Owner decision (2026-11-29)**: accepted. The principle in `CLAUDE.md` and `architecture.md` is restated on this branch as
"a new market is a `MarketRepository` implementation plus a `Market` value (and its source icon), without changing screens".

**`specs/architecture.md` update required**: yes: component diagram (hub, repositories, markets), the flows above,
class diagrams (`Listing`, `Market`, `MarketHub`, feeds per market), Stored Data (listing keys), Decision Log (018:
listing keys without migration, per-market feeds, three new external services, Hyperliquid mid prices, Coinbase
trade-folded candles). `CLAUDE.md`: Architecture lines, Market Data (three services), the market principle, integration
groups, Roadmap. `specs/README.md`: index entry. `specs/014-integration-tests/data-model.md`: wrapper rows.

## Project Structure

### Documentation (this feature)

```text
specs/018-more-market-sources/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/market-sources.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── app.dart                          # MarketHub from repository + markets; passes it on
├── main.dart                         # the five new repositories
├── models/listing.dart               # new: Market, Listing (key, parse, coin)
├── models/market_source.dart         # four sources; listingOf() removed
├── data/market_hub.dart              # new
├── data/live_connection.dart         # send, subscribe, keepAlive
├── data/trade_candle.dart            # new: Trade, foldTrade()
├── data/bybit_repository.dart        # new (+ bybit_stream.dart)
├── data/hyperliquid_repository.dart  # new (+ hyperliquid_stream.dart)
├── data/coinbase_repository.dart     # new (+ coinbase_stream.dart)
├── state/price_feed.dart             # per market
├── state/alert_monitor.dart          # per market
├── state/mvrv_feed.dart              # by asset
├── state/app_state.dart              # addSymbol() validates listing keys
├── routing/app_routes.dart           # ChartRoute(key), both URL forms
├── screens/watchlist_screen.dart     # marks, per-market not-live
├── screens/symbol_search_screen.dart # catalogs, chips, failures
├── screens/chart_screen.dart         # repository and symbol of the listing
├── screens/alerts_screen.dart        # listingTitle()
├── widgets/coin_avatar.dart          # listing:
├── widgets/indicator_sheet.dart      # MVRV support by asset
└── l10n/app_strings*.dart
assets/sources/bybit.svg, hyperliquid.svg, coinbase.svg   # new (web3icons, MIT)

test/
├── models/listing_test.dart                     # keys, patterns, coins on all recorded catalogs
├── data/bybit_repository_test.dart, hyperliquid_repository_test.dart, coinbase_repository_test.dart
├── data/trade_candle_test.dart, live_connection_test.dart (subscribe / keep-alive)
├── data/fixtures/                               # recorded catalogs, candles, stream messages
├── state/price_feed_test.dart, alert_monitor_test.dart, app_state_test.dart (listing keys)
├── routing/app_routes_test.dart                 # both URL forms
├── widget/app_flow_test.dart                    # search, rows, chart, alerts with fakes per market
├── widget/mixed_sources_perf_test.dart          # SC-004
└── support/fake_repository.dart                 # unchanged API; one instance per market
integration_test/src/source_groups.dart, manifest.dart, device_test.dart, web_test.dart
```

**Structure Decision**: one file per source for REST and one for its stream parsers, as Binance; pure models and
folding apart; feeds keep their files and gain a per-market inner state.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| none | — | — |
