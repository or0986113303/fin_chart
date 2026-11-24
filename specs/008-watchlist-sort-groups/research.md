# Research: Watchlist Change Percentage, Sorting and Groups

Feature: [spec.md](spec.md) · Plan: [plan.md](plan.md)

Each decision lists what was chosen, why, and what else was considered. "Q1"–"Q3" refer to the clarifications in the
spec (session 2026-11-24).

## Decision 1: Source of the day open (Q1 = since 00:00 UTC)

- **Decision**: a new `MarketRepository.fetchDayOpens(Set<String> symbols)` returning `Map<String, DayOpen>`
  (open price and the start of the UTC day). `BinanceRepository` calls
  `GET /api/v3/ticker/tradingDay?symbols=[...]&type=MINI` (default `timeZone` 0 = UTC) in chunks of at most 100
  symbols, and parses `openPrice` and `openTime`.
- **Rationale**: one request for the whole watchlist; verified on 2026-11-24 against `data-api.binance.vision`
  (public, no key): it returns `openPrice` and `openTime` = 00:00 UTC of the current day, identical to the open of the
  current 1d kline. The live price stays on the existing miniTicker stream (005), and the change is computed from the
  live price and the day open, so the change updates with every price (FR-003, SC-002).
- **Alternatives considered**:
  - One `klines?interval=1d&limit=1` request per symbol: reuses `parseKlines()`, but N requests per load and per
    midnight.
  - Replace the miniTicker stream with `<symbol>@kline_1d`: its payload carries the day open and rolls over at midnight
    by itself, but it updates every 2 s instead of 1 s, changes the 005 stream contract, and makes
    `parseMiniTickerMessage()` and its tests dead code to be removed. Rejected: more churn for a gain (automatic
    rollover) that Decision 3 gets with a timer.
  - miniTicker's own `o` field: it is the open of the rolling 24 h window, not of the UTC day (Q1 rejected that).

## Decision 2: A failing symbol in a tradingDay batch

- **Decision**: when a chunk fails with a status error (Binance rejects the whole request if one symbol is unknown,
  for example a delisted pair), fetch that chunk's symbols one by one with `symbol=`; a symbol that still fails is
  left out of the result (its change shows "—"). Network errors are not retried here.
- **Rationale**: one bad symbol must not hide the change of all others (edge case "each column shows what it has").
- **Alternatives considered**: fail the whole fetch (one delisted symbol blanks every change); validate symbols
  against `fetchPrices()` first (an extra dependency between the two requests).

## Decision 3: Midnight rollover

- **Decision**: `PriceFeed` keeps the day opens and schedules one `Timer` for the next 00:00 UTC (plus 1 s) after each
  successful day-open fetch and after the retries gave up (so a failure at midnight is tried again the next
  midnight even without a refresh); when it fires, the day opens are fetched again. The day opens are fetched after
  every price fetch whatever its result: a price failure does not skip them. `pause()` cancels the timer, `resume()`
  fetches again as today (which also covers "midnight while the app is hidden"). The clock is injectable
  (`DateTime Function() now`) for tests.
- **Retries (owner decision at design confirmation, 2026-11-24)**: a failed day-open fetch (any trigger: load,
  refresh, resume, reconnect catch-up, midnight) is retried up to 3 times after 2, 4 and 8 s (the start of the
  `LiveConnection` backoff). During the retries the previous day opens stay in use, so the shown changes do not
  flicker to "—", also across midnight (the old day's change stays for up to about 14 s). When the third retry fails,
  day opens whose `start` is not the current UTC day are dropped, so the change shows "—" until a later trigger
  succeeds. A new trigger while retries run cancels the pending retry and starts a fresh attempt with a full set of
  3 retries; `pause()` and `dispose()` cancel pending retries.
- **Rationale**: US1 scenario 6 and the hidden-app edge case, without a second live stream. Short outages are
  bridged by the retries; after them, a stale open would show a wrong number, which is worse than "—".
- **Alternatives considered**: kline_1d stream (Decision 1); checking the date on every price update (the change would
  depend on the clock in the build method).

## Decision 4: Change computation and format

- **Decision**: a pure `dayChangePercent(double? price, DayOpen? open)` next to `DayOpen` in `lib/models/day_open.dart`
  (not in `lib/indicators/`, whose functions map candle lists to `List<double?>`) returns `double?` (`null` when either is missing or the open is ≤ 0). `formatPercent(double)` in `lib/util/format.dart` rounds
  to two decimals and returns `+2.35%`, `-1.20%` or `0.00%` (a value that rounds to zero is `0.00%`, never `-0.00%`).
  The sign used for the color is the sign of the rounded value, so the color never disagrees with the text.
- **Colors**: `CandleChartPainter.bull` (rising) and `.bear` (falling) as in the chart (FR-002), the theme's
  `onSurfaceVariant` for zero.
- **Rationale**: pure and unit-testable (Constitution II); the same rounding for text and color.

## Decision 5: Lists, groups and identity (Q3 = separate lists)

- **Decision**: `AppState.watchlist` stays the list of all symbols in its manual order (the "All" list; the stored key
  `watchlist` is unchanged, so SC-006 holds without migration). Groups are `WatchGroup { id, name, symbols }` in a list
  in creation order. A group's `id` is generated (`g1`, `g2`, … one above the highest existing number) and never
  reused while the group exists; names can change. A list is addressed by `ListId`: `ListId.all` or `ListId.group(id)`.
- **Rationale**: renaming must not lose the sort and the "shown list" that refer to the group; the existing watchlist
  key stays readable by earlier versions (a downgrade keeps working, as in 007).
- **Alternatives considered**: use the name as identity (rename would orphan the stored sort); one JSON document for
  the watchlist and the groups (rewrites a key that earlier versions read).

## Decision 6: Sorting as a lasting mode (Q2)

- **Decision**: `ListSort` = `manual` or (`key` ∈ {name, price, change}, `direction` ∈ {ascending, descending}), stored
  per list. The shown order is computed by a pure `sortSymbols(List<String> manual, ListSort sort, prices, changes)`
  in `lib/models/list_sort.dart`: stable (ties keep the manual order), missing values last in both directions, names
  compared case-insensitively. The manual order is never rewritten by a sort (FR-005). Moving is offered only in the
  manual order (FR-004).
- **Rationale**: a pure function covers every rule of FR-005/FR-007 in unit tests; the widget only shows its result.
- **Alternatives considered**: sorting inside `PriceFeed` (mixes live data with presentation order); storing the
  sorted order (would overwrite the manual order, rejected by Q2).

## Decision 7: Rows must not jump under a finger (FR-008)

- **Decision**: the watchlist screen keeps the last shown order while a pointer is down on the list
  (`Listener.onPointerDown` / `onPointerUp` / `onPointerCancel`) or a scroll is in progress
  (`ScrollStartNotification` / `ScrollEndNotification`); prices and changes still update in their rows. When the last
  pointer goes up and no scroll runs, the list is re-sorted once. Symbols added or removed meanwhile are applied
  immediately (an added symbol goes to the end of the held order until the release).
- **Rationale**: matches FR-008 and the edge case; testable with `tester.startGesture()` in a widget test.
- **Alternatives considered**: throttling re-sorts to every few seconds (rows still jump, just less often).

## Decision 8: Manual reordering gesture

- **Decision**: `ReorderableListView.builder` (exported by `material_ui`, no new package) in the manual order; it gives
  drag by long press on touch and a drag handle on Web. Each row also gets a menu (`Key('row-menu-<SYMBOL>')`) with
  "Move up", "Move down", "Groups…" and is kept next to the existing remove button (`ValueKey('remove-<SYMBOL>')`,
  unchanged so existing tests keep their meaning). While a sort is chosen, the list is a plain `ListView` and the move
  items are disabled.
- **Rationale**: the spec assumes drag plus buttons; buttons make the order testable without drag gestures.

## Decision 9: Switching lists and managing groups (UI)

- **Decision**: a horizontal row of `ChoiceChip`s under the app bar: "All" (`Key('list-all')`), each group
  (`Key('list-<id>')`) and a "New group" chip (`Key('new-group')`). The app bar menu gains "Rename group" and "Delete
  group" (enabled while a group is shown) and the sort button `Key('sort-button')` opens a menu with the seven choices
  (`Key('sort-manual')`, `Key('sort-name-asc')`, …). "Groups…" in a row menu opens a dialog with one checkbox per group
  (`Key('group-check-<id>')`). Name dialogs validate with a pure `validateGroupName()` and show the error from
  `AppStrings`.
- **Rationale**: one tap to switch (SC-005); every action reachable without drag; keys for widget tests.
- **Alternatives considered**: a drawer listing the lists (two taps to switch); tabs (`TabBar` needs a controller in
  step with a changing number of groups).

## Decision 10: Group name rules (FR-009)

- **Decision**: `validateGroupName(String name, Iterable<String> taken)` → `GroupNameError?` (`empty`, `tooLong`,
  `duplicate`), pure, in `lib/models/watch_group.dart`. `name` is trimmed; comparison ignores letter case; more than
  `WatchGroup.maxNameLength` (40) characters is `tooLong`, so the limit holds for every caller, not only the dialog. `AppState` passes as
  `taken` the other groups' names plus the name of "All" in every language
  (`AppStrings.forLanguage(language).listAll` for each `AppLanguage`), so "All" / its Chinese name are reserved.
  The name dialog's text field also sets `maxLength: 40`, so the error is normally not reached by typing.
- **Rationale**: the rule is testable without widgets; the reserved names come from the strings layer, so a new
  language reserves its name automatically.

## Decision 11: Persistence and fallback (FR-006, FR-011, FR-015)

- **Decision**: three new keys, each versioned JSON and read independently:
  - `groups`: `{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":["BTCUSDT"]}]}`;
  - `listSorts`: `{"v":1,"sorts":{"all":"change-desc","g1":"manual"}}`;
  - `shownList`: `"all"` or `"g1"` (plain string).
  An unreadable `groups` value gives no groups; an unreadable `listSorts` gives manual everywhere; a `shownList` that
  names no existing list gives "All". The store skips groups with an invalid id or name and keeps the first of
  groups sharing an id or name; `AppState` drops group symbols not in the watchlist and duplicates (data-model
  "Loading").
  `watchlist` keeps its format and meaning (the manual order of "All").
- **Rationale**: one bad key never affects the others or the watchlist (FR-015, SC-006); same pattern as 007.

## Decision 12: Adding and removing in a group (FR-013, FR-017)

- **Decision**: `AppState.addSymbol(symbol, {String? groupId})`: adds to the watchlist when new (appended, as today)
  and, with a group, appends to that group; returns `false` only when the symbol is already in the target list.
  `removeSymbol(symbol)` removes from the watchlist and every group; `removeFromGroup(groupId, symbol)` removes from
  one group. The remove button calls the one that matches the shown list.
- **Rationale**: FR-013 and FR-017 map to one mutator each, with the AppState mutator rules (validate, notify, save).
