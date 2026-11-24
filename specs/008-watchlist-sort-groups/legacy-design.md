# Watchlist Change Percentage, Sorting and Groups (legacy design format)

- Date: 2026-11-24
- Branch: `008-watchlist-sort-groups`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

The watchlist shows only the symbol and its last price. To see which markets move, the owner opens chart after chart.
TradingView's mobile watchlist shows the daily change in percent and colour, lets the user order the list or sort it
by a column, and keeps several named lists. This feature brings the same three things:

1. the change since the start of the UTC day next to every price, live;
2. a manual order plus a lasting sort by name, price or change;
3. named groups shown one at a time, a symbol possibly in several of them, next to an "All" list that always holds
   every followed symbol.

## Requirements and Constraints

- Functional (from the spec, with the owner's answers of 2026-11-24):
  - change = price against the open of the current UTC day, `+2.35%` / `-1.20%` / `0.00%`, coloured like the
    candles, "—" when unknown, updated with every price, new reference after 00:00 UTC;
  - drag or buttons to reorder; sort by name / price / change up or down as a mode that keeps the list sorted and
    leaves the manual order alone; ties keep the manual order; missing values last;
  - no row may move while the owner touches or scrolls the list;
  - groups: create, rename, delete (confirmed), add and remove symbols; one list visible at a time; each list has its
    own order and sort; the list last shown is remembered;
  - removing from "All" removes everywhere, removing in a group only from that group; adding in a group also adds to
    "All";
  - everything kept across restarts and reloads; corrupt data never loses the watchlist.
- Non-functional: up to about 50 symbols without visible delay; no extra delay for the first price on screen.
- Constraints:
  - public Binance data only; miniTicker (005) gives only a rolling 24 h open, so the UTC day open needs another
    source: daily candles (REST or stream) or the trading-day ticker;
  - screens never call HTTP directly (`MarketRepository`);
  - no state package; pure logic in testable functions; texts through `AppStrings`.

## Options

Where the watchlist state lives:

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Extend `AppState` with groups, sorts and the shown list | one object to pass and persist, as today | `AppState` already holds watchlist, language, setups and views (007); it keeps growing |
| B | New `WatchlistState` (`ChangeNotifier`) owning the watchlist, groups, sorts and shown list; `AppState` keeps language, setups and views | each class stays small; watchlist rules testable on their own | one more object to create in `main.dart` and pass to `FinChartApp` and `WatchlistScreen`; `ChartScreen` does not need it |

Where the day open comes from:

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| C | One 1d candle per symbol with the existing `fetchCandles(symbol, '1d', limit: 1)` | no new repository method; reuses `parseKlines()` | one request per symbol on every load and at midnight |
| D | New repository method for the day opens of many symbols in one request | one request for the whole list | a new endpoint and parser |
| E | Switch the live price stream to `<symbol>@kline_1d` | price and day open in one live message; midnight handled by the stream | changes the 005 stream; slower updates; the miniTicker parser becomes unused |

**Choice**: Option B with Option D. The watchlist rules (two kinds of removal, add-to-group, per-list order and
sort) are a self-contained piece of state that the chart page never reads, so they get their own class rather than
another section of `AppState`. A single request for all day opens keeps the start as fast as today; option E is
attractive for the midnight rollover but changes a working stream, so a timer refetch handles midnight instead.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph entry["entry"]
    M["main()"]:::changed
    APP["FinChartApp"]:::changed
  end
  subgraph screens
    WS["WatchlistScreen<br/>list chips, sort menu, rows with change"]:::changed
    CS["ChartScreen"]
  end
  subgraph state
    WLS["WatchlistState<br/>watchlist, groups, sorts, shown list"]:::new
    AS["AppState<br/>language, setups, views"]:::changed
    PF["PriceFeed<br/>prices + day opens + changes, midnight refetch"]:::changed
  end
  subgraph models
    G["WatchGroup"]:::new
    SO["SortMode / sortedSymbols()"]:::new
    DO["DayOpen / changePercent()"]:::new
  end
  subgraph data
    R["MarketRepository<br/>+ fetchDayOpens()"]:::changed
    B["BinanceRepository<br/>ticker/tradingDay"]:::changed
    SS["SettingsStore<br/>+ groups / sorts / shown list"]:::changed
  end
  M -.-> WLS
  M -.-> AS
  M --> APP
  APP --> WS
  APP --> CS
  WS --> WLS
  WS --> PF
  WS --> AS
  WLS --> SS
  WLS --> G
  WS --> SO
  PF --> R
  PF --> DO
  B -. implements .-> R
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

`WatchlistScreen` still reads `AppState` for the language menu.

### Flow diagram

Rows shown, live updates and the hold during a touch:

```mermaid
flowchart TD
  A["WatchlistScreen.build"] --> B["list = WatchlistState.shown<br/>(All or a group)"]
  B --> C["manual = its own order"]
  C --> D{"sort mode of the list?"}
  D -- manual --> E["rows = manual<br/>ReorderableListView, drag enabled"]
  D -- "name / price / change" --> F["rows = sortedSymbols(manual, mode, prices, changes)<br/>stable, missing values last"]
  F --> H{"finger down or scrolling?"}
  H -- yes --> I["keep the previous row order<br/>update values in place"]
  H -- no --> J["show the new order"]
  I --> K["finger up / scroll end"] --> J
  L["miniTicker price"] --> M["PriceFeed: price, change = changePercent(price, dayOpen)"]
  M --> A
  N["00:00 UTC timer, resume, refresh"] --> O["fetchDayOpens(all symbols)"]
  O --> M
```

Removing and adding:

```mermaid
flowchart TD
  R0["Remove button on a row"] --> R1{"shown list?"}
  R1 -- All --> R2["remove from the watchlist and every group"]
  R1 -- group --> R3["remove from that group only"]
  A0["Add button, symbol chosen"] --> A1{"shown list?"}
  A1 -- All --> A2{"already in All?"}
  A2 -- yes --> A3["message, nothing changes"]
  A2 -- no --> A4["append to All"]
  A1 -- group --> A5{"already in the group?"}
  A5 -- yes --> A3
  A5 -- no --> A6["append to All if new, and to the group"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ChangeNotifier
  class WatchlistState {
    -SettingsStore _store
    +List~String~ all
    +List~WatchGroup~ groups
    +String shown
    +load() Future
    +symbolsOf(listKey) List~String~
    +modeOf(listKey) SortMode
    +add(symbol) Future~bool~
    +remove(symbol) Future
    +reorder(listKey, from, to) Future~bool~
    +setMode(listKey, mode) Future
    +createGroup(name) Future~NameProblem~
    +renameGroup(id, name) Future~NameProblem~
    +deleteGroup(id) Future
    +toggleMember(id, symbol) Future
    +show(listKey) Future
  }
  class WatchGroup {
    +String id
    +String name
    +List~String~ symbols
  }
  class SortMode {
    +SortColumn column
    +bool descending
  }
  class SortColumn {
    <<enumeration>>
    none
    name
    price
    change
  }
  class DayOpen {
    +double price
    +DateTime day
  }
  class PriceFeed {
    +Map prices
    +Map dayOpens
    +Map changes
    -Timer _midnight
  }
  class MarketRepository {
    <<abstract>>
    +fetchDayOpens(symbols) Future~Map~
  }
  ChangeNotifier <|-- WatchlistState
  ChangeNotifier <|-- PriceFeed
  WatchlistState *-- WatchGroup
  WatchlistState --> SortMode : one per list
  SortMode --> SortColumn
  WatchlistState --> SettingsStore
  PriceFeed --> MarketRepository
  PriceFeed *-- DayOpen
  WatchlistScreen --> WatchlistState
  WatchlistScreen --> PriceFeed
  WatchlistScreen ..> SortMode : sortedSymbols()
```

`listKey` is `"all"` or a group id. `NameProblem` is `null` (accepted), `empty` or `taken`.

### Data and persistence

| Key | Format | Default / corrupt data |
| --- | --- | --- |
| `watchlist` | string list, unchanged (the order of "All") | as today |
| `watchGroups` | `{"version":1,"groups":[{"id":"g1","name":"Majors","symbols":["BTCUSDT"]}]}` | none; symbols not in "All" dropped |
| `watchSorts` | `{"version":1,"all":"change:desc","g1":"name:asc"}` | manual for every list |
| `watchShown` | `"all"` or a group id | `"all"`, also when the group no longer exists |

Group ids are `g` + a counter, so a rename keeps its sort and the shown list. Every key is read on its own; a bad
value only resets its own part.

## Impact on Existing Code

- `lib/main.dart`, `lib/app.dart`: create `WatchlistState`, load it next to `AppState`, pass it to `WatchlistScreen`.
- `lib/state/app_state.dart`: `watchlist`, `addSymbol`, `removeSymbol` move to `WatchlistState`; existing tests of
  those move with them.
- `lib/state/price_feed.dart`: day opens, changes, midnight timer.
- `lib/data/market_repository.dart`, `binance_repository.dart`: `fetchDayOpens()`; `test/support/fake_repository.dart`
  implements it.
- `lib/data/settings_store.dart`: three new keys.
- `lib/screens/watchlist_screen.dart`: chips, sort menu, row menu, dialogs, change column, hold during touch.
- `lib/util/format.dart`: percent format.
- `lib/l10n/*`: new texts in both languages.
- New models: `watch_group.dart`, `sort_mode.dart`, `day_open.dart`.
- Stored data: the existing `watchlist` key is read unchanged, so an update keeps the list and its order.

## Test Plan

- Unit tests: `changePercent` (up, down, zero, rounding to `0.00%`, open of 0); `sortedSymbols` (each column and
  direction, ties, missing values); group name rules; percent format.
- State / persistence: `WatchlistState` add / remove in "All" and in a group, reorder, sort per list, create / rename /
  delete, shown list, reload from preferences, each corrupt key; `PriceFeed` day opens, changes, midnight timer with a
  fake clock, pause cancels the timer.
- Widget flows: change visible and live; sort and back to manual; rows held during a press; groups created, switched,
  renamed, deleted; English texts.

## Open Items

- Whether a delisted symbol in the watchlist makes the whole day-open request fail at Binance, and what to do then.
- Whether the "All" name may be used for a group.

## Decision Log

- 2026-11-24, implementation (authoritative: the Spec Kit documents):
  - State: Option A was built, not B. `AppState` gained groups, sorts and the shown list; `main.dart`, `app.dart` and the
    existing `addSymbol` / `removeSymbol` tests stayed unchanged (`addSymbol` only gained an optional `groupId`).
  - Day open: Option D as chosen here, with Binance `ticker/tradingDay` (`type=MINI`, at most 100 symbols per request).
  - Open item 1 (delisted symbol): Binance rejects the whole request with a status error; a rejected chunk is asked again
    symbol by symbol and symbols that still fail are left out (their change shows "—").
  - Open item 2 ("All" as a group name): refused in every language (`AppStrings.forLanguage(l).listAll`), together with
    empty, longer than 40 characters and duplicate names ignoring case.
  - Added at design confirmation by the owner, not in this document: a failed day-open fetch is retried after 2, 4 and
    8 s before the change shows "—"; the midnight timer is also armed after the retries gave up.
  - Not foreseen by either format: the row subtitle had to wrap (price and change overflowed a 360 px wide screen once the
    row menu and drag handle were added); the name dialog owns its text controller (disposing it when `showDialog`
    returned broke the closing animation); the groups dialog got a close button `groups-done`.
  - Storage keys as in the Spec Kit documents: `groups`, `listSorts`, `shownList` with `"v": 1`.
