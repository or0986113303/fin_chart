---

description: "Task list for 008-watchlist-sort-groups"
---

# Tasks: Watchlist Change Percentage, Sorting and Groups

**Input**: Design documents from `/specs/008-watchlist-sort-groups/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/watchlist.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- **Skeleton first** (so tests fail at run time, never with analyzer errors; adopted from 007): each story starts with a
  skeleton task that creates the classes and signatures its tests use. Plain data (fields, constructors, constants,
  `copyWith`, `==`, `hashCode`) and texts are written for real; behaviour is `throw UnimplementedError()`. The skeleton
  task leaves the whole project analyzable (`scripts/analyze.sh` reports zero issues) before any test is written.
- **Existing assertions keep their meaning**: do not change existing expectations; `ValueKey('remove-<SYMBOL>')`,
  `symbolAlreadyInWatchlist`, `AppState.addSymbol(symbol)` and `removeSymbol(symbol)` keep their behaviour on "All".
  Review the assertion report at the end of each phase and explain every listed item.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

Abbreviations: **DM** = [data-model.md](data-model.md), **C** = [contracts/watchlist.md](contracts/watchlist.md),
**R** = [research.md](research.md) (D*n* = Decision *n*).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: No new packages (plan Technical Context); confirm the starting point.

- [X] T001 Run `scripts/check.sh` on the branch before any change and record the test count (baseline 464) in this
  task's line when done. Done 2026-11-24: passes, 464 tests, zero analyzer issues.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: `ListId`, used by the US2 and US3 APIs.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T002 Skeleton: create lib/models/watch_group.dart with `ListId` only (data-model.md `ListId` values `ListId.all`
  and `ListId.group(id)` with their storage forms; `==` / `hashCode`, `storageForm`), `ListId.parse()` throwing.
- [X] T003 [P] Unit tests in test/models/watch_group_test.dart (group `ListId`): storage forms `all` / `g1`, `parse()`
  of `all`, a group id and the empty string (`null`), equality.
- [X] T004 Implement `ListId.parse()` in lib/models/watch_group.dart per DM "ListId".
- [X] T005 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - See how much each market moved (Priority: P1) 🎯 MVP

**Goal**: every watchlist row shows the change since 00:00 UTC, coloured, live, with retries and the midnight rollover
(FR-001–FR-003).

**Independent Test**: with `FakeRepository` day opens below, above and equal to the prices, each row shows the right
text and colour; a live price changes the percentage; a failing day-open fetch is retried 3 times before "—".

### Skeleton for User Story 1

- [X] T006 [US1] Skeleton per Phase Rules:
  - lib/models/day_open.dart: `DayOpen` with DM `DayOpen.open` and `DayOpen.start` (constructor, `==`, `hashCode`),
    `isFor()` and `dayChangePercent()` throwing;
  - lib/util/format.dart: `formatPercent()` and `percentSign()` throwing;
  - lib/data/market_repository.dart: abstract `fetchDayOpens(Set<String> symbols)` (C "MarketRepository");
  - lib/data/binance_repository.dart: `fetchDayOpens()` and top-level `parseDayOpens()` throwing;
  - test/support/fake_repository.dart: a real `fetchDayOpens()` per C (configurable `dayOpens`, `dayOpensError`,
    `dayOpensFailures` = number of calls that fail before succeeding, `dayOpensGate`, call log entry
    `fetchDayOpens`; default day opens derived from the fake prices so existing flows see a change);
  - lib/state/price_feed.dart: constructor parameter `DateTime Function()? now`, getters `dayOpens` and `changes`
    returning empty maps, no fetching yet.

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T007 [P] [US1] Unit tests in test/models/day_open_test.dart: `dayChangePercent` up / down / equal, `null` price
  or open; `isFor` on the same UTC day, the previous day and across a local-time offset (DM `DayOpen.start` is UTC).
- [X] T008 [P] [US1] Unit tests in test/util/format_test.dart: `formatPercent` `2.346` → `+2.35%` (`2.345` is `2.34499…` as a double), `-1.2` → `-1.20%`,
  `0` → `0.00%`, `-0.004` → `0.00%`, `1250` → `+1250.00%`; `percentSign` of the same values (R D4).
- [X] T009 [P] [US1] Repository tests in test/data/binance_repository_test.dart (group `fetchDayOpens`, `MockClient`):
  request path and query (`symbols` JSON array, `type=MINI`); 150 symbols → two requests of 100 and 50; a 400 for a
  chunk → one `symbol=` request per symbol, a still failing symbol left out; an empty set → no request; network error
  → `MarketDataException`. `parseDayOpens`: array and single object, skipped entries without `symbol`, with
  `openPrice` ≤ 0 or non-numeric (DM `DayOpen.open`), without integer `openTime`; symbols upper case (R D1, D2).
- [X] T010 [P] [US1] Feed tests in test/state/price_feed_test.dart (group `day opens`, `testWidgets` fake clock,
  injected `now`) per C "PriceFeed" and DM "Day-open fetch states":
  - after the price fetch, `fetchDayOpens` is called with the current symbols, also when the price fetch failed;
    `changes` derived for symbols with a price and a day open, recomputed on a live price;
  - `setSymbols()` with a new symbol fetches day opens for the new set;
  - failure → retries after 2, 4 and 8 s with the previous day opens still used; success on retry 2 stops retrying;
  - three failed retries → day opens not for today dropped (their changes disappear), today's kept, and the midnight
    timer is still armed: the next 00:00 UTC fetches again without a refresh;
  - midnight timer fires at the next 00:00 UTC + 1 s and refetches; `pause()` cancels timer and retries; `resume()`
    fetches again; a refresh during retries restarts with 3 retries;
  - a day-open failure never sets `error`.
- [X] T011 [P] [US1] Widget flow tests in test/widget/app_flow_test.dart (group `change percentage`):
  `Key('change-BTCUSDT')` shows `formatPercent` text in `CandleChartPainter.bull`, a falling symbol in `.bear`, an
  unchanged one in the theme's `onSurfaceVariant`; a pushed live price changes the text after `pumpAndSettle()`;
  without a day open the row shows "—".

### Implementation for User Story 1

- [X] T012 [P] [US1] Implement `DayOpen.isFor()` and `dayChangePercent()` in lib/models/day_open.dart per DM "DayOpen".
- [X] T013 [P] [US1] Implement `formatPercent()` and `percentSign()` in lib/util/format.dart per R D4.
- [X] T014 [US1] Implement `parseDayOpens()` and `fetchDayOpens()` in lib/data/binance_repository.dart per C
  "BinanceRepository" (chunks of 100, per-symbol retry on a status error, R D1–D2; entries validated per DM
  `DayOpen.open`, `DayOpen.start`).
- [X] T015 [US1] Implement day opens, `changes`, retries and the midnight timer in lib/state/price_feed.dart per C
  "PriceFeed", R D3 and DM "Day-open fetch states". Check the disposed flag after every `await`; never await a
  subscription's `cancel()` inside code under test (CLAUDE.md "Async loading and live data").
- [X] T016 [US1] Show the change in each row of lib/screens/watchlist_screen.dart: a separate
  `Text(key: Key('change-<SYMBOL>'))` next to the price, colour by `percentSign()` (C "WatchlistScreen" Rows); the
  price stays in its own `Text` with unchanged content, so existing `find.text('<price>')` assertions keep matching;
  pass no `now` (default clock).
- [X] T017 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Story 1 is fully functional and testable independently

---

## Phase 4: User Story 2 - Put the watchlist in the order I want (Priority: P2)

**Goal**: manual order (drag and row menu) and a lasting sort per list, held during a touch (FR-004–FR-008), for
"All" (groups come in US3).

**Independent Test**: move a symbol to the top, restart: still on top; sort by change descending and push live prices:
rows reorder, except while a gesture is held; back to manual: the manual order returns.

### Skeleton for User Story 2

- [X] T018 [US2] Skeleton per Phase Rules:
  - lib/models/list_sort.dart: `SortKey`, `ListSort` with DM `ListSort.key` and `ListSort.descending`
    (`ListSort.manual`, `==`, `hashCode`, `storageForm`), `ListSort.parse()` and `sortSymbols()` throwing;
  - lib/data/settings_store.dart: `loadListSorts()` / `saveListSorts()` throwing;
  - lib/state/app_state.dart: `symbolsOf(ListId)`, `sortOf(ListId)`, `moveSymbol()`, `setSort()` throwing
    (C "AppState");
  - lib/l10n/app_strings.dart and both languages: `sort`, `sortManual`, `sortNameAsc`, `sortNameDesc`,
    `sortPriceAsc`, `sortPriceDesc`, `sortChangeAsc`, `sortChangeDesc`, `rowMenu` with their real texts (C
    "AppStrings").

### Tests for User Story 2

- [X] T019 [P] [US2] Unit tests in test/models/list_sort_test.dart: storage forms and `parse()` of all seven values and
  of unknown text; `sortSymbols` per DM "ListSort" (each key and direction, case-insensitive names, ties keep manual
  order, missing price / change last in both directions, manual returns the input unchanged); SC-004: sorting 200
  symbols by change finishes in under 100 ms (`Stopwatch`, as the 007 SC-003 test).
- [X] T020 [P] [US2] Store tests in test/data/settings_store_test.dart (group `list sorts`): round trip of
  `{"v":1,"sorts":{...}}`; unreadable JSON, other version or unknown sort values → `null` or skipped entries (R D11).
- [X] T021 [P] [US2] State tests in test/state/app_state_test.dart (group `order and sort`): `moveSymbol(ListId.all,
  ...)` reorders `watchlist`, notifies once, persists `watchlist`; invalid index, unknown symbol or a sorted list →
  `false`, nothing changes; `setSort` persists `listSorts` and survives `load()`; unchanged sort does not notify;
  `sortOf` defaults to manual; a sort never changes `watchlist`.
- [X] T022 [P] [US2] Widget flow tests in test/widget/app_flow_test.dart (group `order and sort`), US2 scenarios 1–7:
  row menu `Key('move-up')` / `Key('move-down')` move a row and survive a restart; `Key('sort-button')` →
  `Key('sort-change-desc')` orders by change; a pushed live price that changes the leader reorders the rows; with a
  pointer held down on the list (`tester.startGesture()`) a reorder is deferred until `up()`; the same while a scroll
  runs (deferred until the scroll ends); a symbol added while the order is held appears at the end of the held
  order and at its sorted place after the release (R D7); `Key('sort-manual')`
  restores the manual order; move items are disabled while sorted; a new symbol under a name sort appears at its
  sorted place.

### Implementation for User Story 2

- [X] T023 [P] [US2] Implement `ListSort.parse()` and `sortSymbols()` in lib/models/list_sort.dart per DM "ListSort"
  and R D6.
- [X] T024 [P] [US2] Implement `loadListSorts()` / `saveListSorts()` in lib/data/settings_store.dart per DM "Stored
  data" (`listSorts`).
- [X] T025 [US2] Implement `symbolsOf`, `sortOf`, `moveSymbol`, `setSort` and the `listSorts` loading in
  lib/state/app_state.dart per C "AppState" rules 1–3 (for `ListId.all`; a `ListId.group` returns empty / `false`
  until US3).
- [X] T026 [US2] In lib/screens/watchlist_screen.dart: rows ordered by `sortSymbols()`; `ReorderableListView` in the
  manual order (`onReorder` → `moveSymbol`); row menu `Key('row-menu-<SYMBOL>')` with move up / down; sort button and
  menu with the seven keys (C "WatchlistScreen"); the hold of R D7 (pointer and scroll notifications, re-sort once
  on release).
- [X] T027 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Keep markets in groups (Priority: P3)

**Goal**: groups as separate lists switched one at a time, each with its own order and sort; add / remove semantics;
everything persisted (FR-009–FR-017).

**Independent Test**: create "Majors" with two symbols, switch lists, restart: same groups and shown list; delete the
group: every symbol still in "All".

### Skeleton for User Story 3

- [X] T028 [US3] Skeleton per Phase Rules:
  - lib/models/watch_group.dart: `WatchGroup` with DM `WatchGroup.id`, `WatchGroup.name`, `WatchGroup.symbols`
    (constructor, `copyWith`, `==`, `hashCode`, `maxNameLength`), `GroupNameError` (`empty`, `tooLong`, `duplicate`), `validateGroupName()` and `nextGroupId()` throwing;
  - lib/data/settings_store.dart: `loadGroups()` / `saveGroups()`, `loadShownList()` / `saveShownList()` throwing;
  - lib/state/app_state.dart: `groups`, `shownList`, `removeFromGroup`, `createGroup`, `renameGroup`, `deleteGroup`,
    `setGroupMembership`, `showList` throwing; `addSymbol` gains `{String? groupId}` (a non-null value throws for now,
    `null` keeps today's behaviour);
  - lib/l10n/app_strings.dart and both languages: `listAll`, `newGroup`, `renameGroup`, `deleteGroup`,
    `deleteGroupMessage(name)`, `groupName`, `groupNameEmpty`, `groupNameDuplicate`, `groupNameTooLong(max)`, `save`,
    `emptyGroupHint`,
    `groups`, `noGroupsHint`, `symbolAlreadyInGroup(symbol, group)` with real texts (C "AppStrings").

### Tests for User Story 3

- [X] T029 [P] [US3] Unit tests in test/models/watch_group_test.dart (groups `WatchGroup`, `validateGroupName`,
  `nextGroupId`): trimming, empty, 40 characters accepted and 41 `tooLong` (after trimming), duplicate ignoring case,
  the order empty → tooLong → duplicate, accepted names; `g1` for none, one above the highest,
  gaps not reused while a higher id exists (DM `WatchGroup.id`, `WatchGroup.name`).
- [X] T030 [P] [US3] Store tests in test/data/settings_store_test.dart (group `groups and shown list`): round trip of
  `groups` and `shownList`; unreadable or other-version `groups` → `null`; groups with an invalid id, an empty or too
  long name skipped, the first of groups sharing an id or name kept (DM "Loading" 2, `WatchGroup.id`,
  `WatchGroup.name`).
- [X] T031 [P] [US3] State tests in test/state/app_state_test.dart (group `groups`) per C "AppState" and DM
  "Mutators":
  - `createGroup` adds an empty group with the next id and shows it; empty / 41 characters / duplicate / "All" name
    in either language → the matching error, nothing changes;
  - `renameGroup` keeps id, symbols and sort; `deleteGroup` removes the group and its sort and shows "All" when it
    was shown;
  - `setGroupMembership` add / remove; a symbol in several groups; unknown group or symbol not in the watchlist →
    `false`;
  - `addSymbol(s, groupId:)` adds to the watchlist when new and to the group; `false` only when already in the group;
  - `removeFromGroup` keeps the symbol in "All" and other groups; `removeSymbol` removes it from every group;
  - `moveSymbol` and `setSort` on a group work on the group's own order and sort, "All" unchanged;
  - `load()`: group symbols not in the watchlist and duplicates dropped (DM `WatchGroup.symbols`); a stored group
    with an invalid name or a duplicate name never reaches `groups` (end-to-end check of DM "Loading" 2); sorts of
    missing
    lists dropped; `shownList` of a missing group → `ListId.all`; each key unreadable on its own keeps the others and
    the watchlist (FR-015, SC-006).
- [X] T032 [P] [US3] l10n tests in test/l10n/app_strings_test.dart: `deleteGroupMessage`, `symbolAlreadyInGroup` and
  `groupNameTooLong` place each value exactly once in both languages; zh-Hant expectations from `AppStringsZhHant()`.
- [X] T033 [P] [US3] Widget flow tests in test/widget/app_flow_test.dart (group `groups`), US3 scenarios 1–9:
  `Key('new-group')` → name dialog → `Key('group-name-save')` creates and selects the chip; `Key('row-menu-…')` →
  `Key('edit-groups')` → `Key('group-check-g1')` adds from "All"; `Key('list-all')` / `Key('list-g1')` switch; add
  while a group is shown; remove in a group vs in "All"; rename and refused names with the error text; delete with
  `Key('confirm-delete-group')` / `Key('cancel-delete-group')`; with "All" shown, `Key('menu-rename-group')` and
  `Key('menu-delete-group')` are absent from the app bar menu (FR-010); per-list sort; restart keeps groups and the shown list;
  open a chart and go back to the same list; dialogs and chips in English after a language switch.

### Implementation for User Story 3

- [X] T034 [P] [US3] Implement `validateGroupName()` and `nextGroupId()` in lib/models/watch_group.dart per
  data-model.md `WatchGroup.name` (empty, `tooLong` above `WatchGroup.maxNameLength`, duplicate) and `WatchGroup.id`,
  and R D10.
- [X] T035 [US3] Implement `loadGroups()` / `saveGroups()` and `loadShownList()` / `saveShownList()` in
  lib/data/settings_store.dart per DM "Stored data" (`groups`, `shownList`) and DM "Loading" 2 (uses
  `validateGroupName()` of T034, so after T034).
- [X] T036 [US3] Implement the group members and mutators of lib/state/app_state.dart per C "AppState" rules 1–4, DM
  "Mutators" and "Loading" (reserved names from `AppStrings.forLanguage(l).listAll` for every `AppLanguage`, R D10;
  R D12 for add / remove). Extend `symbolsOf`, `sortOf`, `moveSymbol` and `setSort` to groups.
- [X] T037 [US3] In lib/screens/watchlist_screen.dart: list chips, new-group chip, name and delete dialogs, app bar
  menu items for rename / delete, `edit-groups` row menu item with the groups dialog, add with `groupId`, remove per
  shown list, empty group hint (C "WatchlistScreen"). Check `mounted` after every `await`.
- [X] T038 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: all stories work

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T039 Manual validation per quickstart.md steps 1–10 on the web, and "Update from an earlier version". Steps that
  need the owner's browser are run by the owner and reported back; record the results in format-comparison.md.
- [X] T040 Update `specs/architecture.md` as listed in plan.md Design Delta (component diagram, startup flow with day
  opens and the midnight timer, new flows for sorting with the hold and for groups, class diagrams, Stored Data,
  Decision Log); add the 008 row to specs/README.md.
- [X] T041 Dual design documents: update `format-comparison.md` with what the implementation actually changed (the
  "Actually changed" column, effort, `/speckit-analyze` findings, Verdict) and the Decision Log of legacy-design.md.
- [X] T042 Update `CLAUDE.md`: "Architecture" tree (new models, `fetchDayOpens`, `PriceFeed`, watchlist screen,
  tests), "Market Data" (`ticker/tradingDay`), "AppState mutators" if needed, the Roadmap (item 2 done).
- [X] T043 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch.
- [X] T044 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3)
  - US2 sorts by change, so its change-sort tests use the `changes` of US1; with US1 not done they would see no
    changes (missing values last). Do US1 first.
  - US3 extends the US2 members (`symbolsOf`, `sortOf`, `moveSymbol`, `setSort`) to groups.
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Skeleton → tests (run, confirm they fail at run time) → models and pure functions → store → state → screen →
  `scripts/check.sh`
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Within a story, the test tasks marked [P] touch different files and can be written together after the skeleton.
- T012 / T013 and T023 / T024 touch different files. T035 uses T034's `validateGroupName()`, so it follows T034.
- `app_state.dart`, `watchlist_screen.dart`, `settings_store.dart` and `app_flow_test.dart` are changed by several
  stories; their tasks are sequential across stories.

### Parallel Example: User Story 1

```text
After T006: T007 (day_open_test), T008 (format_test), T009 (binance_repository_test), T010 (price_feed_test),
T011 (app_flow_test) can be written in any order.
Then T012 (day_open.dart) and T013 (format.dart) in any order, followed by T014 → T015 → T016.
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report
4. Add User Story 3 → Test independently → report
5. Each story adds value without breaking previous stories

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
