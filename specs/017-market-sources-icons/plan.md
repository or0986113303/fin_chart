# Implementation Plan: Icons for Coins and Market Sources

**Branch**: `017-market-sources-icons` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/017-market-sources-icons/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Every symbol shows the icon of its base coin (watchlist row, search result, chart page) with the icon of its market
source overlaid on the bottom-right corner, and the chart page names the source and the market kind. Coin icons are
SVG files of the MIT-licensed web3icons set, downloaded on demand from the jsDelivr CDN at a pinned version, kept in
`SharedPreferences` and drawn with the new package `flutter_svg`; a coin without an icon shows a coloured letter badge,
and a failed coin is asked for again at most once a day. One app-wide `CoinIconFeed` owns the downloads, so each coin
is requested once and nothing waits for icons. Binance is the only source (`MarketSource.binance`, spot); the new
sources of 018 plug into `MarketSource` / `listingOf()`. Research: [research.md](research.md) D1–D14; contract:
[contracts/coin-icons.md](contracts/coin-icons.md).

**Owner confirmation** (2026-11-28): the owner accepted the new external service (jsDelivr serving web3icons, D1:
the app requests one file per coin shown, the CDN sees which coins; MIT licence notice shipped) and the new package
`flutter_svg` (D2). The rejected fallback was PNG icons from `cryptocurrency-icons` (about 480 coins, no KAS).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `characters`; **new:
`flutter_svg`** (SVG coin and source icons, research D2)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: new keys `coinIcon.<COIN>` and
`coinIconMisses`; no existing key changes

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh`; new integration group `icons`

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: in a 200-symbol watchlist, drawing a row's coin icon instead of its badge costs at most 1 ms
per row shown when the list is built and when it is scrolled, and live price updates take at most 10 % longer than
without icons (SC-001, SC-002; the per-row budget replaced "within 10 %" for building and scrolling with the owner's
approval on 2026-11-29, research D10); icons never delay prices or charts (FR-005)

**Constraints**: public service without a key; open cross-origin access for the web; at most 4 downloads at once,
each coin once (SC-003), a miss retried after 24 h (FR-004); SVG ≤ 32 KB; source names untranslated, market kinds
translated (FR-008)

**Scale/Scope**: models (`market_source.dart`, coin helpers), data (`coin_icon_repository.dart`,
`settings_store.dart`), state (`coin_icon_feed.dart`), widget (`coin_avatar.dart`), screens (watchlist, search,
chart title), `app.dart` (owns the feed), `AppStrings` (3 files), `pubspec.yaml` (package, assets), one asset

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass so far (D1 and D2 confirmed by the owner on 2026-11-28; the whole design is confirmed after the dual design documents) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); manual checks only supplement | pass: feed, store, badge and listing as unit tests with `FakeCoinIconRepository`; avatar, rows, chart title, both languages and the 200-row timing as widget tests; wrappers: `JsDelivrCoinIconRepository` → new group `icons` (device and web); `flutter_svg` is pure Dart and reached by `flutter test` |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: no existing assertion changes; tests that read the chart title keep their finders (the symbol stays a `Text`) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass with one new package: `flutter_svg` (no SDK way to draw SVG; widely used, pure Dart; research D2). Reported by `scripts/lock_report.sh` |

Post-design re-check: unchanged, all pass (D1 / D2 confirmed by the owner on 2026-11-28).

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram, Startup and watchlist prices, Opening a chart,
Stored Data, Decision Log), `specs/012-mvrv-zscore/` (`baseAssetOf()`, the app-wide `MvrvFeed` pattern, the second
external service), `specs/014-integration-tests/` (wrapper → group table), `specs/015-fix-web-day-opens/` (cross-origin
lesson)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | watchlist rows and search results show text only; the chart title is the symbol; two external services (Binance, Coin Metrics) | + `CoinIconFeed` (app-wide, owned by `FinChartApp`), `CoinIconRepository` / `JsDelivrCoinIconRepository` (third external service), `CoinAvatar` widget, `MarketSource` / `MarketKind` models | new `lib/models/market_source.dart`, `lib/data/coin_icon_repository.dart`, `lib/state/coin_icon_feed.dart`, `lib/widgets/coin_avatar.dart`, `assets/sources/binance.svg`, `assets/licenses/web3icons.txt`, `lib/util/contrast.dart` (`textColorOn()`, the
contrast rule moved out of the painter); changed `lib/widgets/candle_chart.dart` (`labelTextOn()` delegates to
`textColorOn()`), `lib/app.dart`, `lib/screens/watchlist_screen.dart`, `lib/screens/symbol_search_screen.dart`, `lib/screens/chart_screen.dart`, `lib/data/settings_store.dart`, `lib/l10n/app_strings*.dart`, `pubspec.yaml` |
| Flows | — | new flow "Showing a coin icon": avatar → `ensure(coin)` → store or download (≤ 4, once per coin, miss retried after 24 h) → notify → icon replaces badge | `architecture.md`: new sequence diagram |
| Classes | `baseAssetOf()` for MVRV only; `CandleChartPainter.labelTextOn()` holds the contrast rule | + `coinOf()`, `badgeLetters()`, `badgeColor()` (ARGB `int`), `listingOf()`, `CoinIconState` (sealed), `AppStrings.marketKind()` / `sourceAndKind()`; the contrast rule moves to `textColorOn()` in `lib/util/contrast.dart`, used by the badge, and `labelTextOn()` delegates to it | as listed; existing `labelTextOn()` tests unchanged |
| Stored data | no icon data | + `coinIcon.<COIN>`, `coinIconMisses` (versioned JSON) | additive; older builds ignore them |

**Conflicts with the current design**: none. `FinChartApp` gains a third app-wide owned object (after `AlertMonitor`
and `MvrvFeed`), passed to the screens through constructors like the others.

**`specs/architecture.md` update required**: yes: component diagram (feed, repository, avatar, models), the new flow,
class diagrams, Stored Data, Decision Log (017: icons, the third external service, `flutter_svg`). `CLAUDE.md`:
Architecture lines, Market Data (the icon CDN), Implementation Conventions (icons never awaited), integration groups.
`specs/README.md`: index entry.

## Project Structure

### Documentation (this feature)

```text
specs/017-market-sources-icons/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/coin-icons.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── app.dart                        # owns CoinIconFeed, passes it on
├── models/market_source.dart       # new: MarketSource, MarketKind, listingOf(), coinOf(), badge helpers
├── data/coin_icon_repository.dart  # new: interface + JsDelivrCoinIconRepository
├── data/settings_store.dart        # coin icon keys
├── state/coin_icon_feed.dart       # new
├── widgets/coin_avatar.dart        # new
├── widgets/candle_chart.dart       # labelTextOn() delegates to textColorOn()
├── util/contrast.dart              # new: textColorOn()
├── screens/watchlist_screen.dart   # leading avatar
├── screens/symbol_search_screen.dart
├── screens/chart_screen.dart       # title with avatar and source line
└── l10n/app_strings*.dart          # market kinds, sourceAndKind
assets/sources/binance.svg          # new (web3icons, MIT)
assets/licenses/web3icons.txt       # new (MIT licence notice)

test/
├── models/market_source_test.dart
├── util/contrast_test.dart
├── data/coin_icon_repository_test.dart, settings_store_test.dart
├── state/coin_icon_feed_test.dart
├── support/fake_coin_icon_repository.dart
└── widget/coin_avatar_test.dart, watchlist_icons_perf_test.dart, app_flow_test.dart
integration_test/src/icon_groups.dart, manifest.dart
```

**Structure Decision**: one model file for source, kind and coin helpers; the feed mirrors `MvrvFeed`; the avatar is
one widget used in three places.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| new package `flutter_svg` | the chosen icon set is SVG only; Flutter cannot draw SVG | PNG sets cover too few coins (no KAS); a hand-written SVG parser is larger and riskier |
