# Data Model: Watchlist Change Percentage, Sorting and Groups

Feature: [spec.md](spec.md) · Decisions: [research.md](research.md) (D*n* = Decision *n*)

## DayOpen (new, `lib/models/day_open.dart`)

The open of the current UTC day for one symbol (spec "Change"; FR-001, D1).

| Field | Type | Meaning | Validation |
| --- | --- | --- | --- |
| `open` | `double` | open price of the UTC day | finite, > 0 (otherwise the entry is skipped when parsed) |
| `start` | `DateTime` (UTC) | 00:00 UTC of that day | — |

- `isFor(DateTime now)`: whether `start` is the UTC day of `now` (D3).
- `dayChangePercent(double? price, DayOpen? open)` → `double?`: `(price / open.open - 1) * 100`; `null` when `price`
  or `open` is null (D4).

## ListId (new, `lib/models/watch_group.dart`)

Identifies the list shown on the watchlist page.

| Value | Storage form | Meaning |
| --- | --- | --- |
| `ListId.all` | `all` | every symbol of the watchlist, in its manual order |
| `ListId.group(id)` | the group id, e.g. `g1` | one group |

`ListId.parse(String)` returns `ListId.group(s)` for any other non-empty string; existence is checked by `AppState`.

## WatchGroup (new, `lib/models/watch_group.dart`)

| Field | Type | Meaning | Validation |
| --- | --- | --- | --- |
| `id` | `String` | `g<n>`, generated, never reused while the group exists | unique, matches `g[1-9][0-9]*` |
| `name` | `String` | as typed by the owner, trimmed | `validateGroupName()` (D10): not empty, ≤ 40 characters after trimming, unique ignoring case |
| `symbols` | `List<String>` | the group's manual order; every symbol is in the watchlist | no duplicates |

- Immutable, `copyWith`, `==` / `hashCode` over all fields; `static const int maxNameLength = 40`.
- `validateGroupName(String name, Iterable<String> taken)` → `GroupNameError?`: `empty` after trimming, `tooLong` when
  longer than `WatchGroup.maxNameLength` (40) after trimming, `duplicate` when equal to an entry of `taken` ignoring
  case (checked in this order).
- `nextGroupId(Iterable<WatchGroup> groups)`: `g<max+1>`, `g1` for none.

## ListSort (new, `lib/models/list_sort.dart`)

| Field | Type | Meaning |
| --- | --- | --- |
| `key` | `SortKey?` (`name`, `price`, `change`) | `null` = manual order |
| `descending` | `bool` | ignored when `key == null` |

- `ListSort.manual`; storage form `manual`, `name-asc`, `name-desc`, `price-asc`, `price-desc`, `change-asc`,
  `change-desc`; `ListSort.parse()` returns `null` for anything else.
- `sortSymbols(List<String> manual, ListSort sort, Map<String, double> prices, Map<String, double> changes)` →
  `List<String>` (D6): manual → `manual` unchanged; otherwise a stable sort by the key; names compared
  case-insensitively; symbols without a value for `price` / `change` come after all others, in manual order, in both
  directions.

## AppState (changed, `lib/state/app_state.dart`)

| Member | Before | After |
| --- | --- | --- |
| `watchlist` | all symbols | unchanged: all symbols, the manual order of "All" |
| `groups` | — | `List<WatchGroup>` in creation order |
| `shownList` | — | `ListId`, default `ListId.all` |
| sorts | — | `ListSort sortOf(ListId)`; missing → `ListSort.manual` |
| `symbolsOf(ListId)` | — | manual order of that list (`watchlist` for all, the group's `symbols` otherwise) |

### Mutators

All follow the CLAUDE.md "AppState mutators" pattern: invalid → `false`, nothing changes; unchanged → `true`, no
notification or write; changed → update → `notifyListeners()` → write the affected keys.

| Method | Effect | Writes |
| --- | --- | --- |
| `addSymbol(symbol, {groupId})` | appends to the watchlist when new; with `groupId`, appends to that group; `false` when already in the target list or blank | `watchlist`, `groups` |
| `removeSymbol(symbol)` | removes from the watchlist and every group | `watchlist`, `groups` |
| `removeFromGroup(groupId, symbol)` | removes from one group | `groups` |
| `moveSymbol(ListId, symbol, int toIndex)` | moves within the list's manual order; `false` when the list is sorted, the symbol is not in it or the index is out of range | `watchlist` or `groups` |
| `setSort(ListId, ListSort)` | sets the list's sort | `listSorts` |
| `createGroup(name)` | `GroupNameError?` result; adds an empty group with `nextGroupId()`, shows it | `groups`, `shownList` |
| `renameGroup(id, name)` | `GroupNameError?` result | `groups` |
| `deleteGroup(id)` | removes it and its sort; shows "All" when it was shown | `groups`, `listSorts`, `shownList` |
| `setGroupMembership(symbol, groupId, bool member)` | adds (appended) or removes | `groups` |
| `showList(ListId)` | `false` for a group that does not exist | `shownList` |

### Group state transitions

```mermaid
stateDiagram-v2
  [*] --> Shown: createGroup(name) valid (empty group, becomes the shown list)
  Shown --> Hidden: showList(other list)
  Hidden --> Shown: showList(group)
  Shown --> Shown: rename / add / remove / move / setSort
  Hidden --> Hidden: setGroupMembership from a row of another list; removeSymbol from All
  Shown --> [*]: deleteGroup (confirmed) → All shown
  Hidden --> [*]: unreadable groups at the next load
```

### Loading (`AppState.load()`, additions)

1. `watchlist` as today.
2. `groups`: unreadable → none. `SettingsStore.loadGroups()` skips groups with an invalid id, or with a name that
   `validateGroupName()` rejects as `empty` or `tooLong`, and of groups with the same id or the same name (ignoring
   case) keeps the first. `AppState.load()` then keeps in each group only symbols in the watchlist, without
   duplicates.
3. `listSorts`: unreadable → all manual; entries for lists that do not exist are dropped.
4. `shownList`: missing or naming no existing list → `ListId.all`.

## PriceFeed (changed, `lib/state/price_feed.dart`)

| Member | Before | After |
| --- | --- | --- |
| `prices` | fetched ∪ live | unchanged |
| `dayOpens` | — | `Map<String, DayOpen>` for the watchlist symbols, fetched with `fetchDayOpens()` after every price fetch |
| `changes` | — | `Map<String, double>`: `dayChangePercent(prices[s], dayOpens[s])` for every symbol with both |
| midnight timer | — | after each successful day-open fetch and after the retries gave up, a timer to the next 00:00 UTC + 1 s fetches the day opens again (D3); cancelled by `pause()` / `dispose()` |
| retries | — | a failed day-open fetch is retried after 2, 4 and 8 s; a new trigger restarts the attempt with 3 retries; cancelled by `pause()` / `dispose()` |

Day-open fetch states:

```mermaid
stateDiagram-v2
  [*] --> Fetching: price fetch finished (success or failure), setSymbols()
  Fetching --> Ready: success (replace day opens, arm midnight timer)
  Fetching --> Retrying: failure (previous day opens kept)
  Retrying --> Fetching: after 2 s, 4 s, 8 s (retry 1, 2, 3)
  Retrying --> GivenUp: retry 3 failed (arm midnight timer)
  GivenUp --> Fetching: midnight timer, refresh, resume, reconnect catch-up
  Ready --> Fetching: midnight timer, refresh, resume, reconnect catch-up
  note right of GivenUp: day opens not for today are dropped, so their changes show "—"
```

A failed day-open fetch sets no visible error (the price banner is only for prices).

## Stored data (SharedPreferences)

| Key | Type | Content | Written by |
| --- | --- | --- | --- |
| `watchlist` | `List<String>` | unchanged: all symbols in the manual order of "All" | `addSymbol`, `removeSymbol`, `moveSymbol(all)` |
| `groups` | JSON string, `"v": 1` | `{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":["BTCUSDT","ETHUSDT"]}]}` | group mutators, `addSymbol` with a group, `removeSymbol` |
| `listSorts` | JSON string, `"v": 1` | `{"v":1,"sorts":{"all":"change-desc","g1":"name-asc"}}`; lists in manual order may be absent | `setSort`, `deleteGroup` |
| `shownList` | `String` | `all` or a group id | `showList`, `createGroup`, `deleteGroup` |

Earlier versions ignore the three new keys; their `watchlist` is read unchanged (SC-006).
