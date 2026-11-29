# Architecture

- Describes: `develop` (after Delta/CVD, pane order, URL routing, localization, live updates and per-symbol settings were
  merged)
- Status: Implemented (written after the fact)

## Background and Goals

A Flutter market chart app (Android, Web) whose interaction model follows the TradingView mobile
app: watchlist → chart → indicators. Market data comes from the public Binance REST API (loads) and
the public Binance WebSocket market streams (live updates of the newest candle and the prices); daily on-chain
values for the MVRV Z-Score come from the key-free Coin Metrics Community API (012).
This document describes the current overall structure and is the reference for every plan's
Design Delta. When a feature changes a component, flow or class drawn here, update this document
on the same branch.

## Design Principles

| Principle | Approach | Reason |
| --- | --- | --- |
| Indicators separate from UI | Indicators are pure functions in `lib/indicators/` that return a `List<double?>` as long as the input | Independent of Flutter and directly unit-testable; the chart only draws |
| Replaceable data sources | Screens only know repository interfaces: `MarketRepository` for candles and prices, `OnChainRepository` for daily on-chain values (012) | Tests use `FakeRepository` / `FakeOnChainRepository`; a new market or on-chain source only adds an implementation |
| No state management package | `AppState` (`ChangeNotifier`) is passed down through constructors; screens listen with `ListenableBuilder` | Few dependencies, obvious data flow |
| Settings saved on change | `AppState` validates → updates → `notifyListeners()` → `SettingsStore` | Restored when the app reopens; corrupt data falls back to defaults |
| Closed set of sub-pane types | `SubPane` is a sealed class; orderable panes are listed in the `ChartPane` enum | When a sub-pane is added, the analyzer points out every `switch` that misses it |
| Layout separate from painting | `PaneLayout` only computes pane positions and is shared by `CandleChart` (legends) and `CandleChartPainter` | Legends and panes cannot drift apart; testable on its own |
| UI text from a strings layer | Every user-visible text is a member of the abstract `AppStrings` (`lib/l10n/`), implemented by `AppStringsZhHant` (default) and `AppStringsEn`; widgets read `AppStrings.of(context)`; models and data carry no display text (`AppStrings.paneName()`, `cvdLabel()`, `errorText()`) | A text missing in one language is an analyzer error; the language follows only `AppState.language`, never the device; no generated code or new packages |
| Live data through the repository | `MarketRepository.watchCandles()` / `watchPrices()` return `Stream<LiveEvent<T>>` (sealed: `LiveUpdate`, `LiveStatusChanged`, `LiveResumed`); `LiveConnection` turns a connect function into a reconnecting stream; a source without live data returns `Stream.empty()` | Pages do not know WebSockets; tests drive live data, loss and recovery with `StreamController`s in `FakeRepository` |
| Page data in feeds | `CandleFeed` / `PriceFeed` (`ChangeNotifier`, one per page, `lib/state/`) open the live stream before every fetch, buffer updates during the fetch and merge them by start time (`mergeCandle()`), catch up on `LiveResumed`, pause while the page is not visible | No gaps between a fetch and the stream; the rules are unit-tested without widgets; screens only listen and forward user and lifecycle events |
| View reset only on loads | `CandleChart` resets zoom, scroll and crosshair only when `viewResetCount` changes, to the remembered view of the chart (`initialView`, applied with the pure `ChartViewport.restore()`) or the default view; other list changes go through the pure `ChartViewport.follow()` | Live updates and catch-ups never move what the user is looking at |
| Settings per symbol, views per chart | `AppState` holds a default `IndicatorSetup`, one own setup per symbol (copied from the default when the symbol is first opened) and one `RememberedView` per chart (`ChartKey` = symbol + interval); every indicator mutator takes the symbol first. A view is stored by its last candle's start time, not by an index | Each market keeps its own indicators; a chart comes back the way it was left, even after new candles formed; an unreadable key affects only its own symbol or chart |
| Automated verification only | Every requirement is verified by a test that runs without a person: unit and widget tests under `flutter test`, and for code `flutter test` cannot reach (the notification plugin, the real services, platform selectors) thin wrappers covered by `integration_test` groups on the Android emulator and in headless Chrome (`scripts/integration_test.sh`, run by the merge hook before every merge into `develop` and `main`, 014) | A check that needs a person is skipped sooner or later; negative controls prove each integration test can fail; the owner's app data on the emulator is guarded |
| Chinese only in the text resource | `scripts/check_language.sh` classifies CJK in Dart files with `tool/language_scan.dart` (comment / text / code); only text (string literal content) in `lib/l10n/app_strings_zh_hant.dart` passes | The repository stays English-only without an allow list; comments and code in the resource are still checked |

## Component Diagram

Solid arrows mean "uses / calls"; dotted arrows mean "creates and passes in".

```mermaid
flowchart TB
  subgraph entry["entry point"]
    main["main()"]
    app["FinChartApp (stateful)<br/>named routes, initial stack,<br/>owns AlertMonitor, MvrvFeed and CoinIconFeed, SnackBar of firings, lifecycle,<br/>licence notices (addAppLicenses)"]
  end

  subgraph routingLayer["routing"]
    routes["AppRoute<br/>HomeRoute / ChartRoute / AlertsRoute"]
  end

  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>one list (All or a group): chips, sort menu, row menu,<br/>change %, order held under a finger"]
    search["SymbolSearchScreen<br/>symbol search"]
    chart["ChartScreen<br/>interval switch, indicator calculation, sub-panes in order,<br/>drawing tools (line, trend, Fibonacci, text), selection,<br/>alert sheet (lines), note dialog (notes),<br/>style sheet (colour, size; 013)"]
    alertsScr["AlertsScreen<br/>every alert of every symbol, switch, menu,<br/>notifications banner"]
  end

  subgraph widgetLayer["widgets"]
    cc["CandleChart<br/>gestures, legends; drawing tool, place / select / move,<br/>preview in newDrawingStyle (013)"]
    frame["ChartFrame (pure)<br/>price ↔ y, moment ↔ x, noteRect(), hitDrawing()"]
    layout["PaneLayout<br/>pane positions"]
    viewport["ChartViewport (pure)<br/>zoom, scroll, empty area, follow"]
    painter["CandleChartPainter<br/>price pane + bands + sub-panes + drawings,<br/>label layout cache, note box sizes,<br/>strokeOf(): colour, width, dash per drawing (013)"]
    sheet["IndicatorSheet<br/>settings of one symbol, pane order, reset, make default"]
    avatar["CoinAvatar (017)<br/>coin icon or letter badge at a fixed size,<br/>source mark at the bottom-right (lists, search);<br/>rebuilds only for its own coin"]
  end

  subgraph l10nLayer["l10n (strings layer)"]
    strings["AppStrings<br/>of(context), delegate, appLocale()"]
    zhHant["AppStringsZhHant<br/>(text resource)"]
    en["AppStringsEn"]
  end

  subgraph stateLayer["state"]
    appState["AppState<br/>watchlist, groups, sort per list, shown list,<br/>default setup, setup per symbol, view per chart,<br/>drawings, remembered style per drawing kind (013)"]
    candleFeed["CandleFeed<br/>chart: load, live, catch up, pause"]
    priceFeed["PriceFeed<br/>watchlist prices: fetch, live, pause;<br/>day opens (retry 2/4/8 s, midnight timer), changes"]
    monitor["AlertMonitor<br/>live prices of symbols with waiting alerts,<br/>never paused; firings in front / notification / queue"]
    mvrvFeed["MvrvFeed (app-wide)<br/>catalog once per run, one series per asset,<br/>hourly refetch while yesterday is missing, retry"]
    iconFeed["CoinIconFeed (app-wide, 017)<br/>store first, else one download per coin, 4 at once,<br/>miss retried after 24 h, renders() check, never awaited"]
  end

  subgraph dataLayer["data"]
    repo["MarketRepository<br/>(interface)"]
    bin["BinanceRepository"]
    liveConn["LiveConnection<br/>reconnect, backoff, silence"]
    streamParse["binance_stream<br/>stream URI, message parsers"]
    merge["candle_merge (pure)"]
    store["SettingsStore"]
    notifier["AlertNotifier<br/>PluginAlertNotifier (web, Android) / Unsupported"]
    onChainRepo["OnChainRepository<br/>(interface)"]
    coinMetrics["CoinMetricsRepository<br/>catalog, whole history per asset,<br/>next_page_url on its own service only"]
    iconRepo["CoinIconRepository (interface) /<br/>JsDelivrCoinIconRepository (017)<br/>pinned web3icons module, svgFromModule(), 404 = none"]
  end

  subgraph indicatorLayer["indicators (pure functions)"]
    ma["sma / ema / movingAverage"]
    bb["bollinger"]
    rsiF["rsi"]
    macdF["macd"]
    vd["volumeDelta / cumulativeDelta"]
    mvrvF["mvrvZScore / mvrvForCandles /<br/>mvrvAxisRange / mvrvLatest"]
  end

  subgraph modelLayer["models"]
    candle["Candle"]
    configs["IndicatorConfig / BollingerConfig / VolumeConfig<br/>DeltaConfig / CvdConfig / RsiConfig / MacdConfig / MvrvConfig"]
    mvrvDayM["MvrvDay / baseAssetOf() (pure)<br/>market and realized value of one UTC day"]
    order["ChartPane (pane order)"]
    lang["AppLanguage<br/>zh-Hant / en"]
    setupM["IndicatorSetup<br/>all indicator settings of one symbol, versioned JSON"]
    viewM["ChartKey / RememberedView<br/>zoom and last candle time of one chart"]
    dayOpenM["DayOpen / dayChangePercent (pure)<br/>open of the UTC day"]
    sortM["ListSort / sortSymbols (pure)<br/>manual or name / price / change"]
    groupM["ListId / WatchGroup / validateGroupName (pure)<br/>All or one group"]
    drawingM["Drawing: LineDrawing (HorizontalLine / TrendLine),<br/>FibRetracement, TextNote, ChartPoint (pure)<br/>moments and prices, nextDrawingId();<br/>DrawingStyle / DrawingKind (colour, size step; 013)"]
    alertM["Alert, alertLevel() / evaluateAlert() (pure)<br/>once / every time, watched side"]
    sourceM["MarketSource / MarketKind / listingOf() (pure, 017)<br/>coinOf(), badgeLetters(), badgeColor() (FNV-1a)"]
  end

  subgraph devChecks["development checks (not part of the app)"]
    scan["tool/language_scan.dart<br/>CJK as comment / text / code"]
    checkLang["scripts/check_language.sh"]
    check["scripts/check.sh<br/>analyzer + tests + language check"]
    assertSh["scripts/assertion_report.sh<br/>report only, never fails"]
    assertTool["tool/assertion_report.dart<br/>assertions changed / removed, skip added"]
    replyTool["tool/reply_language.dart<br/>questions, descriptions, messages, turn in Chinese?<br/>English / Japanese / mostly English sent back; --calibrate (016)"]
    transcriptTool["tool/transcript.dart<br/>assistant text / thinking blocks, current turn"]
    guardTool["tool/edit_guard.dart<br/>same-message Dart edits; analyzer verdict"]
    lockSh["scripts/lock_report.sh<br/>report only, never fails"]
    lockTool["tool/lock_report.dart<br/>pubspec.lock versions vs HEAD, pubspec.yaml changed?"]
    emuSh["scripts/emulator.sh<br/>Linux emulator (WSLg under WSL), --wait for VS Code F5"]
    emuTest["scripts/test_emulator.sh<br/>fake SDKs"]
    devSh["scripts/android_device.sh<br/>phone: check, wireless connect, usbipd"]
    devTest["scripts/test_android_device.sh<br/>fake adb / usbipd"]
    itSh["scripts/integration_test.sh<br/>emulator → device run → chromedriver → web run;<br/>owner-data guard, lock, time budget (014)"]
    itChrome["scripts/integration_chrome.sh<br/>Chrome without --disable-notifications"]
    itEntries["integration_test/device_test.dart, web_test.dart<br/>groups notifier-device / notifier-web / market / onchain / icons / app"]
    itTest["scripts/test_integration_test.sh<br/>fake flutter / adb / emulator / chrome / chromedriver"]
    hookTest["scripts/test_git_hooks.sh<br/>throwaway repositories, fake scripts"]
    preCommit[("git pre-commit / pre-merge-commit")]
  end

  util["util/format"]
  contrast["util/contrast<br/>textColorOn() (badge text, axis price box)"]
  jsdelivr[("jsDelivr CDN<br/>@web3icons/core@4.0.61 token modules")]
  sourceAssets[("assets/sources/*.svg, assets/licenses/web3icons.txt")]
  binance[("Binance REST<br/>data-api.binance.vision")]
  binanceWs[("Binance WebSocket<br/>data-stream.binance.vision")]
  coinMetricsApi[("Coin Metrics Community API<br/>community-api.coinmetrics.io")]
  prefs[("SharedPreferences")]

  main -.-> appState
  main -.-> bin
  main --> app
  app --> routes
  app --> watch
  app --> chart
  watch --> search
  watch -- "pushNamed(/chart/SYMBOL)" --> routes
  chart --> routes
  browser[("browser address bar<br/>/#/chart/SYMBOL?interval=")]
  browser -- "defaultRouteName at startup" --> app
  chart -- "updated on interval switch" --> browser
  chart --> sheet
  chart --> cc
  cc --> painter
  cc --> layout
  cc --> viewport
  painter --> layout

  watch --> appState
  sheet -- "mutators with the symbol, resetSymbol(), makeDefault()" --> appState
  watch --> priceFeed
  chart --> candleFeed
  priceFeed --> repo
  candleFeed --> repo
  candleFeed --> merge
  bin -. implements .-> repo
  bin --> binance
  bin --> liveConn
  bin --> streamParse
  liveConn --> binanceWs
  bin --> candle

  app --> alertsScr
  app --> monitor
  app -.-> notifier
  alertsScr -- "alertDrawings, setAlert(), deleteAlert()" --> appState
  alertsScr -- "ensurePermission(), requestPermission()" --> monitor
  chart -- "addDrawing(), updateDrawing(), removeDrawing(), setAlert(),<br/>setDrawingStyle(), drawingStyleFor()" --> appState
  chart -- "ensurePermission()" --> monitor
  watch -- "pushNamed(/alerts)" --> routes
  monitor -- "watchPrices(symbols with waiting alerts)" --> repo
  monitor -- "updateAlert()" --> appState
  monitor --> alertM
  monitor -- "show() while hidden" --> notifier
  notifier --> plugin[("flutter_local_notifications<br/>Android channel / browser service worker")]
  cc --> frame
  painter --> frame
  frame --> viewport
  frame --> drawingM
  appState --> drawingM
  store -- "drawings.SYMBOL, drawingStyles" --> drawingM
  drawingM --> alertM

  appState --> store
  store --> prefs
  appState --> setupM
  appState --> viewM
  setupM --> configs
  setupM --> order
  store --> setupM
  store --> viewM
  store --> order
  viewport -- "remember() / restore()" --> viewM
  chart -- "openSymbol(), setupFor(), viewFor(), saveView()" --> appState
  watch -- "symbolsOf(), sortOf(), group mutators, showList()" --> appState
  watch -- "sortSymbols(manual, sort, prices, changes)" --> sortM
  watch --> groupM
  appState --> groupM
  appState --> sortM
  store --> groupM
  store --> sortM
  priceFeed -- "fetchDayOpens(watchlist)" --> repo
  priceFeed --> dayOpenM
  bin -- "ticker/tradingDay" --> dayOpenM
  watch -- "formatPercent(), percentSign()" --> util

  chart --> ma
  chart --> bb
  chart --> rsiF
  chart --> macdF
  chart --> vd
  chart --> order
  main -.-> coinMetrics
  app -.-> mvrvFeed
  chart -- "ensure(asset), stateOf(), support(); never awaited" --> mvrvFeed
  sheet -- "ensureCatalog(), support()" --> mvrvFeed
  mvrvFeed --> onChainRepo
  mvrvFeed --> mvrvF
  coinMetrics -. implements .-> onChainRepo
  coinMetrics --> coinMetricsApi
  coinMetrics --> mvrvDayM
  main -.-> iconRepo
  app -.-> iconFeed
  watch --> avatar
  search --> avatar
  chart --> avatar
  chart -- "listingOf(): source line" --> sourceM
  avatar -- "ensure(coin), stateOf(); never awaited" --> iconFeed
  avatar --> sourceM
  avatar --> contrast
  avatar --> sourceAssets
  chart --> sourceAssets
  painter --> contrast
  iconFeed --> iconRepo
  iconFeed -- "coinIcon.COIN, coinIconMisses" --> store
  iconRepo --> jsdelivr
  sourceM --> mvrvDayM
  itEntries -. "real services" .-> jsdelivr
  mvrvF --> mvrvDayM
  chart --> mvrvF
  ma --> configs
  configs --> vd
  painter --> util
  cc --> util

  app -- "locale from AppState.language" --> strings
  app --> appState
  watch --> strings
  search --> strings
  chart --> strings
  cc --> strings
  sheet --> strings
  zhHant -. implements .-> strings
  en -. implements .-> strings
  strings --> order
  strings --> lang
  appState --> lang
  store --> lang
  checkLang --> scan
  scan -. "text allowed only in" .-> zhHant
  check --> checkLang
  check -- "last, exit code ignored" --> assertSh
  check -- "after the assertion report, exit code ignored" --> lockSh
  lockSh --> lockTool
  lockTool -. "git show HEAD:pubspec.lock" .-> lockFile[("pubspec.lock / pubspec.yaml")]
  check --> emuTest
  emuTest --> emuSh
  check --> devTest
  devTest --> devSh
  check --> itTest
  itTest --> itSh
  check --> hookTest
  hookTest --> preCommit
  preCommit -- "every commit" --> check
  preCommit -- "merge into develop / main, after check.sh" --> itSh
  itSh -- "--wait" --> emuSh
  itSh -- "flutter test --no-uninstall / flutter drive" --> itEntries
  itSh -- "--chrome-binary" --> itChrome
  itEntries -. "real services" .-> binance
  itEntries -. "real services" .-> coinMetricsApi
  assertSh --> assertTool
  assertTool -. "git diff since merge-base with develop" .-> testDir[("test/")]
  stopHook[("Claude Code Stop hook<br/>stop_reply_language.sh")] -- "whole turn, final reply as fallback" --> replyTool
  preHook[("PreToolUse AskUserQuestion|Bash<br/>pre_tool_language.sh")] -- "deny once" --> replyTool
  postHook[("PostToolUse, every tool<br/>post_tool_language.sh")] -- "report new blocks once" --> replyTool
  replyTool --> transcriptTool
  replyTool -. "offset, denied hashes" .-> hookState[(".dev/hooks/#lt;session_id#gt;.json")]
  preEditHook[("PreToolUse Edit|Write<br/>pre_edit_guard.sh")] -- "deny a second edit of one Dart file in one message" --> guardTool
  postEditHook[("PostToolUse Edit|Write<br/>post_edit_analyze.sh")] -- "only on analyzer issues: unused-* = information" --> guardTool
  guardTool -. "tool_use lines of the last message (tail)" .-> transcriptFile[("Claude Code transcript")]
```

## Main Flows

### Startup and watchlist prices

```mermaid
sequenceDiagram
  participant M as main()
  participant AS as AppState
  participant SS as SettingsStore
  participant P as SharedPreferences
  participant W as WatchlistScreen
  participant PF as PriceFeed
  participant R as MarketRepository

  M->>AS: AppState(SettingsStore())
  M->>AS: load()
  AS->>SS: loadWatchlist / loadDefaultSetup / loadSetups / loadLanguage / loadViews /<br/>loadGroups / loadShownList / loadListSorts / loadDrawings / loadDrawingStyles
  SS->>P: getString / getStringList / get / getKeys
  P-->>SS: JSON, tag or null
  SS-->>AS: settings, or null (missing, corrupt, invalid); unreadable setup.* / view.* / drawings.* keys skipped
  opt defaultSetup absent (an earlier version)
    AS->>SS: loadLegacySetup() (indicators, bollinger, ..., paneOrder; read only)
  end
  Note over AS: defaults are used for null (setup: IndicatorSetup.defaults, language: zh-Hant,<br/>no groups, every list in manual order, All shown); group symbols not in the watchlist<br/>and sorts or a shown list of missing groups are dropped
  M->>W: runApp(FinChartApp(state, BinanceRepository()))
  Note over W: MaterialApp.locale = appLocale(state.language),<br/>AppStrings.delegate + GlobalMaterialLocalizations.delegates
  Note over M: FinChartApp creates the AlertMonitor: it subscribes watchPrices(symbols with a waiting alert)<br/>(none when there are none) and stays subscribed while the app is hidden (009)
  W->>AS: read watchlist (ListenableBuilder, listener)
  W->>PF: setSymbols(watchlist)
  PF->>R: watchPrices(symbols) (live stream first)
  PF->>R: fetchPrices()
  R-->>PF: Map symbol → price, or MarketDataException (kept as the error object)
  Note over PF: prices = fetched ∪ buffered live prices
  PF->>R: fetchDayOpens(watchlist) (also after a failed price fetch)
  R-->>PF: Map symbol → DayOpen (ticker/tradingDay, chunks of 100), or MarketDataException
  Note over R: a rejected chunk is asked symbol by symbol; in the browser a rejection arrives as a network error,<br/>so before anything succeeded a ping tells it from an outage (015)
  alt failure
    Note over PF: previous day opens kept; retried after 2, 4, 8 s;<br/>after the third failed retry, opens not for today are dropped ("—")
  end
  Note over PF: a timer to the next 00:00 UTC + 1 s fetches the day opens again
  R-->>PF: LiveUpdate(PriceUpdate) ... (miniTicker, about every second)
  PF-->>W: notifyListeners() → rows show formatPrice(price) and<br/>formatPercent(dayChangePercent(price, dayOpen)) in the rising / falling / neutral colour
```

The watchlist is live only while its route is current and the app is visible
(`ModalRoute.isCurrentOf`, `AppLifecycleListener`): a chart or the symbol search on top pauses the feed
(`pause()` cancels the stream, the day-open retries and the midnight timer), coming back resumes it and
fetches again. A watchlist change resubscribes with the new symbol set. A failed day-open fetch never sets
`PriceFeed.error` (the banner is only for prices); refresh, resume and reconnect catch-up start a fresh
attempt with three retries.

### Sorting and holding the order

```mermaid
sequenceDiagram
  actor U as user
  participant W as WatchlistScreen
  participant AS as AppState
  participant PF as PriceFeed

  U->>W: sort button → "Change, high to low"
  W->>AS: setSort(shownList, ListSort(change, descending))
  AS-->>W: notifyListeners() (listSorts written)
  W->>W: rows = sortSymbols(symbolsOf(shownList), sortOf(shownList), prices, changes)
  U->>W: finger down on the list (Listener) or a scroll starts (ScrollStartNotification)
  PF-->>W: live price → notifyListeners()
  Note over W: order held: the rows shown last (removed symbols left out,<br/>new ones at the end); prices and changes still update in place
  U->>W: last finger up and no scroll running
  W->>W: setState() → sorted once again
```

The manual order of "All" is the stored `watchlist`, each group has its own; a sort never rewrites it. In the
manual order the list is a `ReorderableListView` (long press, or the drag handle on the web) and the row menu
moves a row up or down (`moveSymbol`); while a sort is chosen it is a plain `ListView` and the move items are
disabled. The hold applies only to a sorted list.

### Groups

```mermaid
sequenceDiagram
  actor U as user
  participant W as WatchlistScreen
  participant AS as AppState
  participant SS as SettingsStore

  U->>W: chip "New group" → name dialog → Save
  W->>AS: createGroup(name)
  Note over AS: validateGroupName(name, other names + listAll of every language)
  alt refused (empty, longer than 40, duplicate ignoring case)
    AS-->>W: (error, null) → error under the field, dialog stays open
  else accepted
    AS->>SS: saveGroups / saveShownList (new group g<n>, shown)
    AS-->>W: notifyListeners()
  end
  U->>W: row menu → Groups → checkbox of a group
  W->>AS: setGroupMembership(symbol, groupId, member)
  U->>W: chip of a list
  W->>AS: showList(list) (shownList written)
  U->>W: + while a group is shown
  W->>AS: addSymbol(symbol, groupId) (watchlist when new, and the group)
  U->>W: remove button
  W->>AS: removeSymbol(symbol) on All (every group too) / removeFromGroup(groupId, symbol)
  U->>W: menu → Delete group → Confirm
  W->>AS: deleteGroup(id) (its sort dropped, All shown; symbols stay in the watchlist)
```

"All" always exists and cannot be renamed or deleted (the app bar menu offers rename / delete only while a group
is shown). Opening a chart from any list works as before; going back shows the same list.

### Changing the language

The language is chosen only in the watchlist app bar menu. Texts are built from `AppStrings` in
`build()`, and errors are stored as objects (`MarketDataException`, validation flags in the
indicator sheet), so everything on screen switches at once without losing state.

```mermaid
sequenceDiagram
  actor U as User
  participant W as WatchlistScreen
  participant AS as AppState
  participant SS as SettingsStore
  participant A as FinChartApp (ListenableBuilder)
  participant L as Localizations

  U->>W: app bar menu → Language
  W->>U: dialog: each language named in its own language, current one checked
  U->>W: choose a language
  W->>AS: setLanguage(lang)
  alt same as current
    AS-->>W: true (no notification, no write)
  else changed
    AS-->>A: notifyListeners()
    A->>L: MaterialApp(locale: appLocale(lang)), same navigator
    L-->>W: AppStrings and MaterialLocalizations of the new locale
    Note over W: pages rebuild; watchlist, open routes and errors are kept
    AS->>SS: saveLanguage(lang) → key language = tag
    AS-->>W: true
  end
```

### Opening a chart and loading candles

`CandleFeed` opens the live stream before it fetches, so a candle that finishes between the two is not
lost; a request id discards results of a previous interval or of a fetch superseded by a newer one.

```mermaid
flowchart TD
  A0["Tap a watchlist symbol"] --> A1["pushNamed(/chart/SYMBOL?interval=1d)<br/>the URL follows"]
  R0["Reload or open a chart URL directly"] --> R1["AppRoute.parse(defaultRouteName)<br/>initial stack: home + chart"]
  A1 --> A["onGenerateRoute → ChartScreen(symbol, initialInterval)"]
  R1 --> A
  A --> B0["ChartScreen.initState(): AppState.openSymbol(symbol)<br/>first open: own copy of defaultSetup (no notification)"]
  B0 --> B["CandleFeed.start()"]
  B --> S["subscribe watchCandles(symbol, interval)"]
  S --> C["load: id = ++requestId, buffering, loading = true (progress bar)"]
  C --> D["repository.fetchCandles(symbol, interval)"]
  D --> F{"id still current?"}
  F -- no --> X["Discard the result"]
  F -- yes --> E{"Succeeded?"}
  E -- yes --> H["candles = mergeCandles(result, buffer)<br/>viewResetCount++"]
  E -- no --> I["error = error object, buffer cleared<br/>build shows AppStrings.errorText(error) and a retry button"]
  H --> J["_buildChart() (ListenableBuilder on the feed)"]
  J --> K["setupFor(symbol): close prices → moving averages, Bollinger Bands<br/>volume and taker buy volume → Delta"]
  K --> K2["Walk the setup's paneOrder: append enabled sub-panes in order<br/>record pricePaneIndex at the price pane"]
  K2 --> L["CandleChart(candles, viewResetCount + manual resets, initialView: viewFor(symbol, interval),<br/>onViewChanged, overlays, bands, subPanes, pricePaneIndex)"]
  L --> V1{"viewResetCount changed?"}
  V1 -- yes --> V2["ChartViewport.restore(initialView, candles)<br/>null → default view; at newest → newest + empty area;<br/>else ends at the last candle starting at or before lastTime"]
  V1 -- no --> V3["ChartViewport.follow() (live update)"]
  G0["Drag or pinch ends, wheel zoom step"] --> G1["onViewChanged(viewport.remember(candles))"]
  G1 --> G2{"feed loading?"}
  G2 -- yes --> G3["ignore (previous interval's candles still shown)"]
  G2 -- no --> G4["AppState.saveView(symbol, interval, view)<br/>unchanged → no write; never notifies"]
  M["Interval ChoiceChip"] --> M2["routeInformationUpdated(replace)<br/>URL changes to the new interval"]
  M2 --> M3["CandleFeed.select(interval): cancel old stream, ++requestId, clear buffer"]
  M3 --> S
  RB["Refresh button / retry"] --> C
  B0 --> O1{"setupFor(symbol).mvrv on? (012)"}
  M3 --> O1
  O1 -- yes --> O2["MvrvFeed.ensureCatalog(), then ensure(asset) unless unsupported<br/>never awaited: the candles do not wait"]
  O2 --> O3["MvrvFeed notifies → _buildChart() (listens to the feed too)<br/>MvrvPane: ready (mvrvForCandles), loading, unavailable + retry, unsupported"]
```

- With MVRV Z on, opening a chart, switching the interval and `onShow` call the app-wide `MvrvFeed` (012); it fetches
  only without a series, after a failure, or hourly while yesterday's (UTC) value is missing. A sub-pane turned on in
  the sheet calls it at once (`ChartScreen._onStateChanged`).

### Live update

```mermaid
flowchart TD
  WS["Binance kline message (about every 2 s)"] --> P["parseKlineMessage() → CandleUpdate"]
  P --> LE["LiveUpdate(CandleUpdate)"]
  LE --> SI{"symbol and interval of the feed?"}
  SI -- no --> DROP["drop"]
  SI -- yes --> FB{"fetch running?"}
  FB -- yes --> BUF["buffer it (merged after the fetch)"]
  FB -- no --> CN{"candles loaded?"}
  CN -- no --> DROP2["drop (the next load fetches it)"]
  CN -- yes --> MC["mergeCandle(): same start time → replace newest<br/>later → append, earlier → ignore"]
  MC --> NT["new list → notifyListeners()"]
  NT --> CC["CandleChart.didUpdateWidget: viewResetCount unchanged"]
  CC --> FO["ChartViewport.follow(old, new, selected)<br/>aligned (offset ≤ 0, incl. empty area) stays aligned<br/>scrolled back: offset += new candles, crosshair stays on its candle"]
  FO --> IND["indicators and legends recomputed from the new list"]
```

### Reconnect and catch up

```mermaid
stateDiagram-v2
  [*] --> connecting: listen
  connecting --> live: connect() succeeded
  connecting --> reconnecting: connect() failed
  live --> live: message (emit update, wait back to 1 s, restart 60 s silence timer)
  live --> silentRetry: no message for 60 s
  silentRetry --> live: connect() succeeded (LiveResumed, no status event)
  silentRetry --> reconnecting: connect() failed
  live --> reconnecting: socket closed or error
  reconnecting --> reconnecting: wait 1, 2, 4, 8, 16, 30, 30 ... s, connect() failed
  reconnecting --> live: connect() succeeded (LiveStatusChanged(live), LiveResumed)
  live --> [*]: cancel (close socket)
  reconnecting --> [*]: cancel (stop waiting)
```

- While the status is `reconnecting`, the page shows the not-live indication (`Icons.cloud_off`,
  `Key('live-offline')`, tooltip `AppStrings.liveReconnecting`) in the app bar; the data stays.
- `LiveResumed` (every connect after the first) makes the feed catch up: the same fetch and buffering as
  a load, but `loading` stays false, `viewResetCount` is unchanged and a failure keeps the current data.
  During a load the load starts again instead.
- `AppLifecycleListener.onHide` pauses both feeds (stream cancelled, running fetch discarded); `onShow`
  resumes and catches up. The chart stays live while the indicator sheet is open.

### Changing indicator settings

```mermaid
sequenceDiagram
  actor U as User
  participant S as IndicatorSheet
  participant AS as AppState
  participant SS as SettingsStore
  participant C as ChartScreen (ListenableBuilder)
  participant CC as CandleChart

  U->>S: toggle or enter parameters, then tap Apply
  S->>AS: setRsi(symbol, setupFor(symbol).rsi.copyWith(...))
  alt invalid parameters
    AS-->>S: false
    S->>S: show error text, settings unchanged
  else same as current
    AS-->>S: true (no notification, no write)
  else valid and changed
    AS->>AS: own setup of symbol (or a copy of defaultSetup) with the change
    AS-->>C: notifyListeners()
    C->>C: recalculate indicators from setupFor(symbol)
    C->>CC: new overlays / bands / subPanes
    AS->>SS: saveSetup(symbol, setup) → key setup.SYMBOL
    AS-->>S: true
  end
```

The default setup and the other symbols never change through a mutator. Every interval of a symbol shows the same setup.

### Resetting a chart and making a setup the default

```mermaid
sequenceDiagram
  actor U as User
  participant S as IndicatorSheet
  participant D as AlertDialog
  participant AS as AppState
  participant SS as SettingsStore
  participant C as ChartScreen
  participant CC as CandleChart

  U->>S: Key('reset-symbol')
  S->>D: resetChart, resetChartMessage(symbol)
  alt cancel-reset
    D-->>S: false (nothing changes)
  else confirm-reset
    D-->>S: true
    S->>AS: resetSymbol(symbol)
    AS->>AS: own setup = defaultSetup; views of every interval forgotten
    AS-->>C: notifyListeners()
    AS->>SS: saveSetup(symbol, defaultSetup), removeViews(symbol)
    S->>C: onReset() → _manualResets++
    C->>CC: viewResetCount changed, initialView null
    CC->>CC: ChartViewport.restore(null) = default view
    S->>S: close the sheet
  end

  U->>S: Key('make-default')
  S->>D: makeDefault, makeDefaultMessage(symbol)
  alt cancel-make-default
    D-->>S: false
  else confirm-make-default
    D-->>S: true
    S->>AS: makeDefault(symbol)
    alt equal to defaultSetup
      AS-->>S: nothing (no notification, no write)
    else changed
      AS->>AS: defaultSetup = setupFor(symbol); no own setup changes
      AS-->>S: notifyListeners()
      AS->>SS: saveDefaultSetup(setup) → key defaultSetup
    end
    Note over S: the sheet stays open
  end
```

A symbol opened before "make default" keeps its copy; only symbols opened for the first time afterwards start with the new
default.

### Painting the chart

```mermaid
flowchart TD
  A["CandleChartPainter.paint()"] --> B["Visible range first..last from visible and offset<br/>offset < 0: empty area right of the newest candle, last = newest"]
  B --> B2["PaneLayout: price pane priceTop..priceBottom, sub-pane tops, separators"]
  B2 --> C["ChartFrame (009): price range from candle highs/lows + moving averages + band edges, plus 6% margin<br/>(drawings never count); yOf / xOfIndex / xOfTime shared with the gestures"]
  C --> D["Grid, price labels, pane separators (full chart width, also across the empty area)"]
  D --> E["Price pane (clipped): band fill → candles → moving averages →<br/>drawings and preview (strokeOf() (013): own colour and width, dashed with a waiting alert,<br/>handles when selected;<br/>Fibonacci levels with ratio (price) labels, note boxes at ChartFrame.noteRect();<br/>labels laid out through the bounded label cache, 011) → crosshair"]
  E --> F{"More sub-panes?"}
  F -- yes --> G["_PaneFrame: position from PaneLayout.subPaneTop()"]
  G --> H["_range() → _drawAxisLabels()"]
  H --> I["switch(pane): _paintVolume / _paintDelta / _paintRsi / _paintMacd /<br/>_paintMvrv (012: lower zone below 0, upper zone above 7 for BTC only, zero line, Z line broken at null)"]
  I --> J["Crosshair extends into the sub-pane"]
  J --> F
  F -- no --> K["Last price label, time labels (candles only),<br/>prices of horizontal lines on the axis in the line colour<br/>(text by labelTextOn(), 013) with the alert mark"]
```

### Placing and moving a drawing

```mermaid
sequenceDiagram
  actor U as User
  participant CS as ChartScreen
  participant CC as CandleChart
  participant F as ChartFrame
  participant AS as AppState
  participant SS as SettingsStore

  U->>CS: tool-hline / tool-trend / tool-fib / tool-text (toggle)
  CS->>CC: tool, newDrawingStyle = drawingStyleFor(tool.kind) (013)
  U->>CC: tap in the price pane
  CC->>F: painter.frame(size): priceAt(y), timeAt(x)
  alt horizontal line
    CC->>CS: onPlace(HorizontalLine(snapPrice(price)))
  else trend line or Fibonacci, first tap
    Note over CC: _pendingStart kept; preview (line or all levels) to the pointer (hover / move)
  else trend line, second tap
    CC->>CS: onPlace(TrendLine(a, b)) (equal moments refused)
  else Fibonacci, second tap
    CC->>CS: onPlace(FibRetracement(first, second)) in the order set<br/>(at the first point's moment: keeps waiting)
  else text note
    CC->>CS: onPlaceNote(point)
    CS->>U: _NoteDialog (note-field, at most 100 characters, note-save / note-cancel)
    U->>CS: save (trimmed text) or cancel (nothing stored)
  end
  CS->>AS: addDrawing(symbol, drawing) → d<n> in drawingStyleFor(kind) (013); tool put away
  AS->>SS: saveDrawings(symbol) → drawings.SYMBOL
  U->>CC: tap without a tool
  CC->>F: hitDrawing(drawings, p) (12 px, last drawn wins)
  CC->>CS: onSelect(id or null)
  U->>CC: drag starting on the selected drawing (decided at pointer down)
  Note over CC: follows the finger: a line by price, a trend line or Fibonacci point or body by time and price,<br/>a note's anchor; any other drag pans as before
  CC->>CS: onMove(drawing) at the end of the drag
  CS->>AS: updateDrawing(symbol, drawing) (the alert watches its side anew)
  U->>CS: drawing-edit (a note is selected)
  CS->>U: _NoteDialog with the current text
  U->>CS: save
  CS->>AS: updateDrawing(symbol, note.withText(text))
```

### Styling a drawing (013)

```mermaid
sequenceDiagram
  actor U as User
  participant CS as ChartScreen
  participant SH as _StyleSheet
  participant AS as AppState
  participant SS as SettingsStore

  U->>CS: drawing-style (a drawing is selected)
  CS->>SH: modal bottom sheet (style-sheet), current colour and size marked
  U->>SH: style-color-i or style-size-i
  SH->>AS: setDrawingStyle(symbol, id, style)
  alt invalid style or unknown drawing
    AS-->>SH: false, nothing changes
  else same style
    AS-->>SH: true, no notification, nothing written
  else new style
    AS->>AS: drawing.withStyle(style) (id, points, text, alert kept);<br/>remembered style of its kind = style
    AS->>SS: saveDrawings(symbol) → drawings.SYMBOL; saveDrawingStyles() → drawingStyles
    AS-->>SH: true; the sheet stays open and follows the new style
  end
```

A new drawing of any symbol starts with the remembered style of its kind, and so does the preview of an unfinished
one. A line with a waiting alert keeps its colour and is dashed; the amber axis mark stays.

An interval switch, another tool or leaving the page drops the tool, an unfinished trend line or Fibonacci retracement
and the selection; choosing a tool also clears the selection (013). The selected drawing's buttons depend on its kind
(011): `drawing-alert` for a line only, `drawing-edit` for a note only, `drawing-style` (013) and `drawing-delete` for
every kind.

### Showing a coin icon (017)

```mermaid
sequenceDiagram
  participant AV as CoinAvatar
  participant F as CoinIconFeed
  participant SS as SettingsStore
  participant R as JsDelivrCoinIconRepository
  participant SVG as flutter_svg

  AV->>F: ensure(coinOf(symbol)) in initState / on a new symbol
  AV->>AV: badge (letters on badgeColor()) while not ready, same size
  alt first look this run
    F->>SS: loadCoinIcon(coin)
    alt stored
      SS-->>F: SVG → CoinIconReady, notify
    else stored miss younger than 24 h
      F-->>AV: CoinIconMissing (badge stays), no request
    end
  end
  F->>F: wait for a slot (at most 4 downloads)
  F->>R: fetchIcon(coin)
  R-->>F: svgFromModule(module) or null (404, other shape); errors caught
  alt SVG, at most 32 KB, renders()
    F->>F: CoinIconReady, notify
    F->>SS: saveCoinIcon(); remove the coin's miss (a failed write keeps it for the run)
  else anything else
    F->>F: CoinIconMissing, notify
    F->>SS: saveCoinIconMisses() with now (asked again after 24 h)
  end
  F-->>AV: listener: setState only when its own coin's state changed
  AV->>SVG: SvgPicture.string (compiled once, cache of 256), errorBuilder → badge
```

The feed is never awaited: rows, prices and charts show at once with badges. A coin without a quote suffix
(`coinOf()` null) shows the symbol's letters and asks for nothing. Neither the picture nor the letters are read by a
screen reader; the source mark of a row is read as the source name, and the chart title is one semantics node
(`chartTitleSemantics()`: symbol, source, market kind).

### An alert fires

```mermaid
sequenceDiagram
  participant R as MarketRepository
  participant AM as AlertMonitor
  participant AS as AppState
  participant N as AlertNotifier
  participant App as FinChartApp

  R-->>AM: LiveUpdate(PriceUpdate(symbol, price))
  loop each waiting alert of the symbol
    AM->>AM: level = alertLevel(drawing, now) (none before a trend line's start)
    AM->>AM: evaluateAlert(alert, level, price, now)
    AM->>AS: updateAlert() when changed (side, triggered, lastFired; persisted)
  end
  alt fired, app in front
    AM-->>App: firings → SnackBar alert-snackbar on any page (action opens the chart)
  else fired, hidden, notifications granted
    AM->>N: show(alertTitle, alertBody, alertChannelName)
  else fired, hidden, not granted
    Note over AM: queued; emitted on firings when the app is in front again
  end
  Note over AM: the set of symbols with a waiting alert changed → watchPrices(new set);<br/>a reconnect needs nothing: the stored side fires on the next price
```

The monitor is the one deliberate exception to 005's pausing: it keeps its subscription while the app is hidden, because
background delivery is what the owner chose (009 Q1). The watchlist and chart feeds still pause.

## Class Diagrams

### Inheritance

```mermaid
classDiagram
  class ChangeNotifier
  class StatefulWidget
  class StatelessWidget
  class CustomPainter
  class Exception

  class MarketRepository {
    <<abstract>>
    +fetchCandles(symbol, interval, limit) Future
    +fetchPrices() Future
    +fetchDayOpens(symbols) Future
    +watchCandles(symbol, interval) Stream
    +watchPrices(symbols) Stream
  }
  class OnChainRepository {
    <<abstract>>
    +fetchMvrvAssets() Future
    +fetchMvrvDays(asset) Future
  }
  class MvrvState {
    <<sealed>>
  }
  class MvrvLoading
  class MvrvReady {
    +Map z
  }
  class MvrvFailed {
    +Object error
  }
  class LiveEvent {
    <<sealed>>
  }
  class LiveUpdate {
    +T value
  }
  class LiveStatusChanged {
    +LiveStatus status
  }
  class LiveResumed
  class LiveStatus {
    <<enumeration>>
    connecting
    live
    reconnecting
  }
  class LiveSocket {
    <<interface>>
    +messages Stream~String~
    +close() Future
  }
  class SubPane {
    <<sealed>>
  }
  class AppRoute {
    <<sealed>>
    +location String
    +parse(name)$ AppRoute
  }
  class Drawing {
    <<sealed>>
    +String id
    +alert Alert
    +DrawingStyle style
    +DrawingKind kind
    +isValid bool
    +withStyle(style) Drawing
    +moveBy(dt, dp) Drawing
    +toJson() Map
    +fromJson(json)$ Drawing
  }
  class LineDrawing {
    <<sealed>>
    +Alert alert
    +withAlert(alert) LineDrawing
  }
  class FibRetracement {
    +ChartPoint first
    +ChartPoint second
    +levels List
    +withEnd(end, point) FibRetracement
  }
  class TextNote {
    +ChartPoint at
    +String text
    +maxLength$ int
    +withText(text) TextNote
  }
  class DrawingStyle {
    +int color
    +int size
    +isValid bool
    +defaultFor(kind)$ DrawingStyle
    +fromJson(json, kind)$ DrawingStyle
  }
  class AlertNotifier {
    <<interface>>
    +permission() Future
    +requestPermission() Future
    +show(title, body, channelName) Future
  }
  class MaType {
    <<enumeration>>
    sma
    ema
  }
  class CvdReset {
    <<enumeration>>
    none
    daily
    weekly
  }
  class ChartPane {
    <<enumeration>>
    price
    volume
    delta
    rsi
    macd
    mvrv
  }
  class MvrvSupport {
    <<enumeration>>
    supported
    unsupported
    unknown
  }
  class AppLanguage {
    <<enumeration>>
    zhHant
    en
    +String tag
    +defaultLanguage$ AppLanguage
    +fromTag(tag)$ AppLanguage
  }
  class AppStrings {
    <<abstract>>
    +of(context)$ AppStrings
    +forLanguage(language)$ AppStrings
    +delegate$ LocalizationsDelegate
    +paneName(pane) String
    +cvdLabel(reset) String
    +errorText(error) String
  }
  class MarketDataException {
    +MarketDataErrorKind kind
    +String detail
    +int statusCode
    +network(detail)$
    +status(statusCode, detail)$
  }
  class MarketDataErrorKind {
    <<enumeration>>
    network
    status
  }
  class LocalizationsDelegate

  AppStrings <|-- AppStringsZhHant
  AppStrings <|-- AppStringsEn
  LocalizationsDelegate <|-- _AppStringsDelegate
  AppStrings ..> ChartPane : paneName()
  AppStrings ..> CvdReset : cvdLabel()
  AppStrings ..> MarketDataException : errorText()
  AppStrings ..> AppLanguage : forLanguage()
  MarketDataException --> MarketDataErrorKind
  ChangeNotifier <|-- AppState
  ChangeNotifier <|-- CandleFeed
  ChangeNotifier <|-- PriceFeed
  LiveEvent <|-- LiveUpdate
  LiveEvent <|-- LiveStatusChanged
  LiveEvent <|-- LiveResumed
  LiveStatusChanged --> LiveStatus
  LiveSocket <|.. WebSocketLiveSocket : private, connectWebSocket()
  MarketRepository <|.. BinanceRepository
  Exception <|.. MarketDataException
  StatefulWidget <|-- FinChartApp
  AppRoute <|-- HomeRoute
  AppRoute <|-- ChartRoute
  AppRoute <|-- AlertsRoute
  Drawing <|-- LineDrawing
  LineDrawing <|-- HorizontalLine
  LineDrawing <|-- TrendLine
  Drawing <|-- FibRetracement
  Drawing <|-- TextNote
  Drawing --> DrawingStyle
  AlertNotifier <|.. PluginAlertNotifier
  AlertNotifier <|.. UnsupportedAlertNotifier
  ChangeNotifier <|-- AlertMonitor
  StatelessWidget <|-- AlertsScreen
  StatefulWidget <|-- WatchlistScreen
  StatefulWidget <|-- SymbolSearchScreen
  StatefulWidget <|-- ChartScreen
  StatefulWidget <|-- CandleChart
  StatefulWidget <|-- IndicatorSheet
  CustomPainter <|-- CandleChartPainter
  SubPane <|-- VolumePane
  SubPane <|-- DeltaPane
  SubPane <|-- RsiPane
  SubPane <|-- MacdPane
  SubPane <|-- MvrvPane
  OnChainRepository <|.. CoinMetricsRepository
  ChangeNotifier <|-- MvrvFeed
  MvrvState <|-- MvrvLoading
  MvrvState <|-- MvrvReady
  MvrvState <|-- MvrvFailed
  CoinIconRepository <|.. JsDelivrCoinIconRepository
  ChangeNotifier <|-- CoinIconFeed
  CoinIconState <|-- CoinIconLoading
  CoinIconState <|-- CoinIconReady
  CoinIconState <|-- CoinIconMissing
  StatefulWidget <|-- CoinAvatar
```

### Dependencies (state, data, settings)

```mermaid
classDiagram
  class AppState {
    -SettingsStore _store
    +List~String~ watchlist
    +IndicatorSetup defaultSetup
    -Map _setups
    -Map _views
    +AppLanguage language
    +load() Future
    +setupFor(symbol) IndicatorSetup
    +hasOwnSetup(symbol) bool
    +openSymbol(symbol) Future
    +viewFor(symbol, interval) RememberedView
    +saveView(symbol, interval, view) Future
    +resetSymbol(symbol) Future
    +makeDefault(symbol) Future
    +setLanguage(language) Future~bool~
    +List~WatchGroup~ groups
    +ListId shownList
    -Map _sorts
    +symbolsOf(list) List~String~
    +sortOf(list) ListSort
    +moveSymbol(list, symbol, toIndex) Future~bool~
    +setSort(list, sort) Future~bool~
    +createGroup(name) Future
    +renameGroup(id, name) Future~GroupNameError~
    +deleteGroup(id) Future~bool~
    +setGroupMembership(symbol, groupId, member) Future~bool~
    +removeFromGroup(groupId, symbol) Future~bool~
    +showList(list) Future~bool~
    +addSymbol(symbol, groupId) Future~bool~
    +removeSymbol(symbol) Future
    +addIndicator(symbol, config) Future~bool~
    +removeIndicator(symbol, id) Future
    +setBollinger(symbol, config) Future~bool~
    +setVolume(symbol, config) Future~bool~
    +setDelta(symbol, config) Future~bool~
    +setCvd(symbol, config) Future~bool~
    +setRsi(symbol, config) Future~bool~
    +setMacd(symbol, config) Future~bool~
    +setMvrv(symbol, config) Future~bool~
    +movePaneBy(symbol, pane, step) Future~bool~
    +setPaneOrder(symbol, order) Future~bool~
    -Map _drawings
    +drawingsFor(symbol) List~Drawing~
    +addDrawing(symbol, drawing) Future~Drawing~
    +updateDrawing(symbol, drawing) Future~bool~
    +removeDrawing(symbol, id) Future~bool~
    -Map _drawingStyles
    +drawingStyleFor(kind) DrawingStyle
    +setDrawingStyle(symbol, id, style) Future~bool~
    +alertDrawings List (lines only)
    +setAlert(symbol, id, repeat) Future~bool~
    +deleteAlert(symbol, id) Future~bool~
    +updateAlert(symbol, id, next) Future
  }
  class AlertMonitor {
    +AppState state
    +MarketRepository repository
    +AlertNotifier notifier
    +symbols Set~String~
    +notificationPermission NotificationPermission
    +firings Stream~AlertFiring~
    +setInFront(inFront)
    +ensurePermission() Future
    +requestPermission() Future
    +dispose()
  }
  class Alert {
    +AlertRepeat repeat
    +AlertState state
    +AlertSide watching
    +DateTime lastFired
    +quietPeriod$ Duration
  }
  class SettingsStore {
    +loadWatchlist() Future
    +saveWatchlist(symbols) Future
    +loadLanguage() Future
    +saveLanguage(language) Future
    +loadDefaultSetup() Future
    +saveDefaultSetup(setup) Future
    +loadLegacySetup() Future~IndicatorSetup~
    +loadSetups() Future~Map~
    +saveSetup(symbol, setup) Future
    +loadViews() Future~Map~
    +saveView(key, view) Future
    +removeViews(symbol) Future
    +loadGroups() Future
    +saveGroups(groups) Future
    +loadListSorts() Future
    +saveListSorts(sorts) Future
    +loadShownList() Future
    +saveShownList(list) Future
    +loadDrawings() Future~Map~
    +saveDrawings(symbol, drawings) Future
    +loadDrawingStyles() Future~Map~
    +saveDrawingStyles(styles) Future
    +loadX() Future
  }
  class ListId {
    +String groupId
    +all$ ListId
    +isAll bool
    +storageForm String
    +parse(value)$ ListId
  }
  class WatchGroup {
    +String id
    +String name
    +List~String~ symbols
    +maxNameLength$ int
    +copyWith(...) WatchGroup
  }
  class ListSort {
    +SortKey key
    +bool descending
    +manual$ ListSort
    +values$ List~ListSort~
    +storageForm String
    +parse(text)$ ListSort
  }
  class DayOpen {
    +double open
    +DateTime start
    +isFor(now) bool
  }
  class IndicatorSetup {
    +List~IndicatorConfig~ indicators
    +BollingerConfig bollinger
    +VolumeConfig volume
    +DeltaConfig delta
    +CvdConfig cvd
    +RsiConfig rsi
    +MacdConfig macd
    +MvrvConfig mvrv
    +List~ChartPane~ paneOrder
    +defaults$ IndicatorSetup
    +copyWith(...) IndicatorSetup
    +toJson() Map
    +fromJson(json)$ IndicatorSetup
  }
  class ChartKey {
    +String symbol
    +String interval
    +storageKey String
    +parseStorageKey(key)$ ChartKey
  }
  class RememberedView {
    +double visible
    +DateTime lastTime
    +double rightGap
    +atNewest$ RememberedView
    +toJson() Map
    +fromJson(json)$ RememberedView
  }
  class BinanceRepository {
    +String baseUrl
    +String streamBaseUrl
    -http.Client _client
    -connect(uri) Future~LiveSocket~
  }
  class LiveConnection {
    +connect() Future~LiveSocket~
    +parse(message) T
    +List~Duration~ backoff
    +Duration silenceTimeout
    +stream Stream~LiveEvent~
  }
  class CandleFeed {
    +String symbol
    +String interval
    +List~Candle~ candles
    +Object error
    +bool loading
    +LiveStatus status
    +int viewResetCount
    +start()
    +select(interval)
    +reload() Future
    +pause()
    +resume()
  }
  class PriceFeed {
    +Map prices
    +Map dayOpens
    +Map changes
    +Object error
    +LiveStatus status
    +now() DateTime
    +dayOpenRetryDelays$ List~Duration~
    +afterMidnight$ Duration
    +setSymbols(symbols)
    +refresh() Future
    +pause()
    +resume()
  }
  class CandleUpdate {
    +String symbol
    +String interval
    +Candle candle
    +bool closed
  }
  class PriceUpdate {
    +String symbol
    +double price
  }
  class Candle {
    +DateTime time
    +double open
    +double high
    +double low
    +double close
    +double volume
    +double takerBuyVolume
    +isBull bool
    +fromBinance(row)$ Candle
  }
  class IndicatorConfig {
    +MaType type
    +int period
    +int colorValue
    +id String
    +label String
  }
  class BollingerConfig {
    +bool enabled
    +int period
    +double multiplier
    +isValid bool
  }
  class VolumeConfig {
    +bool enabled
    +int maPeriod
  }
  class DeltaConfig {
    +bool enabled
  }
  class CvdConfig {
    +bool enabled
    +CvdReset reset
  }
  class RsiConfig {
    +bool enabled
    +int period
  }
  class MacdConfig {
    +bool enabled
    +int fast
    +int slow
    +int signal
  }
  class MvrvConfig {
    +bool enabled
    +upperZone$ double
    +color$ int
  }
  class MvrvDay {
    +DateTime day
    +double marketValue
    +double realizedValue
  }
  class MvrvFeed {
    -OnChainRepository _repository
    -Set _catalog
    -Map _entries
    +support(symbol) MvrvSupport
    +ensureCatalog() Future
    +ensure(asset) Future
    +retry(asset) Future
    +stateOf(asset) MvrvState
  }
  class CoinMetricsRepository {
    +fetchMvrvAssets() Future
    +fetchMvrvDays(asset) Future
  }
  class CoinIconFeed {
    -CoinIconRepository _repository
    -Map _states
    -Map _misses
    +maxParallel 4
    +retryAfter 24 h
    +maxBytes 32 KB
    +stateOf(coin) CoinIconState
    +ensure(coin) void
    +renders(svg) Future~bool~
  }
  class JsDelivrCoinIconRepository {
    +version 4.0.61
    +iconUri(coin) Uri
    +fetchIcon(coin) Future
  }

  AppState --> SettingsStore : save and load
  AppState *-- IndicatorSetup : default + one per symbol
  AppState *-- RememberedView : one per ChartKey
  AppState ..> ChartKey
  AppState --> AppLanguage : language
  AppState *-- WatchGroup : groups in creation order
  AppState *-- ListSort : one per list not in manual order
  AppState --> ListId : shownList
  AppState ..> AppStrings : listAll of every language reserved
  ListSort --> SortKey
  SettingsStore ..> WatchGroup : groups JSON, validateGroupName()
  SettingsStore ..> ListSort : listSorts JSON
  SettingsStore ..> ListId : shownList, listSorts keys
  PriceFeed *-- DayOpen : one per watchlist symbol
  BinanceRepository ..> DayOpen : parseDayOpens()
  IndicatorSetup *-- IndicatorConfig
  IndicatorSetup *-- BollingerConfig
  IndicatorSetup *-- VolumeConfig
  IndicatorSetup *-- DeltaConfig
  IndicatorSetup *-- CvdConfig
  IndicatorSetup *-- RsiConfig
  IndicatorSetup *-- MacdConfig
  IndicatorSetup *-- MvrvConfig
  IndicatorSetup --> ChartPane : paneOrder
  MvrvFeed --> OnChainRepository : catalog, days per asset
  MvrvFeed ..> MvrvDay : mvrvZScore()
  MvrvFeed --> MvrvSupport
  MvrvFeed --> MvrvState : stateOf()
  CoinMetricsRepository ..> MvrvDay : parseMvrvDays()
  CoinIconFeed --> CoinIconRepository : fetchIcon(coin)
  CoinIconFeed --> SettingsStore : coinIcon.COIN, coinIconMisses
  CoinIconFeed --> CoinIconState : stateOf()
  JsDelivrCoinIconRepository ..> MarketDataException : network, status
  SettingsStore ..> AppLanguage : tag / fromTag()
  IndicatorConfig --> MaType
  CvdConfig --> CvdReset
  SettingsStore ..> IndicatorSetup : toJson / fromJson, legacy keys
  SettingsStore ..> RememberedView : toJson / fromJson
  SettingsStore ..> ChartKey : storageKey / parseStorageKey()
  SettingsStore ..> ChartPane : parsePaneOrder()
  BinanceRepository ..> Candle : parseKlines()
  BinanceRepository ..> LiveConnection : creates per watch call
  BinanceRepository ..> CandleUpdate : parseKlineMessage()
  BinanceRepository ..> PriceUpdate : parseMiniTickerMessage()
  CandleFeed --> MarketRepository
  PriceFeed --> MarketRepository
  AlertMonitor --> AppState
  AlertMonitor --> MarketRepository : watchPrices()
  AlertMonitor --> AlertNotifier
  AlertMonitor ..> Alert : evaluateAlert()
  AppState --> SettingsStore
  CandleFeed ..> CandleUpdate : mergeCandle()
  CandleUpdate --> Candle
  BinanceRepository ..> MarketDataException : throws
```

### Dependencies (screens and chart)

```mermaid
classDiagram
  class ChartScreen {
    +String symbol
    +String initialInterval
    +AppState state
    +MarketRepository repository
    +AlertMonitor monitor
    +MvrvFeed mvrv
    +CoinIconFeed icons
    -_title() avatar, symbol, source line
    -_ensureMvrv()
    -DrawingTool _tool
    -String _selectedDrawingId
    -_placeNote(point)
    -_editSelectedNote()
    -_openStyleSheet()
  }
  class _NoteDialog {
    +String initial
  }
  class AlertsScreen {
    +AppState state
    +AlertMonitor monitor
  }
  class ChartFrame {
    +lo double
    +hi double
    +yOf(price) double
    +priceAt(y) double
    +xOfIndex(i) double
    +xOfTime(t) double
    +timeAt(x) DateTime
    +inPricePane(p) bool
    +noteSize Function
    +noteRect(note) Rect
  }
  class CandleChart {
    +List~Candle~ candles
    +List~ChartOverlay~ overlays
    +List~ChartBand~ bands
    +List~SubPane~ subPanes
    +int pricePaneIndex
    +bool showTime
    +int viewResetCount
    +RememberedView initialView
    +onViewChanged(view)
    +List~Drawing~ drawings
    +DrawingTool tool
    +DrawingStyle newDrawingStyle
    +String selectedDrawingId
    +Duration interval
    +onPlace(drawing)
    +onPlaceNote(point)
    +onSelect(id)
    +onMove(drawing)
  }
  class ChartViewport {
    +double visible
    +double offset
    +minOffset(visible)$ double
    +maxOffset(count)$ double
    +clamp(count) ChartViewport
    +pan(dx, count) ChartViewport
    +zoom(visible, count) ChartViewport
    +follow(old, new, selected)
    +indexAt(dx, width, count) int
    +remember(candles) RememberedView
    +restore(view, candles)$ ChartViewport
  }
  class IndicatorSheet {
    +AppState state
    +String symbol
    +MvrvFeed mvrv
    +onReset()
  }
  class CandleChartPainter {
    +double visible
    +double offset
    +int selected
    +int pricePaneIndex
    +List~Drawing~ drawings
    +Drawing preview
    +frame(size) ChartFrame
    +labelLayout(text, color, fontSize, maxWidth)$ TextPainter
    +noteBoxSize(note)$ Size
    +strokeOf(drawing, selected)$ record
    +labelTextOn(fill)$ Color
    -_range(frame, pane)
    -_drawAxisLabels(canvas, frame, pane)
    -_paintBand(...)
    -_paintDelta(...)
  }
  class PaneLayout {
    +priceTop double
    +priceBottom double
    +subPaneTop(k) double
    +separators List~double~
  }
  class DeltaPane {
    +List~double~ deltas
    +List~double~ cvd
    +Color cvdColor
  }
  class ChartOverlay {
    +String label
    +Color color
    +List~double~ values
  }
  class ChartBand {
    +String label
    +List~double~ upper
    +List~double~ middle
    +List~double~ lower
  }
  class VolumePane {
    +List~double~ ma
  }
  class RsiPane {
    +List~double~ values
    +double overbought
    +double oversold
  }
  class MacdPane {
    +MacdResult result
  }
  class MvrvPane {
    +List~double~ values
    +bool upperZone
    +MvrvPaneStatus status
    +MvrvLatest latest
    +onRetry()
  }
  class MacdResult {
    +List~double~ macd
    +List~double~ signal
    +List~double~ histogram
  }
  class BollingerResult {
    +List~double~ middle
    +List~double~ upper
    +List~double~ lower
  }

  WatchlistScreen --> AppState
  WatchlistScreen --> MarketRepository
  WatchlistScreen *-- PriceFeed : owns, pauses when not current
  WatchlistScreen ..> ListSort : sortSymbols() of the shown list
  WatchlistScreen ..> WatchGroup : chips, name / delete / groups dialogs
  WatchlistScreen ..> SymbolSearchScreen : Navigator.push
  WatchlistScreen --> CoinAvatar : leading, 40 px, showSource
  SymbolSearchScreen --> CoinAvatar : leading, 32 px, showSource
  ChartScreen --> CoinAvatar : title, 28 px
  ChartScreen ..> MarketSource : listingOf(), sourceAndKind()
  CoinAvatar --> CoinIconFeed : ensure(), stateOf(), addListener()
  CoinAvatar ..> MarketSource : coinOf(), badgeLetters(), badgeColor()
  WatchlistScreen ..> ChartRoute : pushNamed(location)
  FinChartApp ..> AppRoute : parse()
  FinChartApp ..> WatchlistScreen : creates
  FinChartApp ..> ChartScreen : creates
  FinChartApp ..> AlertsScreen : creates
  FinChartApp --> AlertMonitor : owns, firings → SnackBar
  AlertsScreen --> AppState : alertDrawings, setAlert, deleteAlert
  AlertsScreen --> AlertMonitor : permission banner
  ChartScreen --> AlertMonitor : ensurePermission()
  ChartScreen --> AppState : drawingsFor, add / update / removeDrawing, setAlert
  ChartScreen ..> _NoteDialog : place / edit a note
  CandleChart ..> ChartFrame : hit tests, placing (painter.frame())
  CandleChartPainter ..> ChartFrame : paint coordinates
  ChartScreen ..> ChartRoute : updates URL on interval switch
  ChartScreen --> AppState
  ChartScreen --> MarketRepository
  ChartScreen *-- CandleFeed : owns
  ChartScreen ..> IndicatorSheet : showModalBottomSheet
  ChartScreen ..> CandleChart : creates
  ChartScreen ..> BollingerResult : bollinger()
  ChartScreen ..> MacdResult : macd()
  ChartScreen ..> DeltaPane : volumeDelta() / cumulativeDelta()
  IndicatorSheet --> AppState : setupFor(symbol), mutators, resetSymbol, makeDefault
  ChartScreen ..> IndicatorSheet : onReset raises viewResetCount
  ChartScreen ..> RememberedView : viewFor() / saveView()
  ChartViewport ..> RememberedView : remember() / restore()
  CandleChart *-- ChartOverlay
  CandleChart *-- ChartBand
  CandleChart *-- SubPane
  CandleChart ..> CandleChartPainter : creates
  CandleChart *-- ChartViewport : view state
  CandleChart ..> PaneLayout : legend positions
  CandleChartPainter ..> PaneLayout : paint positions
  MacdPane --> MacdResult
  ChartScreen --> MvrvFeed : ensure(), stateOf(), support()
  IndicatorSheet --> MvrvFeed : ensureCatalog(), support()
  ChartScreen ..> MvrvPane : mvrvForCandles(), mvrvLatest()
```

In the diagrams, `List~double~` is really `List<double?>` (`null` where there is not enough data);
`DeltaPane.deltas` / `cvd` are `List<double?>?` (`null` means the series is off);
`CandleChartPainter.selected` and `ChartViewport.indexAt()` are `int?` (`null` in the empty area right of
the newest candle); `ChartViewport.offset` < 0 is that empty area (at most `visible / 2` candles);
`CandleFeed.candles` is `null` until the first successful load; the feeds' `status` is `null` without live
data; `Candle.takerBuyVolume` is `double?`;
`MarketDataException.statusCode` is `int?` (`null` for network errors); `AppState.viewFor()`,
`CandleChart.initialView` and `RememberedView.lastTime` are nullable (`null` = the default view, resp. at the newest candle);
`CandleChart.onViewChanged` and `IndicatorSheet.onReset` are optional callbacks; `MvrvPane.latest` (a record
`({DateTime day, double value})?`) and `onRetry`, `ChartScreen.mvrv` / `IndicatorSheet.mvrv` (no on-chain source) are
nullable;
`ListId.groupId` is `String?` (`null` for "All"), `ListSort.key` is `SortKey?` (`null` = manual order),
`AppState.renameGroup()` returns `GroupNameError?` and `createGroup()` a record `({GroupNameError? error, String? id})`;
`PriceFeed.now` is the injectable clock (tests); `SettingsStore.loadX()` are the loaders of
the legacy indicator keys (`loadIndicators()`, `loadRsi()`, ...), used only by `loadLegacySetup()`. Screens and widgets read
their texts from `AppStrings.of(context)`; models (`ChartPane`, `CvdConfig`) have no display labels
apart from indicator abbreviations such as `MA50`, `BB(20, 2)`, `RSI(14)`.
Details of Delta/CVD and the pane order are in [legacy/volume-delta-cvd.md](legacy/volume-delta-cvd.md)
and [legacy/pane-order.md](legacy/pane-order.md).

## Stored Data

| Key | Type | Content |
| --- | --- | --- |
| `watchlist` | `List<String>` | Watchlist symbols, in the manual order of "All" (moved by `moveSymbol(ListId.all, ...)`) |
| `groups` | JSON string (`"v": 1`) | `{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":["BTCUSDT"]}]}` in creation order; written by the group mutators, `addSymbol` with a group and `removeSymbol`. Unreadable: no groups; groups with an invalid id (`g<n>`) or an empty or too long name are skipped, of groups sharing an id or a name (ignoring case) the first is kept; `AppState` drops symbols not in the watchlist and repeats |
| `listSorts` | JSON string (`"v": 1`) | `{"v":1,"sorts":{"all":"change-desc","g1":"name-asc"}}`; lists in the manual order are absent; written by `setSort` and `deleteGroup`. Unreadable: every list manual; unknown lists or sorts are skipped |
| `shownList` | `String` | `all` or a group id; written by `showList`, `createGroup` and `deleteGroup`. Missing, unreadable or naming no existing group: "All" |
| `defaultSetup` | JSON string (`IndicatorSetup`, `"v": 1`) | The setup a symbol starts with; written by `makeDefault()`. Absent: the legacy keys are read; unreadable: `IndicatorSetup.defaults` |
| `setup.<SYMBOL>` | JSON string (`IndicatorSetup`, `"v": 1`) | The symbol's own setup; written on first open, by every valid mutator and by `resetSymbol()`. Missing parts take their defaults; an unreadable value is skipped (the symbol uses the default setup). Since 012 also `"mvrv":{"enabled":false}` and `"mvrv"` in `paneOrder` (older setups get it appended); on-chain values are never stored, only kept in `MvrvFeed` for the run |
| `view.<SYMBOL>.<interval>` | JSON string (`RememberedView`, `"v": 1`: `visible`, `rightGap` or `lastTime` in UTC milliseconds) | The chart's remembered view; written by `saveView()` at the end of a gesture, removed by `resetSymbol()`; unreadable values or keys are skipped |
| `drawings.<SYMBOL>` | JSON string (`"v": 1`) | `{"v":1,"drawings":[{"id":"d1","type":"hline","price":51000,"alert":{"repeat":"once","state":"waiting","watching":"rising","lastFired":null}},{"id":"d2","type":"trend","a":{"t":<ms>,"p":50000},"b":{"t":<ms>,"p":52000}}]}` in drawing order (009); since 011 also `{"id":"d3","type":"fib","first":{…},"second":{…}}` (points in the order set) and `{"id":"d4","type":"text","at":{…},"text":"breakout"}`, both without an alert. Since 013 every entry may carry `"style":{"color":<ARGB>,"size":0–3}`, written only when it differs from the kind's default (older entries read as the default; an unreadable part falls back per part, the drawing is kept) (an `alert` member on them is ignored; an invalid text or equal Fibonacci moments skip the entry). The alert and its state live inside its line. Written by the drawing and alert mutators and by `updateAlert()` after an evaluation; an empty list removes the key. Unreadable key: no drawings for that symbol; unreadable entry skipped; unreadable alert dropped with the line kept. `resetSymbol()` and `removeSymbol()` leave it alone |
| `drawingStyles` | JSON string (`"v": 1`) | `{"v":1,"trend":{"color":4293467747,"size":2}}`: the style last chosen per drawing kind (`hline`, `trend`, `fib`, `text`), app-wide (013); written by `setDrawingStyle()` when it changes; a kind never restyled is absent and uses its default. Missing, wrong version or unreadable: empty; an unreadable kind is left out |
| `indicators` | JSON array | Legacy (before 007): moving averages (`IndicatorConfig`); read only while `defaultSetup` is absent, never written or deleted |
| `bollinger` / `volume` / `delta` / `cvd` / `rsi` / `macd` | JSON object | Legacy (before 007): indicator settings; read the same way; missing, corrupt or invalid values fall back to defaults |
| `paneOrder` | `List<String>` | Legacy (before 007): vertical pane order (`ChartPane.name`); missing types are appended at the end |
| `language` | `String` | Interface language tag (`AppLanguage.tag`: `zh-Hant`, `en`); missing, unknown or non-string values fall back to `zh-Hant` |
| `coinIcon.<COIN>` | JSON string (`"v": 1`) | `{"v":1,"svg":"<svg ...>"}`: the downloaded icon of one coin (017), written once after a download that is SVG, at most 32 KB and renders; never removed (removing a symbol keeps its icon). Unreadable, another version or not SVG: absent (downloaded again). A failed write (full web storage) keeps the icon for the run only |
| `coinIconMisses` | JSON string (`"v": 1`) | `{"v":1,"KAS":<ms>}`: the last failed download per coin, UTC milliseconds (017); a coin is asked again only 24 h after it; a success removes it; an empty map removes the key. Unreadable: empty; an entry that is not a number is left out |

## Decision Log

- Written on 2026-11-19 from the existing code; updated by feature branches from then on.
- 2026-11-19: added Delta/CVD (`DeltaPane`, `volume_delta.dart`, `DeltaConfig` / `CvdConfig`) and the
  pane order (`ChartPane`, `PaneLayout`, `pricePaneIndex`).
- 2026-11-19: URL routing (`lib/routing/app_routes.dart`) restores the chart page after a web reload,
  see [legacy/web-route-restore.md](legacy/web-route-restore.md).
- 2026-11-20: moved from `docs/design/architecture.md` to `specs/architecture.md` and translated to
  English (`001-spec-kit-integration`); it is now the reference for every plan's Design Delta.
- 2026-11-21: localization (`003-i18n-language-setting`): strings layer `lib/l10n/` (`AppStrings`,
  `AppStringsZhHant`, `AppStringsEn`) instead of ARB files, because `flutter gen-l10n` output has
  analyzer issues with `material_ui`; `AppLanguage` setting (`language` key) chosen in the watchlist
  app bar menu; `ChartPane.label` and `CvdConfig.label` removed; `MarketDataException` carries
  `kind` / `detail` / `statusCode`; the language check classifies CJK with `tool/language_scan.dart`
  and the allow list of `002` is gone. See [003-i18n-language-setting](003-i18n-language-setting/plan.md).
- 2026-11-21: development guardrails (`004-dev-guardrails`), no app changes: a `UserPromptSubmit` hook adds
  a reply-language reminder to every turn and a `Stop` hook (`tool/reply_language.dart`) sends a final reply
  without Chinese prose back once, never blocking otherwise; `scripts/check.sh` ends with the assertion
  report (`tool/assertion_report.dart`, `.dev/logs/assertions-latest.log`), which lists assertions and test
  cases changed or removed and `skip:` markers added since the branch forked from `develop`, for review only,
  never failing the check. See [004-dev-guardrails](004-dev-guardrails/plan.md).
- 2026-11-23: live updates (`005-live-updates`): `MarketRepository.watchCandles()` / `watchPrices()` with
  `LiveEvent` (`LiveUpdate`, `LiveStatusChanged`, `LiveResumed`); `LiveConnection` (reconnect waits
  1 → 30 s, quiet replacement of a connection silent for 60 s, `LiveResumed` after every reconnect) over
  `package:web_socket`; Binance combined streams (`kline`, `miniTicker`); `CandleFeed` / `PriceFeed` own
  loading, buffering, catch-up and pausing (the screens' `_requestId` moved into `CandleFeed`);
  `CandleChart` resets its view only on `viewResetCount`, otherwise `ChartViewport.follow()`; the chart can
  be dragged past the newest candle into an empty area of at most half the width (negative offset);
  not-live indication `AppStrings.liveReconnecting`; `android/` committed (generated, `INTERNET` in the main
  manifest); development tool `scripts/emulator.sh` (the Linux SDK's emulator, under WSL through WSLg; `--wait` as the
  pre-launch task of the VS Code launch configuration "Android emulator (debug)"; `--windows` opens the
  Windows emulator for viewing only; reports missing parts, installs nothing) with `scripts/test_emulator.sh`
  run by `scripts/check.sh`; `scripts/android_device.sh` (physical device: check of the VS Code selection before
  F5, wireless pair / connect, USB attach through usbipd) with `scripts/test_android_device.sh`.
  See [005-live-updates](005-live-updates/plan.md).
- 2026-11-23: reply-language guardrails beyond the final reply (`006-reply-language-guards`), no app changes:
  a `PreToolUse` hook (`AskUserQuestion|Bash`) denies an English question with choices or Bash `description`
  once per identical input; a `PostToolUse` hook on every tool reads the transcript incrementally
  (`tool/transcript.dart`, offset and denied hashes in `.dev/hooks/<session_id>.json`) and reports English
  text and readable English thinking written since the last step; the `Stop` hook judges every text of the
  turn and falls back to the final reply when the transcript cannot be read. `scripts/check.sh` also ends with
  the lock file report (`tool/lock_report.dart`, `.dev/logs/lock-latest.log`): package versions in
  `pubspec.lock` against `HEAD` and whether `pubspec.yaml` changed, for review only. The dual design documents
  became permanent (constitution v1.1.0). See [006-reply-language-guards](006-reply-language-guards/plan.md).
- 2026-11-24: per-symbol settings and remembered views (`007-per-symbol-settings`): the eight indicator settings of
  `AppState` became one immutable `IndicatorSetup`; `AppState` holds a default setup, one own setup per symbol (copied from
  the default by `openSymbol()` on first open, so a later "make default" leaves it alone) and one `RememberedView` per
  `ChartKey` (symbol + interval); every indicator mutator takes the symbol first and writes only `setup.<SYMBOL>`; all
  intervals of a symbol share its setup. A view is stored as the number of candles shown plus either the empty area at the
  newest candle or the start time of the last candle in view (not an index, so new candles do not shift it);
  `ChartViewport.remember()` / `restore()` convert it, `CandleChart` applies `initialView` on every `viewResetCount` change
  (replacing 005's "keep the previous zoom on a load") and reports `onViewChanged` at the end of a gesture; `ChartScreen`
  ignores views reported while a load runs. The legacy indicator keys are read as the default setup until `defaultSetup`
  exists and are never written or deleted (a downgrade still finds them). The indicator sheet gained "Reset this chart"
  (`resetSymbol()`: default setup, all views of the symbol forgotten) and "Make default" (`makeDefault()`), each with a
  confirmation dialog. See [007-per-symbol-settings](007-per-symbol-settings/plan.md).
- 2026-11-24: watchlist change, sorting and groups (`008-watchlist-sort-groups`): each row shows the change since 00:00 UTC
  (`MarketRepository.fetchDayOpens()`, Binance `ticker/tradingDay` with `type=MINI` in chunks of 100, a rejected chunk asked
  again symbol by symbol; `PriceFeed` fetches the day opens after every price fetch, keeps them while retrying after 2, 4 and
  8 s, drops opens of an earlier day only after the third failed retry, and refetches shortly after every 00:00 UTC; the
  miniTicker stream of 005 is unchanged). Colours follow the value rounded to two decimals (`percentSign()`), so `0.00%` is
  neutral. Each list ("All" = the stored `watchlist`, or a group) has its own manual order and a lasting `ListSort`; the shown
  order is the pure `sortSymbols()`, which never rewrites the manual order; ties keep the manual order and missing values go
  last in both directions. While a finger is down on the list or it scrolls, a sorted list keeps the order shown last and
  re-sorts once on release. Groups (`WatchGroup`, ids `g<n>`) are separate lists switched by chips; a symbol may be in
  several; removing on "All" removes everywhere, in a group only there; adding while a group is shown adds to both. Group
  names are trimmed, at most 40 characters, unique ignoring case, and may not be "All" in any language. New keys
  `groups`, `listSorts`, `shownList`, each read on its own. See [008-watchlist-sort-groups](008-watchlist-sort-groups/plan.md).
- 2026-11-25: chart drawings and price alerts (`009-chart-drawings-alerts`): horizontal lines and trend lines on the price
  pane, per symbol (`drawings.<SYMBOL>`) and shared by its intervals; points are UTC moments and prices, not candle indexes,
  so they stay put across intervals, new candles and restarts. A pure `ChartFrame` maps price ↔ y and moment ↔ x
  (interpolated between candle starts, extrapolated by the interval before the first and after the newest candle) for the
  painter and the gestures alike (`CandleChartPainter.frame()`); drawings never change the price range. Without a tool the
  gestures are as before; a drag moves a drawing only when it starts on the selected one. Any line can carry one `Alert`
  ("once" or "every time"): the first live price off the level decides the watched side, which is stored, so a crossing
  during a disconnect or while the app was closed fires with the next price; "every time" fires at most once per 60 s.
  An app-wide `AlertMonitor` owned by `FinChartApp` (now stateful) keeps one `watchPrices` subscription for the symbols
  with waiting alerts and, unlike the feeds of 005, keeps it while the app is hidden; firings go to a `SnackBar` in front,
  to a system notification in the background, or wait for the app to come to the front without notification permission.
  System notifications use `flutter_local_notifications` 23 on Android and on the web (its version 23 supports the web
  through its own service worker, so the planned own `package:web` code was dropped); Android needs `compileSdk = 37`,
  core library desugaring and `POST_NOTIFICATIONS`. Alert list page `/alerts` (`AlertsRoute`). See
  [009-chart-drawings-alerts](009-chart-drawings-alerts/plan.md).
- 2026-11-25: Dart edit order guard (`010-dart-edit-order-guard`): a `PreToolUse` hook on `Edit|Write`
  (`pre_edit_guard.sh` → `tool/edit_guard.dart --hook pre-edit`) refuses a change of a `.dart` file when an earlier
  `tool_use` of the same assistant message (same `message.id` in the transcript, read from the end) changes the same file,
  so an import or definition is always analyzed before the edit that uses it; stateless, unreadable input passes,
  sidechain calls are ignored. The post-edit analyzer hook passes the five "not used yet" warnings (`unused_import`,
  `unused_element`, `unused_field`, `unused_local_variable`, `unused_element_parameter`) as additional context instead
  of blocking (`--analyzer-verdict`, only when the analyzer reported issues); `scripts/check.sh` keeps requiring zero
  issues. The VS Code workspace settings set `remote.restoreForwardedPorts: false`, so a window reload drops the ports
  Dart-Code forwarded for earlier debug sessions. See [010-dart-edit-order-guard](010-dart-edit-order-guard/plan.md).
- 2026-11-26: Fibonacci retracements and text notes (`011-fibonacci-text-drawings`): two more drawing kinds per symbol.
  A sealed `LineDrawing` between `Drawing` and the two line kinds holds the alert, so only lines carry alerts by type
  (`Drawing.alert` stays a getter, null for the new kinds; `alertLevel()`, `AppState.alertDrawings` and the alert
  mutators take lines only). `FibRetracement` keeps its two points in the order set (level 1 at the first, level 0 at
  the second) and derives eleven levels (0 … 1 and the extensions 1.618 … 4.618), leaving out levels at zero or below;
  it is placed with the two taps of the trend line (shared `_pendingStart`, a preview of all levels). `TextNote` is an
  anchor and a text of at most 100 user-perceived characters (`package:characters`, now a direct dependency, counted
  like the text field); it is placed and edited through `_NoteDialog` on the chart page (`onPlaceNote`, `drawing-edit`).
  A note's box comes from `ChartFrame.noteRect()` with a `noteSize` function from the painter, so painting and hit tests
  share it. Level labels and notes are laid out through a bounded label cache in the painter: without it 50 Fibonacci
  retracements cost +4.5 ms per paint (over SC-002's 2 ms), with it +0.6 ms. New entry types `fib` and `text` in
  `drawings.<SYMBOL>`; older builds skip them. See [011-fibonacci-text-drawings](011-fibonacci-text-drawings/plan.md).
- 2026-11-27: MVRV Z-Score sub-pane (`012-mvrv-zscore`): a second data source behind its own interface,
  `OnChainRepository` (`CoinMetricsRepository`, Coin Metrics Community API without a key: catalog of assets with
  `CapMVRVCur`, whole daily history per asset in one request, `next_page_url` followed only on its own service and at
  most 10 pages), rather than a `MarketRepository` method: the principle "screens never call HTTP directly" now reads
  "through a repository interface". The Z-Score is computed in the app (`mvrvZScore()`, Welford: standard deviation of
  the market value over every day up to each day). An app-wide `MvrvFeed` owned by `FinChartApp` loads the catalog once
  per run and one series per asset shared by every chart, refetches hourly only while yesterday's (UTC) value is
  missing, and is never awaited by the chart. Candles take their UTC day's value; weekly candles the latest published
  day of their seven days; a candle after the latest published day shows that day's value and date in the legend
  (FR-011). Zones: below 0 for every asset, above 7 for BTC only. Unsupported assets (not in the catalog, decided by
  `baseAssetOf()`) get a disabled switch with a reason and are never requested. `MvrvConfig` lives in `IndicatorSetup`
  and `ChartPane.mvrv` is appended to older pane orders. See [012-mvrv-zscore](012-mvrv-zscore/plan.md).
- 2026-11-28: integration tests (`014-integration-tests`, constitution 2.0.0 "every test automated"; 2.1.0 makes the
  run before every merge into `develop` and `main` permanent):
  `scripts/integration_test.sh` runs `integration_test/device_test.dart` on the Android emulator (`flutter test
  --no-uninstall`, never without it: the default uninstall deleted the owner's app data in the first spike) and
  `integration_test/web_test.dart` in headless Chrome (`flutter drive` with chromedriver on a free port and
  `--chrome-binary=scripts/integration_chrome.sh`, which drops the `--disable-notifications` that `flutter drive`
  hard-codes). Groups `notifier-device` / `notifier-web` (the notification plugin wrapper, read back from the system),
  `market` (Binance HTTP and WebSocket), `onchain` (Coin Metrics) and `app` (platform selectors, the app against the
  real services), each with negative controls. In the browser every case is a `testWidgets` (`integrationTest()`),
  because the binding records only widget tests, and the summary travels to the driver as report data. The script
  guards the owner's `flutter.` preferences (tests use the `itest.` prefix, exit 7), holds `.dev/integration.lock`
  (never inherited by the processes it starts) and enforces a time budget (600 s, 900 s after a boot, exit 6). The
  `pre-commit` hook runs it after `scripts/check.sh` on merges into `develop` and `main`; its script tests and the hook
  tests use fakes. The emulator renders with `-gpu host` under WSL (`swiftshader_indirect` crashed while drawing
  charts). The web run found the 015 bug. See [014-integration-tests](014-integration-tests/plan.md).
- 2026-11-28: day opens on the web with an unknown symbol (`015-fix-web-day-opens`, bug fix): Binance answers a
  `ticker/tradingDay` chunk with an unknown symbol with a 400 that lacks the cross-origin header, so a browser reports a
  failed fetch and 008's per-symbol fallback never ran. `BinanceRepository(opaqueRejections:)` (default `kIsWeb`) treats
  a chunk's network error as a possible rejection: once a request of the fetch has succeeded, or `GET /api/v3/ping`
  (which carries the header) does, the chunk is asked symbol by symbol and every symbol that still fails is left out;
  when the ping fails too, the network error is thrown as before. Android keeps the 008 behaviour; with known symbols
  only no request is added. See [015-fix-web-day-opens](015-fix-web-day-opens/plan.md).
- 2026-11-28: reply-language hooks catch Japanese and mostly English text (`016-fix-reply-kana`, bug fix): any Han
  ideograph used to make prose Chinese, so Japanese (kanji with kana, three times in visible thinking) and English
  sentences with one or two Chinese words passed. `replyVerdict()` now sends back prose with a kana letter
  (`japanese`, checked first) and prose with Han ideographs whose Latin letters reach the minimum, are at least 5 times
  the Han ideographs and include at least 3 English function words (`mostlyEnglish`); both rules were calibrated on
  the local session transcripts (every recorded drift caught, 0 false send-backs). All four guards use the verdict, so
  only their texts gained the cause; English cases keep their texts. `--calibrate <transcript>...` repeats the
  measurement (counts and block ids only, never text). See [016-fix-reply-kana](016-fix-reply-kana/plan.md).
- 2026-11-28: drawing colour and size (`013-drawing-color-size`): every drawing carries a `DrawingStyle` (one of 9
  offered colours, the drawing blue first, and a size step 0–3: line widths 1.2 / 2 / 3 / 4, note text sizes 10 / 12 /
  14 / 18); the defaults are the earlier look, so stored drawings are unchanged and `style` is written only when it
  differs. The `drawing-style` action of a selected drawing opens a sheet whose choices apply at once; choosing a tool
  clears the selection. `AppState` remembers the style last chosen per kind app-wide (`drawingStyles`) and gives it to
  new drawings and to the preview (`CandleChart.newDrawingStyle`). The painter takes colour, width and dash from one
  helper, `strokeOf()`: a waiting alert now dashes the line in its own colour instead of turning it amber (a deliberate
  change from 009); the amber axis mark stays, and a horizontal line's axis price box takes the line's colour with
  black or white text by `labelTextOn()`. See [013-drawing-color-size](013-drawing-color-size/plan.md).
- 2026-11-29: coin and source icons (`017-market-sources-icons`, first part of more market sources; the sources follow
  in 018): a third external service, accepted by the owner: the MIT-licensed web3icons set from the jsDelivr CDN at the
  pinned npm version 4.0.61, "background" variant (the coin's mark on its brand colour, clipped to a circle). The npm
  package ships each icon as an ES module, so `svgFromModule()` takes the single-quoted SVG literal out and accepts
  nothing else (the GitHub mirror with plain SVGs exceeds jsDelivr's 50 MB limit). New package `flutter_svg` (it moves
  the transitive `xml` to 7.0.1). An app-wide `CoinIconFeed` owned by `FinChartApp` (like `MvrvFeed`) reads
  `coinIcon.<COIN>` first, else downloads once per coin (4 at once), stores only an SVG of at most 32 KB that
  `flutter_svg` compiles (`renders()`), records misses in `coinIconMisses` and asks again only after 24 h; a failed
  storage write keeps the icon for the run. `CoinAvatar` shows the icon or a letter badge (`badgeColor()`: FNV-1a over
  `IndicatorConfig.palette`, `textColorOn()` moved out of the painter) at a fixed size, overlays the bundled source icon
  in lists and search, rebuilds only for its own coin and keeps the picture and letters out of semantics; the chart
  title names the source as is and the translated market kind (`MarketSource`, `MarketKind`, `listingOf()`: Binance
  spot for every symbol until 018). The compiled SVG cache is raised to 256. SC-001 became an absolute budget per row
  (1 ms to build or scroll a row with its icon instead of its badge; live updates within 10 %) after the relative 10 %
  failed beside the other test files, with the owner's approval; the cost is `flutter_svg` drawing, the feed adds
  nothing measurable. New integration group `icons`. See [017-market-sources-icons](017-market-sources-icons/plan.md).
