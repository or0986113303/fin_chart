# Implementation Plan: Watchlist Change Percentage, Sorting and Groups

**Branch**: `008-watchlist-sort-groups` | **Date**: 2026-11-24 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/008-watchlist-sort-groups/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

The watchlist shows each symbol's change since 00:00 UTC, can be ordered by hand or kept sorted, and is split into
switchable groups.

- **Change**: a new `MarketRepository.fetchDayOpens()` (Binance `ticker/tradingDay`, UTC, chunks of 100, per-symbol
  retry). `PriceFeed` keeps the day opens next to the live prices (miniTicker, unchanged) and derives `changes`. A
  timer at the next 00:00 UTC refetches the day opens. A failed day-open fetch is retried 3 times (2, 4, 8 s) before
  the change shows "—" (owner decision at design confirmation). Pure `dayChangePercent()` and `formatPercent()`.
- **Order**: the manual order of "All" stays the stored `watchlist`; each group has its own manual order. A
  `ListSort` per list (manual, or name / price / change, ascending / descending) is a lasting mode; the shown order is
  the pure `sortSymbols()` of the manual order. The screen holds the order while a finger is down or a scroll runs.
- **Groups**: `WatchGroup { id, name, symbols }` with generated ids; "All" always exists; a symbol may be in several
  groups. Chips switch the shown list (remembered). Name rules in the pure `validateGroupName()`, "All" in every
  language reserved.
- **Storage**: new keys `groups`, `listSorts`, `shownList` (versioned JSON / string, each read on its own); `watchlist`
  unchanged, so updating changes nothing for existing users.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui` (incl. `ReorderableListView`), `http`, `shared_preferences`,
`web_socket` (no new packages)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`. New keys `groups`, `listSorts`, `shownList`
(research Decision 11); `watchlist` unchanged.

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**:
- Sorting 50 symbols on every live price update stays within one frame (SC-004); `sortSymbols` is O(n log n) on
  at most a few hundred entries.
- One day-open request per 100 watchlist symbols per load, refresh, reconnect and midnight.

**Constraints**:
- Public Binance market data only, no key; `ticker/tradingDay` verified on `data-api.binance.vision` on 2026-11-24.
- The live price stream of 005 (miniTicker) stays unchanged.
- Rows never move under a finger (FR-008).

**Scale/Scope**:
- New: `lib/models/day_open.dart`, `lib/models/list_sort.dart`, `lib/models/watch_group.dart`.
- Changed: `MarketRepository`, `BinanceRepository`, `SettingsStore`, `AppState`, `PriceFeed`, `WatchlistScreen`,
  `util/format.dart`, `AppStrings` and both languages; `test/support/fake_repository.dart`.
- Unchanged: chart page, indicators, routing.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec with three owner clarifications on `008-watchlist-sort-groups`, Design Delta below; confirmation pending (workflow step 5) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: change, format, sort and name rules are pure functions; `parseDayOpens` and the retry are tested with `MockClient`; `PriceFeed` with a fake clock; `AppState` with mock preferences; flows in `app_flow_test.dart` (see quickstart "Automated checks") |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: no test is removed; `symbolAlreadyInWatchlist` and `ValueKey('remove-<SYMBOL>')` are kept so existing assertions keep their meaning; `FakeRepository` gains `fetchDayOpens` |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Post-design re-check (after Phase 1): unchanged, all pass. The contract adds no package; every rule has a named test
location.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/005-live-updates/` (PriceFeed, miniTicker stream, pausing),
`specs/007-per-symbol-settings/` (stored data pattern, AppState mutator rules), `specs/003-i18n-language-setting/`
(texts through `AppStrings`).

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `WatchlistScreen` shows `AppState.watchlist` with prices from `PriceFeed`; `MarketRepository` has `fetchPrices` / `fetchCandles` / `watch*` | `WatchlistScreen` shows one list (All or a group) in its sorted or manual order, with list chips, sort menu, row menu and group dialogs; `PriceFeed` also holds day opens and changes; `MarketRepository.fetchDayOpens()` | new `lib/models/day_open.dart`, `list_sort.dart`, `watch_group.dart`; changed `market_repository.dart`, `binance_repository.dart`, `settings_store.dart`, `app_state.dart`, `price_feed.dart`, `watchlist_screen.dart`, `util/format.dart`, `lib/l10n/*`, `test/support/fake_repository.dart` |
| Flows | Startup: `fetchPrices()` + miniTicker; refresh / resume / reconnect fetch prices again | the same, each price fetch followed by `fetchDayOpens(watchlist)`; a timer at 00:00 UTC refetches day opens; watchlist rows ordered by `sortSymbols`, held during a touch or scroll | updated sequence "Startup and watchlist prices"; new flows "Sorting and holding the order" and "Groups" in `architecture.md` |
| Classes | `AppState.addSymbol(symbol)`, `removeSymbol(symbol)`; `PriceFeed.prices`; `PriceUpdate` | `AppState` gains `groups`, `shownList`, `symbolsOf`, `sortOf`, `removeFromGroup`, `moveSymbol`, `setSort`, `createGroup`, `renameGroup`, `deleteGroup`, `setGroupMembership`, `showList`; `addSymbol` gains `{groupId}`; `PriceFeed` gains `dayOpens`, `changes`, `now`; new `DayOpen`, `ListId`, `WatchGroup`, `ListSort`, `SortKey`, `GroupNameError` | see [contracts/watchlist.md](contracts/watchlist.md) |
| Stored data | `watchlist` (string list), 007 keys, `language` | new `groups`, `listSorts` (versioned JSON), `shownList` (string); `watchlist` unchanged in format and meaning | `SettingsStore` load / save for the three keys; unreadable values fall back independently |

**Conflicts with the current design**: none. The live price stream, the chart page and the 007 keys are untouched.
`architecture.md` "Startup and watchlist prices" gains the day-open fetch; this extends it.

**`specs/architecture.md` update required**: yes. Sections to update:
- Component diagram: `DayOpen`, `ListSort`, `WatchGroup` nodes; `WatchlistScreen` label; `fetchDayOpens`.
- Main flows: startup with day opens and the midnight timer; new flows for sorting with the hold (FR-008) and for groups.
- Class diagrams: `MarketRepository`, `AppState`, `PriceFeed`, `SettingsStore`, `WatchlistScreen`, the new models.
- Stored Data: `groups`, `listSorts`, `shownList`.
- Decision Log: an entry for 008.

CLAUDE.md also needs updates: "Architecture" tree (new models, `fetchDayOpens`, `PriceFeed` changes, watchlist
screen), "Market Data" (`ticker/tradingDay`), Roadmap.

## Project Structure

### Documentation (this feature)

```text
specs/008-watchlist-sort-groups/
├── plan.md              # This file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/
│   └── watchlist.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks (not yet)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/
│   ├── day_open.dart        # new: DayOpen, dayChangePercent()
│   ├── list_sort.dart       # new: SortKey, ListSort, sortSymbols()
│   └── watch_group.dart     # new: ListId, WatchGroup, GroupNameError, validateGroupName(), nextGroupId()
├── data/
│   ├── market_repository.dart   # fetchDayOpens()
│   ├── binance_repository.dart  # tradingDay request, chunks, retry, parseDayOpens()
│   └── settings_store.dart      # groups / listSorts / shownList
├── state/
│   ├── app_state.dart       # groups, sorts, shown list, mutators
│   └── price_feed.dart      # day opens, changes, midnight timer
├── screens/
│   └── watchlist_screen.dart    # chips, rows with change, sort / row menus, dialogs, order hold
├── util/
│   └── format.dart          # formatPercent(), percentSign()
└── l10n/                    # app_strings.dart, app_strings_zh_hant.dart, app_strings_en.dart

test/
├── models/      # day_open_test, list_sort_test, watch_group_test (new)
├── data/        # binance_repository_test, settings_store_test
├── state/       # app_state_test, price_feed_test
├── util/        # format_test
├── l10n/        # app_strings_test
├── support/     # fake_repository.dart
└── widget/      # app_flow_test
```

**Structure Decision**: single Flutter project; the files above are the complete list of additions and changes.

## Complexity Tracking

No violations; nothing to justify.
