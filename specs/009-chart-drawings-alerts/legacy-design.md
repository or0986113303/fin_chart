# Chart Drawings and Price Alerts (legacy design format)

- Date: 2026-11-24
- Branch: `009-chart-drawings-alerts`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without
> copying from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

The chart can show indicators but the owner cannot mark anything on it, and nothing tells them when a market reaches a
level. TradingView's basic drawing tools (horizontal line, trend line) and its price alerts are the reference. The
owner will be able to:

- put horizontal lines and trend lines on a symbol's chart, move and delete them, and see them on every interval;
- turn any of these lines into an alert that fires once or every time the price crosses it;
- be told in the app, and by a system notification while the app is in the background;
- see and manage all alerts in one list.

## Requirements and Constraints

- Functional:
  - two drawing tools; placing in 1–2 taps; selecting, moving (a horizontal line up / down; a trend line by an end or
    whole) and deleting;
  - drawings per symbol, the same on every interval, kept at their time and price across zoom, scroll, interval
    switch, new candles and restart; the price range is not widened by drawings;
  - one optional alert per line, "once" or "every time" (at most once per minute); a trend line's alert level moves
    along the line and continues after its right end;
  - the side to watch is decided by the price, re-decided when the line moves;
  - delivery: SnackBar-like message in the app on any page; system notification while in the background; nothing
    while closed, but alerts already passed fire at the next start;
  - an alert list for all symbols; a notice when notifications are off; texts in both languages.
- Non-functional: 50 drawings without stutter; alerts within 2 s while in front; Android and Web.
- Constraints:
  - gestures without a tool must not change (pan, pinch / wheel zoom, long-press crosshair, empty area);
  - live prices come from the Binance miniTicker stream; the existing feeds pause while the app is hidden;
  - no server, no account; minimal dependencies; indicators and models stay pure and testable.

## Options

Where drawings and alerts live:

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Add drawings to `AppState` | one object, persisted like everything else | `AppState` already holds watchlist, groups, sorts, setups, views and language |
| B | New `DrawingState` (`ChangeNotifier`) with drawings and their alerts, created in `main.dart` | small, focused class; easy to test | one more object to pass through `FinChartApp` → `ChartScreen` and to the alert watcher |

How alerts are watched:

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| C | Check alerts inside `PriceFeed` and `CandleFeed` | no new stream | both pause when hidden and only know watchlist / open-chart symbols |
| D | A dedicated `AlertWatcher` with its own price stream for the symbols with alerts, never paused | works for any symbol, in the background too | a second WebSocket while the watchlist is open |

How notifications are shown:

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| E | `flutter_local_notifications` | ready-made, handles permission and channels | third-party package with many platform dependencies; a web part is not included |
| F | Own small notifier: browser Notification API on the web, a platform channel on Android | no third-party package | Kotlin code to write and test by hand |

**Choice**: B with D and F. Drawings are a new kind of data used by the chart and by the watcher, and keeping them in
their own state object keeps `AppState` from growing further. D is the only option that meets "in the background" and
"any symbol". F follows the minimal-dependency rule; the web needs its own code anyway.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph entry
    main["main()"]:::changed
    app["FinChartApp"]:::changed
  end
  subgraph screens
    chart["ChartScreen<br/>tool bar, alert switch"]:::changed
    watch["WatchlistScreen<br/>alerts button"]:::changed
    alerts["AlertListScreen"]:::new
  end
  subgraph widgets
    cc["CandleChart<br/>drawing gestures"]:::changed
    painter["CandleChartPainter<br/>draws lines"]:::changed
    mapper["ChartMapper (pure)<br/>price/time ↔ pixels"]:::new
  end
  subgraph state
    ds["DrawingState<br/>drawings + alerts per symbol"]:::new
    watcher["AlertWatcher<br/>own price stream, never paused"]:::new
    appState["AppState"]
  end
  subgraph data
    repo["MarketRepository"]
    store["SettingsStore"]:::changed
    notifier["Notifier<br/>web / Android channel"]:::new
  end
  subgraph models
    drawing["ChartDrawing / AlertSpec (pure)"]:::new
  end
  main -.-> ds
  main -.-> watcher
  app --> alerts
  chart --> cc
  cc --> painter
  cc --> mapper
  painter --> mapper
  chart --> ds
  alerts --> ds
  watch --> alerts
  watcher --> ds
  watcher --> repo
  watcher --> notifier
  ds --> store
  ds --> drawing
  watcher --> drawing
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

Placing and editing on the chart:

```mermaid
flowchart TD
  T["Tap on the price pane"] --> Q{"Tool chosen?"}
  Q -- "horizontal" --> H["Add line at snapped price, put tool away"]
  Q -- "trend, first tap" --> P1["Remember point 1, show preview"]
  Q -- "trend, second tap" --> P2["Add line point1–point2, put tool away"]
  Q -- "none" --> S{"Line within reach?"}
  S -- yes --> SEL["Select it (handles, alert and delete buttons)"]
  S -- no --> CLR["Clear selection"]
  D["Drag starts"] --> DQ{"On the selected line?"}
  DQ -- "on an end" --> ME["Move that end"]
  DQ -- "on the body" --> MB["Move the whole line"]
  DQ -- no --> PAN["Pan the chart (as today)"]
  ME --> SAVE["On release: save, re-decide alert side"]
  MB --> SAVE
```

An alert fires:

```mermaid
flowchart TD
  PR["Live price for symbol S"] --> L["For each active alert on S: level at now"]
  L --> N{"Level defined?<br/>(trend line: after its left end)"}
  N -- no --> X["Skip"]
  N -- yes --> SIDE{"Side known?"}
  SIDE -- no --> DEC["Decide side from price (if not on the line)"]
  SIDE -- yes --> CR{"Price reached level from that side?"}
  CR -- no --> X
  CR -- yes --> REP{"Once or every time?"}
  REP -- once --> TRG["Mark triggered"]
  REP -- "every time" --> COOL{"Fired in the last minute?"}
  COOL -- yes --> X
  COOL -- no --> FLIP["Flip side, remember time"]
  TRG --> DEL{"App in front?"}
  FLIP --> DEL
  DEL -- yes --> SNACK["Message in the app"]
  DEL -- no --> PERM{"Notifications allowed?"}
  PERM -- yes --> NOTE["System notification"]
  PERM -- no --> QUEUE["Show in the app when it is in front again"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ChartDrawing {
    <<sealed>>
    +String id
    +AlertSpec alert
  }
  class HLine {
    +double price
  }
  class TLine {
    +int startMs
    +double startPrice
    +int endMs
    +double endPrice
  }
  class AlertSpec {
    +bool everyTime
    +bool enabled
    +bool triggered
    +int side
    +int lastFiredMs
  }
  class DrawingState {
    +drawings(symbol) List
    +add(symbol, drawing)
    +replace(symbol, drawing)
    +remove(symbol, id)
    +setAlert(symbol, id, spec)
    +allAlerts() List
  }
  class AlertWatcher {
    +start()
    +onPrice(update)
    +foreground bool
  }
  class Notifier {
    <<interface>>
    +isAllowed() Future
    +ask() Future
    +notify(title, text) Future
  }
  class ChartMapper {
    +priceToY(p)
    +yToPrice(y)
    +timeToX(ms)
    +xToTime(x)
  }
  ChartDrawing <|-- HLine
  ChartDrawing <|-- TLine
  ChartDrawing *-- AlertSpec
  DrawingState *-- ChartDrawing
  DrawingState --> SettingsStore
  AlertWatcher --> DrawingState
  AlertWatcher --> MarketRepository
  AlertWatcher --> Notifier
  CandleChart ..> ChartMapper
  CandleChartPainter ..> ChartMapper
  ChartScreen --> DrawingState
  AlertListScreen --> DrawingState
```

### Data and persistence

- Key `chartDrawings.<SYMBOL>`, JSON `{"version":1,"items":[...]}`; each item `{"id":"1","kind":"h","price":...}` or
  `{"id":"2","kind":"t","t1":ms,"p1":...,"t2":ms,"p2":...}` with an optional `"alert":{"everyTime":false,
  "enabled":true,"triggered":false,"side":1,"lastFired":ms}`.
- Missing key: no drawings. Unreadable key: no drawings for that symbol. Unreadable item: skipped.
- Nothing else in storage changes, so an earlier version's data loads unchanged.

## Impact on Existing Code

- `main.dart`: create `DrawingState` (load) and `AlertWatcher`; pass both to `FinChartApp`.
- `app.dart`: pass `DrawingState` to `ChartScreen` and the alert list; a global `ScaffoldMessenger` key for alert
  messages; a lifecycle listener telling the watcher whether the app is in front; route for the alert list.
- `candle_chart.dart`: drawing gestures, line painting; the price range code moves into `ChartMapper`.
- `chart_screen.dart`: tool bar, alert switch for the selected line.
- `watchlist_screen.dart`: button to the alert list.
- `settings_store.dart`: load / save drawings.
- `MainActivity.kt`, `AndroidManifest.xml`: notification channel and permission.
- `pubspec.yaml`: `web` as a direct dependency for the browser Notification API.
- Existing tests: every `FinChartApp(...)` in widget tests needs the new `DrawingState` argument (they create
  `AppState` in `setUp`; they would also create a `DrawingState`).

## Test Plan

- Unit tests: `ChartMapper` round trips (price ↔ y, time ↔ x incl. the empty area), trend line level at a time and
  after its right end, alert side decision and firing (once, every time with the one-minute gap), snapping, JSON round
  trips and corrupt data.
- State / persistence: `DrawingState` add / move / delete / alerts with mock preferences; `AlertWatcher` with fake
  live streams, a fake notifier and an in-front flag.
- Widget flows: place both lines by tapping, move and delete, gestures unchanged without a tool, alert message in the
  app, alert list actions, restart keeps drawings.
- Manual: browser and Android notifications.

## Open Items

- Whether the second WebSocket for alerts is acceptable when the watchlist already streams the same symbols, or the
  two should share one connection.
- How the line looks when its alert is off or triggered.

## Decision Log

- 2026-11-24 (design confirmation): drawings stay in `AppState` (option A of this document's "where drawings live" was
  not taken: one state object, unchanged constructors); alerts are watched by an `AlertMonitor` owned by a stateful
  `FinChartApp` rather than created in `main.dart`; Android notifications through `flutter_local_notifications`
  instead of an own platform channel (option F), chosen by the owner for its handling of Android versions and devices.
- 2026-11-25 (implementation, T002): the resolved plugin version 23.0.4 supports the web through its own service
  worker, so the owner chose it for the web as well; the `package:web` notifier of option E/F was not written. The
  plugin needs `compileSdk` 37 and core library desugaring.
- 2026-11-25 (implementation): the geometry this document calls `ChartMapper` became `ChartFrame`, produced by the
  painter itself (`CandleChartPainter.frame()`), so a gesture always uses the painted coordinates; a drag moves a
  drawing only when it starts on the selected one, decided from the pointer-down position (before the touch slop).
- Open item of this document, the second live connection: kept. The monitor's subscription covers only symbols with a
  waiting alert and is cancelled when there are none; the watchlist feed keeps its own.
