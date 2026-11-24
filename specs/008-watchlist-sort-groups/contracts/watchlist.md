# Contract: Watchlist Change, Sorting and Groups

Feature: [../spec.md](../spec.md) · Data model: [../data-model.md](../data-model.md) · Decisions: [../research.md](../research.md)

The interfaces between the parts of the app that this feature adds or changes. Tests are written against them.

## MarketRepository (`lib/data/market_repository.dart`)

```dart
/// The open of the current UTC day of each of [symbols]; symbols the source has no data for are left out.
Future<Map<String, DayOpen>> fetchDayOpens(Set<String> symbols);
```

- Throws `MarketDataException` only when no symbol could be fetched because of a network error or a status error of
  the single-symbol retry for every symbol. An empty set returns `{}` without a request.
- `FakeRepository`: day opens derived from its fake prices (configurable `dayOpens` map, `dayOpensError`, a gate and
  a call log entry `fetchDayOpens`), so tests control them.

## BinanceRepository (`lib/data/binance_repository.dart`)

- `GET {baseUrl}/api/v3/ticker/tradingDay?symbols=<JSON array>&type=MINI`, at most 100 symbols per request (D1).
- A chunk answered with a status error is retried one `symbol=` request per symbol; symbols that still fail are left
  out (D2).
- `parseDayOpens(String body)` → `Map<String, DayOpen>` (top-level, testable): accepts a JSON array of objects or one
  object; skips entries without a string `symbol`, a numeric-string `openPrice` > 0 or an integer `openTime`;
  symbols upper case; `start = DateTime.fromMillisecondsSinceEpoch(openTime, isUtc: true)`.

## PriceFeed (`lib/state/price_feed.dart`)

| Member | Contract |
| --- | --- |
| `PriceFeed({required MarketRepository repository, DateTime Function()? now})` | `now` defaults to `DateTime.now` (used in UTC) |
| `Map<String, DayOpen> get dayOpens` | last fetched day opens of the current symbols |
| `Map<String, double> get changes` | per symbol with a price and a day open; day opens not for today (`isFor(now())`) are dropped only after the retries gave up |
| fetch order | `refresh()`, `resume()` and `LiveResumed` fetch prices, then day opens for the current symbols, also when the price fetch failed; `setSymbols()` with new symbols fetches the day opens of the new set |
| midnight | after a successful day-open fetch and after the retries gave up, one timer to the next 00:00 UTC + 1 s fetches day opens again; `pause()` and `dispose()` cancel it |
| errors | a day-open failure keeps the previous day opens, does not set `error`, and is retried after 2, 4 and 8 s; after the third failed retry, day opens not for today are dropped; a new trigger restarts with 3 retries; `pause()` / `dispose()` cancel pending retries |

## AppState (`lib/state/app_state.dart`)

### Reading

| Member | Returns |
| --- | --- |
| `List<String> get watchlist` | unchanged |
| `List<WatchGroup> get groups` | unmodifiable, creation order |
| `ListId get shownList` | the list shown on the watchlist page |
| `List<String> symbolsOf(ListId list)` | manual order of the list; empty for an unknown group |
| `ListSort sortOf(ListId list)` | the list's sort, `ListSort.manual` when none |

### Mutators

```dart
Future<bool> addSymbol(String symbol, {String? groupId});
Future<void> removeSymbol(String symbol);
Future<bool> removeFromGroup(String groupId, String symbol);
Future<bool> moveSymbol(ListId list, String symbol, int toIndex);
Future<bool> setSort(ListId list, ListSort sort);
Future<({GroupNameError? error, String? id})> createGroup(String name);
Future<GroupNameError?> renameGroup(String id, String name);
Future<bool> deleteGroup(String id);
Future<bool> setGroupMembership(String symbol, String groupId, bool member);
Future<bool> showList(ListId list);
```

Rules:

1. **Invalid input** returns `false` (or the error) and changes nothing: unknown group, symbol not in the watchlist
   (for membership), `moveSymbol` on a sorted list or with `toIndex` outside `0..length-1`, a name rejected by
   `validateGroupName` with `taken` = other groups' names + `AppStrings.forLanguage(l).listAll` for every
   `AppLanguage`.
2. **Unchanged input** returns `true` (or `null` error) without a notification or a write.
3. **Valid change**: update → `notifyListeners()` → write the keys listed in data-model "Mutators".
4. `removeSymbol` keeps its signature (`Future<void>`); with an unknown symbol it does nothing.

## Pure functions

| Function | File | Contract |
| --- | --- | --- |
| `dayChangePercent(double? price, DayOpen? open)` | `lib/models/day_open.dart` | data-model "DayOpen" |
| `formatPercent(double value)` | `lib/util/format.dart` | two decimals, `+` for positive, `-` for negative, `0.00%` when it rounds to zero |
| `percentSign(double value)` | `lib/util/format.dart` | `1`, `-1` or `0` of the value rounded to two decimals (for the color) |
| `sortSymbols(manual, sort, prices, changes)` | `lib/models/list_sort.dart` | data-model "ListSort" |
| `validateGroupName(name, taken)` | `lib/models/watch_group.dart` | data-model "WatchGroup" |

## WatchlistScreen (`lib/screens/watchlist_screen.dart`)

- **List chips** (horizontal, under the app bar): `Key('list-all')`, `Key('list-<id>')` per group in creation order,
  `Key('new-group')`. Tapping a list chip calls `showList`.
- **Rows**: symbol, price, and the change as a `Text` with `Key('change-<SYMBOL>')`: `formatPercent()` in
  `CandleChartPainter.bull` / `.bear` / `onSurfaceVariant` by `percentSign()`, "—" without a change.
  `ValueKey('remove-<SYMBOL>')` unchanged; it calls `removeSymbol` on "All" and `removeFromGroup` on a group.
  `Key('row-menu-<SYMBOL>')` opens a menu: `Key('move-up')`, `Key('move-down')` (disabled while sorted or at the end),
  `Key('edit-groups')`.
- **Groups dialog** (from `edit-groups`): one `CheckboxListTile` per group, `Key('group-check-<id>')`, calling
  `setGroupMembership` on change; a hint when there are no groups; `Key('groups-done')` closes it (changes apply
  at once).
- **Sort**: `IconButton(key: Key('sort-button'))` opens a menu with `Key('sort-manual')`, `Key('sort-name-asc')`,
  `Key('sort-name-desc')`, `Key('sort-price-asc')`, `Key('sort-price-desc')`, `Key('sort-change-asc')`,
  `Key('sort-change-desc')`, the current one checked; applies to the shown list.
- **App bar menu** (`Key('app-menu')`): `menu-language` as today; `Key('menu-rename-group')` and
  `Key('menu-delete-group')` while a group is shown.
- **App bar menu on "All"**: `menu-rename-group` and `menu-delete-group` are absent (FR-010).
- **Name dialog** (new group, rename): `TextField(key: Key('group-name-field'), maxLength: WatchGroup.maxNameLength)`, `Key('group-name-save')`,
  `Key('group-name-cancel')`; the error of the last save is shown under the field and the dialog stays open.
- **Delete dialog**: `Key('confirm-delete-group')`, `Key('cancel-delete-group')`.
- **Order**: rows in `sortSymbols(symbolsOf(shown), sortOf(shown), feed.prices, feed.changes)`; manual order uses
  `ReorderableListView` (`onReorder` → `moveSymbol`); while a pointer is down on the list or a scroll runs, the
  previous order is kept and re-sorted once when it ends (D7).
- **Add**: the add button passes `groupId` of the shown group; a refused add shows `symbolAlreadyInWatchlist` on "All"
  and `symbolAlreadyInGroup` on a group.
- **Empty list**: `emptyWatchlistHint` on "All", `emptyGroupHint` on a group.

## AppStrings (`lib/l10n/app_strings.dart`; zh-Hant and en, FR-014)

| Member | Use |
| --- | --- |
| `String get listAll` | the "All" chip; also reserved as a group name |
| `String get newGroup` | chip and dialog title |
| `String get renameGroup` / `deleteGroup` | menu items and dialog titles |
| `String deleteGroupMessage(String name)` | delete confirmation; its symbols stay in "All" |
| `String get groupName` | text field label |
| `String get groupNameEmpty` / `groupNameDuplicate` / `String groupNameTooLong(int max)` | validation errors (`GroupNameError.empty`, `.duplicate`, `.tooLong`) |
| `String get save` | name dialog |
| `String get emptyGroupHint` | empty group |
| `String get groups` / `noGroupsHint` | groups dialog title, hint without groups |
| `String get sort` | sort button tooltip |
| `String get sortManual`, `sortNameAsc`, `sortNameDesc`, `sortPriceAsc`, `sortPriceDesc`, `sortChangeAsc`, `sortChangeDesc` | sort menu |
| `String get rowMenu` | row menu tooltip |
| `String symbolAlreadyInGroup(String symbol, String group)` | adding a symbol already in the shown group; `symbolAlreadyInWatchlist` stays for "All" |

`moveUp` / `moveDown`, `cancel` and `confirm` already exist and are reused.
