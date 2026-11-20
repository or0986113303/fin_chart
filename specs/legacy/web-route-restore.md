# Restoring the Chart Page after a Web Reload (URL routing)

- Date: 2026-11-19
- Branch: `fix/web-reload-blank-chart`
- Status: Implemented

## Background and Goals

**Problem**: on the web build, reloading the browser (F5) on the chart page shows no chart, only the
watchlist.

**Reproduction** (`flutter run -d web-server` in debug mode + headless Chrome driven over CDP):

| Scenario | Result |
| --- | --- |
| Reload on the home page | Watchlist shown correctly |
| Reload after opening the BTCUSDT chart | **Back to the watchlist, the chart is gone**; the URL is `http://localhost:8081/` before and after |
| Reload with saved indicator settings and pane order, then open the chart | Works, no exception or blank page (rules out settings data breaking startup) |

**Root cause**: `WatchlistScreen._openChart()` opened the chart with
`Navigator.push(MaterialPageRoute(...))`. Such an anonymous route does not change the URL. A browser
reload restarts the whole Flutter program, which only sees the URL `/` at startup and therefore only
builds the home page; the chart page's information (symbol, interval) was not stored anywhere.
Flutter Web does not support state restoration across reloads (`RestorationManager` only works on
Android / iOS).

**Goal**: after a reload, return to the chart of the same symbol and interval; the browser's back
button and sharing a URL work as well.

## Requirements and Constraints

- The chart page URL contains the symbol and interval; reloading or typing the URL opens that chart.
- After a reload the page stack has the home page underneath, so the in-app back button and the
  browser back button both return to the watchlist.
- Switching the interval updates the URL (replacing the current history entry instead of adding one,
  so going back does not take many presses).
- Invalid URL content (unknown interval, symbol with non-alphanumeric characters): the interval falls
  back to `1d`; an invalid symbol returns to the home page.
- No new dependencies; Android behavior unchanged.
- `flutter run -d web-server` has no server-side URL rewriting, so the default hash URLs
  (`/#/chart/BTCUSDT`) are kept instead of the path URL strategy (which needs the server to route every
  path back to `index.html` in production).

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A. Named routes + URL parsing | `MaterialApp.onGenerateRoute` parses `/chart/<SYMBOL>?interval=<iv>`; `pushNamed` opens the chart | The URL is the state: reload, back and shared URLs all work; built into Flutter, no package | Needs route parsing and an initial route stack |
| B. Save "the last opened chart" | Write the symbol / interval to `SharedPreferences` when opening a chart and open it at startup if present | Small; reopening the Android app also returns to the chart | URL unchanged, back does not work; must be cleared when the chart closes, or every app start jumps into a chart; several tabs overwrite each other |
| C. `Router` API / `go_router` | Declarative routing | Complete, deep links | Changes the whole navigation architecture; `go_router` is a new package |
| D. State restoration `RestorationManager` | `restorationScopeId` + `restorablePush` | The standard restoration mechanism | Not supported on Flutter Web, so it cannot solve this problem |

**Choice: A**: it maps directly to "the URL is the screen state", adds no package, and keeps the
changes in `FinChartApp`, `WatchlistScreen` and `ChartScreen`. B's side effect (the app jumps into a
chart on start) is not what users expect; C is too heavy for an app with two page levels.

## Design

### Route format

| URL (after the hash) | Screen | Stack |
| --- | --- | --- |
| `/` | Watchlist | `[home]` |
| `/chart/BTCUSDT` | BTCUSDT chart, interval `1d` | `[home, chart]` |
| `/chart/BTCUSDT?interval=4h` | BTCUSDT chart, interval `4h` | `[home, chart]` |
| `/chart/btcusdt?interval=9x` | Symbol upper-cased, interval falls back to `1d` | `[home, chart]` |
| `/chart/BTC%2FUSDT`, `/foo`, etc. | Watchlist | `[home]` |

Symbols only accept `[A-Z0-9]{1,20}` (after upper-casing). Intervals only accept `15m/1h/4h/1d/1w`;
the list is defined once in the routing file and shared with `ChartScreen`.

### Component diagram

```mermaid
flowchart TB
  subgraph entry["entry point"]
    app["FinChartApp<br/>onGenerateRoute / onGenerateInitialRoutes"]:::changed
  end
  subgraph routing["routing"]
    routes["app_routes.dart<br/>AppRoute.parse() / location"]:::new
  end
  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>pushNamed(ChartRoute)"]:::changed
    chart["ChartScreen<br/>+initialInterval<br/>updates URL on interval switch"]:::changed
  end
  engine[("browser address bar<br/>(hash URL)")]

  engine -- "defaultRouteName at startup" --> app
  app --> routes
  watch --> routes
  chart --> routes
  app --> watch
  app --> chart
  watch -- "pushNamed: Navigator reports the new URL" --> engine
  chart -- "routeInformationUpdated(replace)" --> engine

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow: restoring after a reload

```mermaid
sequenceDiagram
  actor U as User
  participant B as Browser
  participant App as FinChartApp
  participant R as AppRoute
  participant N as Navigator
  participant C as ChartScreen

  U->>B: press F5 on /#/chart/BTCUSDT?interval=4h
  B->>App: restart, defaultRouteName = "/chart/BTCUSDT?interval=4h"
  App->>R: AppRoute.parse(name)
  R-->>App: ChartRoute(BTCUSDT, 4h)
  App->>N: onGenerateInitialRoutes → [home, chart]
  N->>C: ChartScreen(symbol: BTCUSDT, initialInterval: 4h)
  C->>C: _load() fetches 4h candles
  U->>C: press back
  C->>N: pop → back to the watchlist
```

### Flow: opening a chart and switching the interval

```mermaid
flowchart TD
  A["Tap a watchlist symbol"] --> B["pushNamed(ChartRoute(symbol).location)"]
  B --> C["onGenerateRoute → AppRoute.parse()"]
  C --> D{"ChartRoute?"}
  D -- yes --> E["MaterialPageRoute(settings.name = URL) → ChartScreen"]
  D -- no --> F["Home page"]
  E --> G["Navigator reports /chart/SYMBOL to the browser"]
  G --> H["User switches the interval"]
  H --> I["_interval = new interval, _load()"]
  I --> J["SystemNavigator.routeInformationUpdated(<br/>/chart/SYMBOL?interval=new, replace: true)"]
```

### Class diagram

```mermaid
classDiagram
  class AppRoute {
    <<sealed>>
    +location String
    +parse(name)$ AppRoute
  }
  class HomeRoute {
  }
  class ChartRoute {
    +String symbol
    +String interval
    +List~String~ intervals$
    +String defaultInterval$
  }
  class FinChartApp {
    +AppState state
    +MarketRepository repository
    -_buildRoute(route, settings) Route
  }
  class WatchlistScreen {
    -_openChart(symbol)
  }
  class ChartScreen {
    +String symbol
    +String initialInterval
    -_setInterval(interval)
  }

  AppRoute <|-- HomeRoute
  AppRoute <|-- ChartRoute
  FinChartApp ..> AppRoute : parse()
  FinChartApp ..> WatchlistScreen : creates
  FinChartApp ..> ChartScreen : creates
  WatchlistScreen ..> ChartRoute : location
  ChartScreen ..> ChartRoute : intervals / location
```

`AppRoute` lives in the new file `lib/routing/app_routes.dart` and only depends on the Dart core
(`Uri`), so it can be unit-tested directly.

## Impact on Existing Code

- `FinChartApp`: `home:` replaced by `onGenerateRoute` and `onGenerateInitialRoutes` (both build pages
  from `AppRoute`).
- `WatchlistScreen._openChart()`: uses `pushNamed`; the search page for adding symbols keeps an
  anonymous route (a temporary picker that needs no URL).
- `ChartScreen`: new `initialInterval` (default `1d`); `intervals` uses `ChartRoute.intervals`; the URL
  is updated when the interval changes.
- Android: there is no address bar, so `routeInformationUpdated` has no effect; named routes behave as before.
- Existing tests open the chart with `find.text('BTCUSDT')` and are not affected.
- The component diagram, the "opening a chart" flow and the screen class diagram in `architecture.md`
  are updated accordingly.

## Test Plan

- `test/routing/app_routes_test.dart`:
  - `/`, empty string, unknown paths → `HomeRoute`
  - `/chart/BTCUSDT` → interval `1d`; `?interval=4h` → `4h`; unknown interval → `1d`; lower case upper-cased
  - Invalid symbols (containing `/`, symbols, too long, blank) → `HomeRoute`
  - `location` and `parse` are inverses
- `test/widget/app_flow_test.dart`:
  - Start with `defaultRouteNameTestValue = '/chart/ETHUSDT?interval=4h'` → the ETHUSDT chart is shown
    directly with `4h` selected; back returns to the watchlist
  - After tapping a symbol, the current `Navigator` route name is `/chart/BTCUSDT`
  - Switching the interval sends `routeInformationUpdated` (captured on `SystemChannels.navigation`)
    with `replace: true`
- Manual verification: rerun the reproduction with headless Chrome; after a reload the same chart is shown.

## Open Items

- Whether to switch to the path URL strategy (no `#`): needs server configuration in production;
  decide when deploying.
- Watchlist prices are fetched again when returning to the home page after a reload on the chart page
  (same as the current behavior).

## Decision Log

- 2026-11-19: implemented after the user confirmed option A.
- `ChartRoute.location` always includes `?interval=` (even the default `1d`), so the URL format is fixed
  and `parse(location)` always returns the same route.
- No `onUnknownRoute`: `onGenerateRoute` returns a page for every name (the home page when parsing
  fails), so unknown routes cannot occur.
- `SystemNavigator.routeInformationUpdated` is called on interval switches on every platform, not only
  Web: Flutter's `Navigator` reports routes the same way on all platforms (`WidgetsApp` sets
  `reportsRouteUpdateToEngine: true`), so the behavior is consistent.
- Verification: headless Chrome reloads on `/#/chart/BTCUSDT?interval=1d` and after switching to 4h
  both restore the same chart; back returns to the watchlist at `/`.
- **Follow-up: still a blank page after a reload in VS Code debug mode (second cause)**
  - When the user ran the app with VS Code F5, a reload showed a white page with only the loading bar at
    the top, although the URL was already the new `/#/chart/BTCUSDT?interval=4h`.
  - Cause: the VS Code debug configuration actually runs
    `flutter run --machine --start-paused -d web-server ...`. `--start-paused` stops the app before
    `main()` until the debugger resumes it; the debugger resumes the first load, but the new instance
    created by a browser reload is never resumed, so `main()` never runs. The earlier verification used
    `flutter run` without `--start-paused` and therefore did not reproduce it.
  - Verification: starting with `--start-paused` and opening the chart URL → blank, no
    `Starting application` log, and the VM Service reports the isolate as `PauseStart`; after sending
    `resume` through the VM Service, the app starts at once and shows the BTCUSDT 4h chart correctly
    (the routing fix itself works).
  - Resolution (the user chose option A): `dev_config/vscode/launch.json` gains a default
    "Web (no debugging, reload-safe)" configuration (`noDebug: true`, no `--start-paused`); the debug
    configuration was renamed to state its limitation, and hot restart is used while debugging.
    `CLAUDE.md` documents how to use them. Also considered: only changing habits (easy to forget) and
    `-d chrome` (needs Chrome installed or configured in WSL, and does not guarantee that a reload no
    longer pauses).
- 2026-11-20: moved from `docs/design/` to `specs/legacy/` and translated to English (`001-spec-kit-integration`).
