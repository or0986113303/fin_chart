# Architecture

- Describes: `develop` (after Delta/CVD, pane order, URL routing, localization, live updates, per-symbol settings and
  more market sources (018) were merged)
- Status: Implemented (written after the fact)

## Background and Goals

A Flutter market chart app (Android, Web) whose interaction model follows the TradingView mobile
app: watchlist → chart → indicators. Market data comes from six markets of four sources, all public and key-free (018):
Binance spot, Bybit spot and perpetual, Hyperliquid spot and perpetual, and Coinbase spot, each through its REST API
(loads) and its WebSocket streams (live updates of the newest candle and the prices); every watchlist entry, chart,
setup, drawing and alert belongs to one listing (market + symbol). Daily on-chain values for the MVRV Z-Score (012) and
the daily USDT / USDC issuance and redemption (024) come from the key-free Coin Metrics Community API.
This document describes the current overall structure and is the reference for every plan's
Design Delta. When a feature changes a component, flow or class drawn here, update this document
on the same branch.

## Design Principles

| Principle | Approach | Reason |
| --- | --- | --- |
| Indicators separate from UI | Indicators are pure functions in `lib/indicators/` that return a `List<double?>` as long as the input | Independent of Flutter and directly unit-testable; the chart only draws |
| Replaceable data sources | Screens only know repository interfaces: `MarketRepository` for candles and prices (one per market, reached through `MarketHub`, 018), `OnChainRepository` for daily on-chain values (012) | Tests use `FakeRepository` / `FakeOnChainRepository`; a new market is a `MarketRepository` implementation plus a `Market` value (and its source icon), without changing screens (restated by 018); a new on-chain source only adds an implementation |
| Listings, not symbols | Every entry is a listing key: the bare symbol for Binance spot (as stored by earlier versions), `<market id>:<symbol>` for the others (`Listing.parse()` / `key`); `AppState`, feeds, routes and stored keys hold listing keys in the places that held symbols; repositories speak source symbols, and each feed translates per market both ways (018) | The same pair on two sources is two entries that share nothing; data of earlier versions are Binance spot keys as they are, so no migration exists |
| No state management package | `AppState` (`ChangeNotifier`) is passed down through constructors; screens listen with `ListenableBuilder` | Few dependencies, obvious data flow |
| Settings saved on change | `AppState` validates → updates → `notifyListeners()` → `SettingsStore` | Restored when the app reopens; corrupt data falls back to defaults |
| Closed set of sub-pane types | `SubPane` is a sealed class; orderable panes are listed in the `ChartPane` enum | When a sub-pane is added, the analyzer points out every `switch` that misses it |
| Layout separate from painting | `PaneLayout` only computes pane positions (from each sub-pane's share of the plot height, 028) and is shared by `CandleChart` (legends, border hits) and `CandleChartPainter` | Legends and panes cannot drift apart; testable on its own |
| UI text from a strings layer | Every user-visible text is a member of the abstract `AppStrings` (`lib/l10n/`), implemented by `AppStringsZhHant` (default) and `AppStringsEn`; widgets read `AppStrings.of(context)`; models and data carry no display text (`AppStrings.paneName()`, `cvdLabel()`, `errorText()`) | A text missing in one language is an analyzer error; the language follows only `AppState.language`, never the device; no generated code or new packages |
| Live data through the repository | `MarketRepository.watchCandles()` / `watchPrices()` return `Stream<LiveEvent<T>>` (sealed: `LiveUpdate`, `LiveStatusChanged`, `LiveResumed`); `LiveConnection` turns a connect function into a reconnecting stream; a source without live data returns `Stream.empty()` | Pages do not know WebSockets; tests drive live data, loss and recovery with `StreamController`s in `FakeRepository` |
| Page data in feeds | `CandleFeed` / `PriceFeed` (`ChangeNotifier`, one per page, `lib/state/`) open the live stream before every fetch, buffer updates during the fetch and merge them by start time (`mergeCandle()`), catch up on `LiveResumed`, pause while the page is not visible | No gaps between a fetch and the stream; the rules are unit-tested without widgets; screens only listen and forward user and lifecycle events |
| One market fails alone | `PriceFeed` and `AlertMonitor` keep one fetch, one stream and one day-open loop per market in use, with its own status, error and retries (`statusOf()` / `errorOf()`); a repository of a market not offered is an `UnavailableMarketRepository`, never another market's (018) | A failing or reconnecting source changes only its own rows, search results, charts and alerts |
| View reset only on loads | `CandleChart` resets zoom, scroll and crosshair only when `viewResetCount` changes, to the remembered view of the chart (`initialView`, applied with the pure `ChartViewport.restore()`) or the default view; other list changes go through the pure `ChartViewport.follow()` | Live updates and catch-ups never move what the user is looking at |
| Settings per symbol, views per chart | `AppState` holds a default `IndicatorSetup`, one own setup per symbol (copied from the default when the symbol is first opened) and one `RememberedView` per chart (`ChartKey` = symbol + interval); every indicator mutator takes the symbol first. A view is stored by its last candle's start time, not by an index | Each market keeps its own indicators; a chart comes back the way it was left, even after new candles formed; an unreadable key affects only its own symbol or chart |
| Automated verification only | Every requirement is verified by a test that runs without a person: unit and widget tests under `flutter test`, and for code `flutter test` cannot reach (the notification plugin, the real services, platform selectors) thin wrappers covered by `integration_test` groups on the Android emulator and in headless Chrome (`scripts/integration_test.sh`, 014), run with every other check item by the pre-commit hook for every commit that changes code (020, 021: a commit
that changes only `.md` documents runs the items that check documents, `language` and `consistency`, and carries the
parent tree's recorded successes of the others; when the kind cannot be trusted every item runs, and GitHub always runs
every item); the results are reported to GitHub as `local/<item>`, GitHub runs the items it can as `ci/<item>`, and protected `develop` / `main` accept only pull requests whose required checks are green; the GitHub side is verified by scripts (`github-settings`, `verify_pr_checks.sh`) | A check that needs a person is skipped sooner or later; negative controls prove each integration test can fail; the owner's app data on the emulator is guarded; one item list (`scripts/check_items.sh`) keeps the local run, the workflow, the reports and the protection in step |
| Chinese only in the text resource | `scripts/check_language.sh` classifies CJK in Dart files with `tool/language_scan.dart` (comment / text / code); only text (string literal content) in `lib/l10n/app_strings_zh_hant.dart` passes | The repository stays English-only without an allow list; comments and code in the resource are still checked |

## Component Diagram

Solid arrows mean "uses / calls"; dotted arrows mean "creates and passes in".

```mermaid
flowchart TB
  subgraph entry["entry point"]
    main["main()"]
    app["FinChartApp (stateful)<br/>named routes, initial stack, MarketHub of the offered markets (018),<br/>owns AlertMonitor, MvrvFeed, StablecoinFeed (024), HoldersFeed (029) and CoinIconFeed, SnackBar of firings, lifecycle,<br/>licence notices (addAppLicenses), appVersion from the FIN_CHART_VERSION define (030)"]
  end

  subgraph routingLayer["routing"]
    routes["AppRoute<br/>HomeRoute / ChartRoute / AlertsRoute"]
  end

  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>one list (All or a group): chips, sort menu, row menu,<br/>change %, order held under a finger;<br/>perpetual mark, not-live mark per market (018);<br/>menu: language, About (version or development build, licences; 030)"]
    search["SymbolSearchScreen<br/>catalogs of every market at once, source / kind chips,<br/>failure notice and retry per market (018)"]
    chart["ChartScreen<br/>interval switch, indicator calculation, sub-panes in order,<br/>drawing tools (line, trend, Fibonacci, text), selection,<br/>alert sheet (lines), note dialog (notes),<br/>style sheet (colour, size; 013)"]
    alertsScr["AlertsScreen<br/>every alert of every listing (titled with listingTitle()), switch, menu,<br/>notifications banner"]
  end

  subgraph widgetLayer["widgets"]
    cc["CandleChart<br/>gestures, legends; drawing tool, place / select / move,<br/>preview in newDrawingStyle (013)"]
    frame["ChartFrame (pure)<br/>price ↔ y, moment ↔ x, noteRect(), hitDrawing()<br/>(vertical lines in every pane, 026), slotStartAt() / inPlot() (026);<br/>fitted or moved price range (priceRange, 022)"]
    pricePan["PriceRange / movePriceRange() / PricePan (pure, 022)<br/>vertical drag past 10 px, limits at 0 and 10 × the highest high"]
    layout["PaneLayout<br/>pane positions from sub-pane shares (028), borderAt()"]
    paneHeights["PaneHeights / resolveSubShares() / resizeBorder() (pure, 028)<br/>app-wide share per sub-pane kind, limits 30-90 % / 8-50 %"]
    viewport["ChartViewport (pure)<br/>zoom, scroll, empty area, follow"]
    painter["CandleChartPainter<br/>price pane + bands + sub-panes + drawings,<br/>label layout cache, note box sizes,<br/>strokeOf(): colour, width, dash per drawing (013);<br/>moon phase marks under the candles, moonMarks() (023);<br/>dashed date lines through every pane, dateLines() (025)"]
    sheet["IndicatorSheet<br/>settings of one symbol, pane order, reset, make default;<br/>the app-wide moon phase (023) and date line (025) switches"]
    avatar["CoinAvatar (017)<br/>coin icon or letter badge at a fixed size,<br/>source mark at the bottom-right (lists, search);<br/>rebuilds only for its own coin"]
  end

  subgraph l10nLayer["l10n (strings layer)"]
    strings["AppStrings<br/>of(context), delegate, appLocale()"]
    zhHant["AppStringsZhHant<br/>(text resource)"]
    en["AppStringsEn"]
  end

  subgraph stateLayer["state"]
    appState["AppState<br/>watchlist, groups, sort per list, shown list,<br/>default setup, setup per symbol, view per chart,<br/>drawings, remembered style per drawing kind (013),<br/>moon phase marks on / off, app-wide (023),<br/>date lines on / off, app-wide (025),<br/>pane heights per sub-pane kind, app-wide (028)"]
    candleFeed["CandleFeed<br/>chart: load, live, catch up, pause"]
    priceFeed["PriceFeed<br/>watchlist prices per market (018): fetch, live, pause;<br/>day opens of rows without one (retry 2/4/8 s, midnight timer), changes;<br/>statusOf() / errorOf() per market"]
    monitor["AlertMonitor<br/>one live price stream per market with waiting alerts,<br/>source symbols back to listing keys;<br/>never paused; firings in front / notification / queue"]
    mvrvFeed["MvrvFeed (app-wide)<br/>catalog once per run, one series per asset,<br/>hourly refetch while yesterday is missing, retry"]
    stableFeed["StablecoinFeed (app-wide, 024)<br/>one series of both coins per run, shared loads,<br/>hourly reload while a coin lacks yesterday, retry"]
    holdersFeed["HoldersFeed (app-wide, 029)<br/>one series per coin and form, stored days first,<br/>refresh from the newest day minus 7 when due (hourly at most),<br/>budget 6 an hour / 12 a day across restarts, retry"]
    iconFeed["CoinIconFeed (app-wide, 017)<br/>store first, else one download per coin, 4 at once,<br/>miss retried after 24 h, renders() check, never awaited"]
  end

  subgraph dataLayer["data"]
    hub["MarketHub (018)<br/>one MarketRepository per Market;<br/>UnavailableMarketRepository for a market not offered"]
    repo["MarketRepository<br/>(interface)"]
    bin["BinanceRepository"]
    bybitRepo["BybitRepository (018)<br/>spot / linear: tickers, kline,<br/>day opens per symbol (4 at once)"]
    hlRepo["HyperliquidRepository (018)<br/>spot / perpetual: POST info (meta, spotMeta, allMids, candleSnapshot),<br/>mid prices, catalog before subscribing, 2 day opens at once"]
    cbRepo["CoinbaseRepository (018)<br/>Exchange API REST (products, stats, candles in 300-candle windows,<br/>4h from hours, 1w from days); live candles folded from trades"]
    liveConn["LiveConnection<br/>reconnect, backoff, silence;<br/>subscribe messages and keep-alive (018)"]
    streamParse["binance_stream<br/>stream URI, message parsers"]
    otherStreams["bybit_stream / hyperliquid_stream / coinbase_stream (018)<br/>subscribe messages, pings, message parsers"]
    tradeCandle["trade_candle (pure, 018)<br/>foldTrade(), periodStart() (weeks from Monday)"]
    merge["candle_merge (pure)"]
    store["SettingsStore"]
    notifier["AlertNotifier<br/>PluginAlertNotifier (web, Android) / Unsupported"]
    onChainRepo["OnChainRepository<br/>(interface)"]
    coinMetrics["CoinMetricsRepository<br/>catalog, whole history per asset,<br/>stablecoin creation and supply of usdt / usdc (024),<br/>next_page_url on its own service only"]
    holderRepo["HolderSupplyRepository (interface) /<br/>BGeometricsRepository (029)<br/>keyless, hodl-waves-supply, six coins-addr-* series,<br/>eth-active-1y × eth-supply; requestCount() per load"]
    iconRepo["CoinIconRepository (interface) /<br/>JsDelivrCoinIconRepository (017)<br/>pinned web3icons module, svgFromModule(), 404 = none"]
  end

  subgraph indicatorLayer["indicators (pure functions)"]
    ma["sma / ema / movingAverage"]
    bb["bollinger"]
    rsiF["rsi"]
    macdF["macd"]
    vd["volumeDelta / cumulativeDelta"]
    mvrvF["mvrvZScore / mvrvForCandles /<br/>mvrvAxisRange / mvrvLatest"]
    stableF["stablecoinForCandles / stablecoinLatest /<br/>stablecoinBars / stablecoinAxisRange (024)"]
    holderF["holderSupplyForCandles / holderAxisRange (029)"]
  end

  subgraph modelLayer["models"]
    candle["Candle"]
    configs["IndicatorConfig / BollingerConfig / VolumeConfig<br/>DeltaConfig / CvdConfig / RsiConfig / MacdConfig / MvrvConfig<br/>StablecoinConfig (form issued / redeemed or net, 024)<br/>HolderSupplyConfig (form holding time or balance, 029)"]
    mvrvDayM["MvrvDay / baseAssetOf() (pure)<br/>market and realized value of one UTC day"]
    stableM["Stablecoin / StablecoinSupplyRow / StablecoinFlow,<br/>stablecoinFlows() (pure, 024)<br/>issued = creation, redeemed = max(0, creation − supply change)"]
    holderM["HolderCoin / HolderForm / HolderGroup / HolderDay / HolderSeries (pure, 029)<br/>BTC both forms, ETH holding time only; merge(), versioned JSON"]
    order["ChartPane (pane order)"]
    lang["AppLanguage<br/>zh-Hant / en"]
    setupM["IndicatorSetup<br/>all indicator settings of one symbol, versioned JSON"]
    viewM["ChartKey / RememberedView<br/>zoom and last candle time of one chart"]
    dayOpenM["DayOpen / dayChangePercent (pure)<br/>open of the UTC day"]
    sortM["ListSort / sortSymbols (pure)<br/>manual or name / price / change"]
    groupM["ListId / WatchGroup / validateGroupName (pure)<br/>All or one group"]
    drawingM["Drawing: LineDrawing (HorizontalLine / TrendLine),<br/>FibRetracement, TextNote, VerticalLine (026), ChartPoint (pure)<br/>moments and prices, nextDrawingId();<br/>DrawingStyle / DrawingKind (colour, size step; 013)"]
    alertM["Alert, alertLevel() / evaluateAlert() (pure)<br/>once / every time, watched side"]
    sourceM["MarketSource (binance, bybit, hyperliquid, coinbase) / MarketKind (pure, 017)<br/>coinOf(), badgeLetters(), badgeColor() (FNV-1a)"]
    listingM["Market / Listing (pure, 018)<br/>listing key, parse(), of(), coin per market, iconCoinOf()"]
    moonM["MoonPhase / MoonPhaseEvent, moonPhaseEvents() / moonPhaseIn() (pure, 023)<br/>new and full moons in UTC: Meeus ch. 49 minus ΔT, on the device"]
    periodM["DatePeriod, datePeriodFor() / periodStarts() (pure, 025)<br/>UTC day, Monday week, month, year starts by calendar arithmetic"]
  end

  subgraph devChecks["development checks (not part of the app)"]
    scan["tool/language_scan.dart<br/>CJK as comment / text / code"]
    checkLang["scripts/check_language.sh"]
    check["scripts/check.sh<br/>every local item, integration tests included;<br/>results recorded by tree (020);<br/>items chosen by the kind of change, carried successes;<br/>consistency item over test/consistency/ (021)"]
    checkItems["scripts/check_items.sh<br/>the item list: where each runs, what GitHub requires (020)"]
    reportSh["scripts/report_checks.sh<br/>local/&lt;item&gt; statuses once GitHub has the commit (020)"]
    verifySh["scripts/verify_pr_checks.sh + tool/verify_checks.dart<br/>contexts, timing, blocked state on GitHub (020)"]
    protectSh["scripts/github_protection.sh<br/>protection of develop / main; github-settings item (020)"]
    auditSh["scripts/publish_audit.sh<br/>secrets and addresses in every ref (020)"]
    reportTest["scripts/test_check_report.sh<br/>fake gh, throwaway repositories (020)"]
    releaseSh["scripts/release.sh (030)<br/>propose / publish / decline / pending / check;<br/>APK from the merge commit, draft first; github-releases item"]
    releaseTool["tool/release_plan.dart (030)<br/>version rule, features from specs/, notes, validation (pure)"]
    releaseTest["scripts/test_release.sh (030)<br/>fake gh / flutter / aapt2 / apksigner, throwaway repositories"]
    startHook[("Claude Code SessionStart hook<br/>session_start.sh")]
    prePush[("git pre-push (020)")]
    ghChecks[("GitHub: checks.yml ci/&lt;item&gt;, session-log.yml,<br/>commit statuses, branch protection (020)")]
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
    itEntries["integration_test/device_test.dart, web_test.dart<br/>groups notifier-device / notifier-web / market / onchain / icons / app /<br/>bybit / hyperliquid / coinbase (018)"]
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
  bybitApi[("Bybit (018)<br/>api.bybit.com, stream.bybit.com")]
  hlApi[("Hyperliquid (018)<br/>api.hyperliquid.xyz/info, /ws")]
  cbApi[("Coinbase (018)<br/>api.exchange.coinbase.com,<br/>advanced-trade-ws.coinbase.com")]
  coinMetricsApi[("Coin Metrics Community API<br/>community-api.coinmetrics.io")]
  bgeoApi[("BGeometrics (029)<br/>api.bitcoin-data.com, no key,<br/>10 an hour / 15 a day per address")]
  prefs[("SharedPreferences")]

  main -.-> appState
  main -.-> bin
  main -. "markets" .-> bybitRepo
  main -.-> hlRepo
  main -.-> cbRepo
  main --> app
  app -.-> hub
  app --> routes
  app --> watch
  app --> chart
  watch --> search
  watch -- "pushNamed(/chart/KEY)" --> routes
  chart --> routes
  browser[("browser address bar<br/>/#/chart/SYMBOL?interval= (Binance spot),<br/>/#/chart/market-id/SYMBOL?interval= (018)")]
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
  priceFeed -- "per market: Listing.symbol out, listing keys back" --> hub
  monitor -- "per market" --> hub
  search -- "fetchPrices() of every market" --> hub
  chart -- "repositoryOf(listing.market)" --> hub
  hub --> repo
  priceFeed --> listingM
  monitor --> listingM
  appState -- "addSymbol(): Listing.parse()" --> listingM
  routes --> listingM
  listingM --> sourceM
  candleFeed -- "source symbol" --> repo
  candleFeed --> merge
  bin -. implements .-> repo
  bybitRepo -. implements .-> repo
  hlRepo -. implements .-> repo
  cbRepo -. implements .-> repo
  bin --> binance
  bin --> liveConn
  bin --> streamParse
  liveConn --> binanceWs
  bin --> candle
  bybitRepo --> otherStreams
  hlRepo --> otherStreams
  cbRepo --> otherStreams
  bybitRepo --> liveConn
  hlRepo --> liveConn
  cbRepo --> liveConn
  cbRepo --> tradeCandle
  bybitRepo --> bybitApi
  hlRepo --> hlApi
  cbRepo --> cbApi

  app --> alertsScr
  app --> monitor
  app -.-> notifier
  alertsScr -- "alertDrawings, setAlert(), deleteAlert()" --> appState
  alertsScr -- "ensurePermission(), requestPermission()" --> monitor
  chart -- "addDrawing(), updateDrawing(), removeDrawing(), setAlert(),<br/>setDrawingStyle(), drawingStyleFor()" --> appState
  chart -- "ensurePermission()" --> monitor
  watch -- "pushNamed(/alerts)" --> routes
  monitor -- "watchPrices(source symbols with waiting alerts), per market" --> repo
  monitor -- "updateAlert()" --> appState
  monitor --> alertM
  monitor -- "show() while hidden" --> notifier
  notifier --> plugin[("flutter_local_notifications<br/>Android channel / browser service worker")]
  cc --> frame
  painter --> frame
  painter -- "marks of the visible span (023)" --> moonM
  painter -- "period starts of the visible span (025)" --> periodM
  cc -- "phase of the crosshair candle (legend, 023)" --> moonM
  cc -- "moved range (view state, never stored)" --> pricePan
  frame --> pricePan
  cc -- "border drag: resolveSubShares(), resizeBorder() (028)" --> paneHeights
  appState -- "paneHeights, app-wide (028)" --> paneHeights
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
  app -.-> stableFeed
  chart -- "ensure(), state, retry(); never awaited (024)" --> stableFeed
  stableFeed --> onChainRepo
  stableFeed --> stableM
  coinMetrics --> stableM
  chart --> stableF
  painter -- "stablecoinBars(), stablecoinAxisRange()" --> stableF
  stableF --> stableM
  main -.-> holderRepo
  app -.-> holdersFeed
  chart -- "ensure(coin, form), stateOf(), retry(); never awaited (029)" --> holdersFeed
  holdersFeed --> holderRepo
  holdersFeed -- "holders.coin.form, holdersRequests, holdersAttempts" --> store
  holdersFeed --> holderM
  holderRepo --> bgeoApi
  chart --> holderF
  painter -- "holderAxisRange()" --> holderF
  holderF --> holderM
  main -.-> iconRepo
  app -.-> iconFeed
  watch --> avatar
  search --> avatar
  chart --> avatar
  chart -- "Listing.parse(): source line" --> listingM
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
  preCommit -- "every commit and merge: committed and parent trees handed over, git variables unset" --> check
  check -- "the local items" --> checkItems
  check -- "integration-device / integration-web items" --> itSh
  check -- "github-settings item" --> protectSh
  check --> reportTest
  reportTest --> reportSh
  prePush -- "detached, every push" --> reportSh
  reportSh -- "gh api statuses" --> ghChecks
  reportSh -- "detached" --> verifySh
  verifySh -- "gh pr list, statuses, check runs" --> ghChecks
  protectSh -- "gh api protection, from --required" --> ghChecks
  ghChecks -- "matrix from --ci-json, scripts/check.sh --only" --> checkItems
  auditSh -. "before publishing (020)" .-> ghChecks
  check -- "github-releases item (030)" --> releaseSh
  check -- "release-script-tests item (030)" --> releaseTest
  releaseTest --> releaseSh
  releaseSh --> releaseTool
  releaseSh -- "gh pr / release, tags (draft → published), decision comments" --> ghChecks
  startHook -- "pending, 10 s limit (030)" --> releaseSh
  itSh -- "--wait" --> emuSh
  itSh -- "flutter test --no-uninstall / flutter drive" --> itEntries
  itSh -- "--chrome-binary" --> itChrome
  itEntries -. "real services" .-> binance
  itEntries -. "real services" .-> coinMetricsApi
  itEntries -. "real service (group holders, web only, one request)" .-> bgeoApi
  itEntries -. "real services (groups bybit / hyperliquid / coinbase)" .-> bybitApi
  itEntries -. "real services" .-> hlApi
  itEntries -. "real services" .-> cbApi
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
  participant R as MarketRepository (one per market)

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
  M->>W: runApp(FinChartApp(state, BinanceRepository(), markets: Bybit ×2, Hyperliquid ×2, Coinbase))
  Note over W: FinChartApp builds the MarketHub of the six markets (018);<br/>MaterialApp.locale = appLocale(state.language),<br/>AppStrings.delegate + GlobalMaterialLocalizations.delegates
  Note over M: FinChartApp creates the AlertMonitor: per market it subscribes watchPrices(source symbols of the<br/>listings with a waiting alert) (none when there are none) and stays subscribed while the app is hidden (009, 018)
  W->>AS: read watchlist (listing keys; ListenableBuilder, listener)
  W->>PF: setSymbols(watchlist)
  Note over PF: keys grouped by market (Listing.parse); the steps below run per market in use,<br/>each with its own status, error and retries; a market whose listings did not change is left alone
  PF->>R: watchPrices(source symbols) (live stream first)
  PF->>R: fetchPrices()
  R-->>PF: Map source symbol → price, or MarketDataException (errorOf(market))
  Note over PF: source symbols turned back into listing keys of that market, others dropped;<br/>prices = fetched ∪ buffered live prices
  PF->>R: fetchDayOpens(rows without an open of today) (also after a failed price fetch)
  R-->>PF: Map source symbol → DayOpen, or MarketDataException
  Note over R: Binance: ticker/tradingDay, chunks of 100, a rejected chunk asked symbol by symbol (in the browser a<br/>rejection arrives as a network error, so a ping tells it from an outage, 015); Bybit, Hyperliquid, Coinbase:<br/>the daily candle from 00:00 UTC per symbol (4, 2 and 4 at once)
  alt failure, or rows still missing after an answer
    Note over PF: known opens kept and merged; the missing rows retried after 2, 4, 8 s;<br/>after the third retry, opens not for today are dropped ("—")
  end
  Note over PF: a timer to the next 00:00 UTC + 1 s fetches every row's day open again
  R-->>PF: LiveUpdate(PriceUpdate) ... (Binance miniTicker, Bybit tickers, Hyperliquid allMids, Coinbase ticker)
  R-->>PF: LiveStatusChanged(reconnecting) of one market → statusOf(market)
  PF-->>W: notifyListeners() → rows show formatPrice(price) and<br/>formatPercent(dayChangePercent(price, dayOpen)) in the rising / falling / neutral colour;<br/>rows of a reconnecting market show row-offline-KEY, the app bar live-offline
```

The watchlist is live only while its route is current and the app is visible
(`ModalRoute.isCurrentOf`, `AppLifecycleListener`): a chart or the symbol search on top pauses the feed
(`pause()` cancels the stream, the day-open retries and the midnight timer), coming back resumes it and
fetches again. A watchlist change resubscribes only the markets whose listings changed. A failed day-open fetch never
sets `errorOf(market)` (the banners are only for prices: one `prices-error-<market id>` per failing market, naming it
with `marketName()` and its own error, whose retry calls `refreshMarket(market)`); refresh, resume and
reconnect catch-up start a fresh attempt with three retries. Hyperliquid prices are mid prices (`allMids`): it publishes
no last traded price for all pairs at once (018).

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
  A0["Tap a watchlist row"] --> A1["pushNamed(ChartRoute(key).location)<br/>/chart/SYMBOL (Binance spot) or /chart/market-id/SYMBOL (018)<br/>the URL follows"]
  R0["Reload or open a chart URL directly"] --> R1["AppRoute.parse(defaultRouteName)<br/>initial stack: home + chart; an invalid market or symbol → home"]
  A1 --> A["onGenerateRoute → ChartScreen(key, initialInterval)"]
  R1 --> A
  A --> B0["ChartScreen.initState(): AppState.openSymbol(key)<br/>first open: own copy of defaultSetup (no notification)"]
  B0 --> B1["Listing.parse(key) → hub.repositoryOf(market) and the source symbol<br/>(unparsable key: UnavailableMarketRepository)"]
  B1 --> B["CandleFeed.start()"]
  B --> S["subscribe watchCandles(source symbol, interval)"]
  S --> C["load: id = ++requestId, buffering, loading = true (progress bar)"]
  C --> D["repository.fetchCandles(source symbol, interval)<br/>Coinbase: 300-candle windows, 4h / 1w built from 1h / 1d"]
  D --> F{"id still current?"}
  F -- no --> X["Discard the result"]
  F -- yes --> E{"Succeeded?"}
  E -- yes --> H["candles = mergeCandles(result, buffer)<br/>viewResetCount++"]
  E -- no --> I["error = error object, buffer cleared<br/>build shows AppStrings.errorText(error) and a retry button"]
  H --> J["_buildChart() (ListenableBuilder on the feed)"]
  J --> K["setupFor(key): close prices → moving averages, Bollinger Bands<br/>volume and taker buy volume → Delta (only Binance has it; others show —)"]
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
  O1 -- yes --> O2["MvrvFeed.ensureCatalog(), then ensure(mvrvAssetOf(key)) unless unsupported<br/>(the listing's coin, so every market's BTC shares one series; never awaited)"]
  O2 --> O3["MvrvFeed notifies → _buildChart() (listens to the feed too)<br/>MvrvPane: ready (mvrvForCandles), loading, unavailable + retry, unsupported"]
  B0 --> Q1{"setupFor(symbol).stablecoins on? (024)"}
  M3 --> Q1
  Q1 -- yes --> Q2["StablecoinFeed.ensure() (one series for every listing and market; never awaited)"]
  Q2 --> Q3["StablecoinFeed notifies → _buildChart() (listens to it too)<br/>StablecoinPane: ready (stablecoinForCandles, stablecoinLatest), loading, unavailable + retry"]
  B0 --> H1{"setupFor(symbol).holders on and the coin BTC or ETH? (029)"}
  M3 --> H1
  H1 -- yes --> H2["HoldersFeed.ensure(coin, form) (ETH always by holding time; never awaited):<br/>memory, else the stored holders.coin.form, then a request only when due and within the budget"]
  H2 --> H3["HoldersFeed notifies → _buildChart()<br/>HoldersPane: ready (holderSupplyForCandles), loading, unavailable + retry, unsupported"]
```

- With MVRV Z on, opening a chart, switching the interval and `onShow` call the app-wide `MvrvFeed` (012); it fetches
  only without a series, after a failure, or hourly while yesterday's (UTC) value is missing. A sub-pane turned on in
  the sheet calls it at once (`ChartScreen._onStateChanged`).
- The stablecoin sub-pane (024) works the same way through the app-wide `StablecoinFeed` (`ChartScreen._ensureStablecoins()`):
  one request of both coins per run, loaded again only while a coin lacks yesterday (UTC), at most hourly, or on a
  retry from the legend; a running load is shared by every chart. The candles never wait for it.
- The holder sub-pane (029) uses the app-wide `HoldersFeed` (`ChartScreen._ensureHolders()`), which, unlike the two
  above, keeps its days on the device: the source (BGeometrics, no key) allows only 10 requests an hour and 15 a day
  per address. A series shows the stored days `holders.<coin>.<form>` at once and asks the source only when its newest
  day is older than expected (yesterday for BTC, eight days ago for ETH, whose free series are a week late) and the
  last try is an hour old (stored in `holdersAttempts`, so a restart keeps it), from the newest day minus 7 (`?startday=`), merged and stored again. Every request counts
  against 6 an hour and 12 a day for the whole app (`holdersRequests`); a load the budget has no room for (BTC by
  balance takes 6) fails without a request and the legend offers the retry.

### Live update

```mermaid
flowchart TD
  WS["Binance kline message (about every 2 s)"] --> P["parseKlineMessage() → CandleUpdate"]
  WS2["Bybit kline.IV.S / Hyperliquid candle message (018)"] --> P2["parseBybitKlineMessage() / hyperliquidCandle()"]
  WS3["Coinbase market_trades update (018)"] --> P3["foldTrade(newest, trade, interval)<br/>see Coinbase live candle"]
  P --> LE["LiveUpdate(CandleUpdate)"]
  P2 --> LE
  P3 --> LE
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
  connecting --> live: connect() succeeded, then subscribe messages (if any, 018) sent before the first read
  connecting --> reconnecting: preparing the subscribe messages failed (018, e.g. the Hyperliquid catalog)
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

- Subscribe-style services (018): `LiveConnection` sends its `subscribe` messages after every connect (Bybit one topic
  per message, since one unknown topic rejects the whole request; Hyperliquid only coins of its catalog, loaded before
  the first subscription, a failed catalog load counting as a failed connect; Coinbase `ticker` / `market_trades` plus
  `heartbeats`) and an optional `keepAlive` message (Bybit `ping` every 20 s, Hyperliquid every 30 s), which also keeps
  the 60 s silence timer from replacing a quiet connection.
- While the status is `reconnecting`, the page shows the not-live indication (`Icons.cloud_off`,
  `Key('live-offline')`, tooltip `AppStrings.liveReconnecting`) in the app bar; the data stays. On the watchlist the
  rows of that market also show `row-offline-<KEY>` (018).
- `LiveResumed` (every connect after the first) makes the feed catch up: the same fetch and buffering as
  a load, but `loading` stays false, `viewResetCount` is unchanged and a failure keeps the current data.
  During a load the load starts again instead.
- `AppLifecycleListener.onHide` pauses both feeds (stream cancelled, running fetch discarded); `onShow`
  resumes and catches up. The chart stays live while the indicator sheet is open.

### Symbol search (018)

```mermaid
sequenceDiagram
  actor U as user
  participant S as SymbolSearchScreen
  participant H as MarketHub
  participant R as MarketRepository (each offered market)
  participant W as WatchlistScreen
  participant AS as AppState

  U->>W: add button
  W->>S: push (temporary picker)
  par every offered market at once
    S->>H: repositoryOf(market).fetchPrices()
    H->>R: fetchPrices()
    R-->>S: source symbols (the catalog), or MarketDataException
  end
  Note over S: a failed market shows search-failed-MARKET (searchFailed(source · kind))<br/>with search-retry-MARKET, which loads that market only; the others list as usual
  U->>S: types a query, taps source / kind chips
  S->>S: searchListings(catalogs, query, source, kind): the symbol or the coin,<br/>ignoring case on both sides (kPEPE), at most 100 results
  U->>S: taps a result (or confirms a typed symbol without a result = Binance spot)
  S-->>W: pop(listing key)
  W->>AS: addSymbol(key, groupId: the shown group)
```

### Coinbase live candle (018)

Coinbase streams trades, not candles, so `CoinbaseRepository.watchCandles()` keeps the newest candle itself:

```mermaid
flowchart TD
  C0["connect (and every reconnect)"] --> C1["subscribe market_trades + heartbeats"]
  C1 --> C2["seed: the newest candle over REST<br/>(4h from hours, 1w from days: aggregateCandles())"]
  C2 --> T0["market_trades update (the snapshot sent on subscribing is left out)"]
  T0 --> T1{"trade period vs newest candle"}
  T1 -- "same period" --> T2["high / low / close, volume + size"]
  T1 -- "later period" --> T3["new candle opened at the trade price"]
  T1 -- "earlier" --> T4["ignored"]
  T2 --> E["emit CandleUpdate (whole candle) → CandleFeed as for every source"]
  T3 --> E
  T3 --> F["the finished candle fetched again once and emitted closed<br/>(the exchange's own volume)"]
```

`foldTrade()` and `periodStart()` (weeks start on Monday 00:00 UTC) are pure (`lib/data/trade_candle.dart`); high,
low and close are exact from the first trade on, and only the open candle's volume may count a trade twice around the
REST answer until the period closes.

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

The moon phase switch (023) in the same sheet is not part of any setup: `setMoonPhases(on)` changes one app-wide value,
notifies (every open `ChartScreen` passes it to `CandleChart.moonPhases`) and writes the key `moonPhases`; an unchanged
value neither notifies nor writes, and "Reset this chart" / "Make default" never touch it. The date line switch
(`date-lines-switch`, 025) right after it follows the same pattern: `setDateLines(on)`, `CandleChart.showDateLines`,
the key `dateLines`.

The holder switch (`holders-switch`, after the stablecoin switch, disabled for coins other than BTC and ETH) and
its form (`holders-form`: holding time or balance, the balance form disabled for ETH) call `setHolders(symbol,
config)` the same way (029).

The stablecoin switch (`stablecoin-switch`, after MVRV Z) and its form (`stablecoin-form`: issued / redeemed or net,
shown only while on) are part of the symbol's setup (024): both call `setStablecoins(symbol, config)`, which follows the
mutator pattern above, so reset and make default carry them like any other indicator.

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
  B --> B2["PaneLayout: price pane priceTop..priceBottom, sub-pane tops and heights from subShares<br/>(resolveSubShares() of the app-wide PaneHeights, or the shares of a running border drag, 028), separators"]
  B2 --> C["ChartFrame (009): price range fitted to candle highs/lows + moving averages + band edges, plus 6% margin<br/>(drawings never count), or the moved range when the user dragged the price pane (priceRange, 022);<br/>yOf / xOfIndex / xOfTime shared with the gestures"]
  C --> D["Grid, price labels, pane separators (full chart width, also across the empty area;<br/>the dragged one in accentColor, 2 px, 028)"]
  D --> D2["Date lines when on (025: dateLines(), period starts of the interval's period (day / Monday week /<br/>month / year, UTC) from the first candle's start to the right plot edge, empty area included, at xOfTime()<br/>clamped to the plot width; dashed 4 / 4, 1 px, text colour at 35 %, from the top of the plot to the bottom of the<br/>last pane, all in one drawRawPoints() call before the pane clips, so behind everything below)"]
  D2 --> E["Price pane (clipped): band fill → moon phase marks when on (023: moonMarks(), new / full moons of the<br/>visible span from the first candle, empty area included, at xOfTime(), discs / rings 8 px above the pane bottom) →<br/>candles → moving averages →<br/>drawings and preview (strokeOf() (013): own colour and width, dashed with a waiting alert,<br/>handles when selected;<br/>Fibonacci levels with ratio (price) labels, note boxes at ChartFrame.noteRect();<br/>labels laid out through the bounded label cache, 011) → crosshair"]
  E --> F{"More sub-panes?"}
  F -- yes --> G["_PaneFrame: position from PaneLayout.subPaneTop()"]
  G --> H["_range() → _drawAxisLabels()"]
  H --> I["switch(pane): _paintVolume / _paintDelta / _paintRsi / _paintMacd /<br/>_paintMvrv (012: lower zone below 0, upper zone above 7 for BTC only, zero line, Z line broken at null) /<br/>_paintStablecoins (024: zero line, stablecoinBars() stacked per candle, USDT first,<br/>issuance up and redemption down or the signed net, one path per coin in its colour) /<br/>_paintHolders (029: one line per group in its colour on one axis of the visible values, broken at days without values)"]
  I --> J["Crosshair extends into the sub-pane"]
  J --> F
  F -- no --> V["Vertical lines (026: verticalLines(), drawings of that kind within the plot ± their stroke, at xOfTime();<br/>one solid line each from the top of the plot to the bottom of the last pane under one clip of the plot,<br/>strokeOf() colour and width, a handle in the price pane when selected; above every pane's contents)"]
  V --> K["Last price label, time labels (candles only),<br/>vertical line labels (026: verticalLabelRect(), a 16 px box in the line colour with formatTime() of its<br/>moment, centred and kept inside the plot width),<br/>prices of horizontal lines on the axis in the line colour<br/>(text by labelTextOn(), 013) with the alert mark"]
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

  U->>CS: tool-hline / tool-trend / tool-fib / tool-text / tool-vline (toggle; compact row, 026)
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
  else vertical line (026)
    CC->>CS: onPlace(VerticalLine(slotStartAt(x))): the start of the candle slot under the tap,<br/>extrapolated by the interval left of the first and right of the newest candle
  else text note
    CC->>CS: onPlaceNote(point)
    CS->>U: _NoteDialog (note-field, at most 100 characters, note-save / note-cancel)
    U->>CS: save (trimmed text) or cancel (nothing stored)
  end
  CS->>AS: addDrawing(symbol, drawing) → d<n> in drawingStyleFor(kind) (013); tool put away
  AS->>SS: saveDrawings(symbol) → drawings.SYMBOL
  U->>CC: tap without a tool
  CC->>F: hitDrawing(drawings, p) (12 px, last drawn wins; vertical lines first and in every pane, the<br/>other kinds in the price pane only, 026)
  CC->>CS: onSelect(id or null)
  U->>CC: drag starting on the selected drawing (decided at pointer down; a vertical line in any pane)
  Note over CC: follows the finger: a line by price, a trend line or Fibonacci point or body by time and price,<br/>a note's anchor, a vertical line one slot at a time (slotStartAt(line x + finger dx), 026);<br/>any other drag pans as before
  U->>CC: any other one-pointer drag starting in the price pane rows (price axis included, 022)
  Note over CC: decided first at pointer down (028): a first pointer within 12 px of a pane separator (only the 12 px<br/>above when the pane below shows a legend that takes taps) resizes panes and nothing else (no tap, pan,<br/>zoom, price move, drawing move or crosshair); see "Resizing panes (028)"
  Note over CC: PricePan: past 10 px vertically from the press, the range shown then moves by the whole<br/>vertical distance (prices follow the pointer); the horizontal part pans as before; a second pointer<br/>ends it for the gesture; sub-panes and the time axis never move prices.<br/>price-fit (shown while moved) or a load (viewResetCount) fits the range again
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

### Resizing panes (028)

```mermaid
sequenceDiagram
  actor U as User
  participant CC as CandleChart
  participant L as PaneLayout
  participant PH as pane_heights.dart
  participant CS as ChartScreen
  participant AS as AppState
  participant SS as SettingsStore

  Note over CC: every build: subShares = resolveSubShares(kinds of the sub-panes, paneHeights)<br/>(stored share or the default equal share; the part above 8 % scaled when the sum passes 70 %;<br/>one sub-pane raised to 10 %); PaneLayout(subShares) for painting, legends and hits
  U->>CC: first pointer down
  CC->>L: borderAt(y, upperOnly: separators above a legend that takes taps)
  alt on a border zone (12 px above and below)
    Note over CC: _resize: pointer, border, shares of every pane at the press; _onBorder: the tap, scale<br/>and long-press handlers ignore the gesture; the separator painted in accentColor, 2 px
    U->>CC: move of that pointer (other pointers ignored)
    CC->>PH: past the touch slop: resizeBorder(shares at the press, border, whole distance / plot height)<br/>(only the two neighbours, clamped to price 30-90 % and sub-pane 8-50 %)
    U->>CC: up
    alt moved past the touch slop and the shares changed
      CC->>CS: onPaneHeightsChanged(paneHeights.withShown(kinds, shown shares))
      CS->>AS: setPaneHeights(heights) (valid → notify)
      AS->>SS: savePaneHeights() → paneHeights
    else a border tap
      Note over CC: the second within 300 ms and 100 px of the first (pointer time stamps, no timer)
      CC->>CS: onPaneHeightsChanged(PaneHeights.empty): every chart back to the default layout
    end
  else elsewhere
    Note over CC: every gesture as before
  end
  Note over CC: a mouse hovering a border zone shows SystemMouseCursors.resizeRow
```

### Showing a coin icon (017)

```mermaid
sequenceDiagram
  participant AV as CoinAvatar
  participant F as CoinIconFeed
  participant SS as SettingsStore
  participant R as JsDelivrCoinIconRepository
  participant SVG as flutter_svg

  AV->>F: ensure(iconCoinOf(key)) in initState / on a new key (the listing's coin, 018)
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

The feed is never awaited: rows, prices and charts show at once with badges. A listing without a known coin
(`iconCoinOf()` null) shows the symbol's letters and asks for nothing; the same coin on several markets shares one
icon, and the source mark comes from `Listing.market.source` (018). Neither the picture nor the letters are read by a
screen reader; the source mark of a row is read as the source name, and the chart title is one semantics node
(`chartTitleSemantics()`: symbol, source, market kind).

### An alert fires

```mermaid
sequenceDiagram
  participant R as MarketRepository (of one market)
  participant AM as AlertMonitor
  participant AS as AppState
  participant N as AlertNotifier
  participant App as FinChartApp

  R-->>AM: LiveUpdate(PriceUpdate(source symbol, price)) on that market's stream
  AM->>AM: not watched on this market → dropped; else key = Listing.of(market, symbol).key (018)
  loop each waiting alert of the listing key
    AM->>AM: level = alertLevel(drawing, now) (none before a trend line's start)
    AM->>AM: evaluateAlert(alert, level, price, now)
    AM->>AS: updateAlert() when changed (side, triggered, lastFired; persisted)
  end
  alt fired, app in front
    AM-->>App: firings → SnackBar alert-snackbar on any page (action opens the chart)
  else fired, hidden, notifications granted
    AM->>N: show(alertTitle(titleOf(key)), alertBody, alertChannelName)
  else fired, hidden, not granted
    Note over AM: queued; emitted on firings when the app is in front again
  end
  Note over AM: the source symbols of a market with waiting alerts changed → watchPrices(new set) of that market only;<br/>a reconnect needs nothing: the stored side fires on the next price
```

Every message names the listing with `listingTitle()` (`BTCUSDT · Bybit · Perpetual` in English; Binance spot included,
`BTCUSDT · Binance`, FR-008 of 018): the SnackBar, the notification title and the alerts screen rows.

The monitor is the one deliberate exception to 005's pausing: it keeps its subscription while the app is hidden, because
background delivery is what the owner chose (009 Q1). The watchlist and chart feeds still pause.

### Releasing (030)

Development tooling, not the app: after every merge of `develop` into `main` the owner decides whether it becomes a
release. The version lives only in the tag; the app learns it from a compile-time define of the release build.

```mermaid
sequenceDiagram
  participant C as Claude (session that merged)
  participant O as Owner
  participant R as scripts/release.sh
  participant T as tool/release_plan.dart
  participant G as GitHub
  participant F as flutter / aapt2 / apksigner
  C->>R: propose <pr>
  R->>G: pull request (merged, develop → main, merge commit has the script, no decision comment)
  R->>T: added specs/NNN-* since the previous v* tag, specs/README.md, tags, previous release body
  T-->>R: version, build, kind, features, notes, asset name (or refused: reason)
  R-->>C: proposal (changes nothing)
  C->>O: AskUserQuestion: publish / another version / no release
  alt yes
    C->>R: publish <pr> [--version]
    R->>F: worktree of the merge commit: flutter build apk --release --build-name / --build-number / --dart-define=FIN_CHART_VERSION
    R->>F: aapt2 dump badging, apksigner verify (version, code, debug signer)
    R->>G: release create --draft --target <merge sha> (notes, one APK); check the draft
    R->>G: release edit --draft=false (GitHub creates the tag at the merge commit)
    R->>G: decision comment "Release decision: v<version> (build N) <url>"
    Note over R,G: any failure before publishing deletes the draft: nothing is half published
  else no
    C->>R: decline <pr>
    R->>G: decision comment "Release decision: no"
  end
  Note over C,R: SessionStart runs release.sh pending (10 s) and lists merges without a decision;<br/>the github-releases item (release.sh check) verifies every release on each scripts/check.sh
```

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
    +fetchStablecoinDays() Future
  }
  class MvrvState {
    <<sealed>>
  }
  class StablecoinState {
    <<sealed>>
  }
  class HoldersState {
    <<sealed>>
  }
  class HoldersLoading
  class HoldersReady {
    +HolderSeries series
  }
  class HoldersFailed {
    +Object error
  }
  class HolderSupplyRepository {
    <<abstract>>
    +fetchDays(coin, form, from) Future
    +requestCount(coin, form) int
  }
  class StablecoinLoading
  class StablecoinReady {
    +StablecoinSeries series
  }
  class StablecoinFailed {
    +Object error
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
    +ChartPane pane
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
  class VerticalLine {
    +DateTime time
    +moveBy(dt, dp) VerticalLine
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
    stablecoins
    holders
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
    +aboutMenu String
    +appVersion(version, build) String
    +developmentBuild String
  }
  class AppVersion {
    +String version
    +int build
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
  MarketRepository <|.. BybitRepository
  MarketRepository <|.. HyperliquidRepository
  MarketRepository <|.. CoinbaseRepository
  MarketRepository <|.. UnavailableMarketRepository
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
  Drawing <|-- VerticalLine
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
  SubPane <|-- StablecoinPane
  ChangeNotifier <|-- StablecoinFeed
  StablecoinState <|-- StablecoinLoading
  StablecoinState <|-- StablecoinReady
  StablecoinState <|-- StablecoinFailed
  SubPane <|-- HoldersPane
  ChangeNotifier <|-- HoldersFeed
  HoldersState <|-- HoldersLoading
  HoldersState <|-- HoldersReady
  HoldersState <|-- HoldersFailed
  HolderSupplyRepository <|.. BGeometricsRepository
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
    +bool moonPhases
    +setMoonPhases(on) Future~bool~
    +bool dateLines
    +setDateLines(on) Future~bool~
    +PaneHeights paneHeights
    +setPaneHeights(heights) Future~bool~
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
    +setStablecoins(symbol, config) Future~bool~
    +setHolders(symbol, config) Future~bool~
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
    +MarketHub hub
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
    +loadMoonPhases() Future
    +saveMoonPhases(on) Future
    +loadDateLines() Future
    +saveDateLines(on) Future
    +loadPaneHeights() Future
    +savePaneHeights(heights) Future
    +loadHolderSeries(coin, form) Future
    +saveHolderSeries(series) Future~bool~
    +loadHolderRequests() Future
    +saveHolderRequests(times) Future~bool~
    +loadHolderAttempts() Future
    +saveHolderAttempts(attempts) Future~bool~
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
    +StablecoinConfig stablecoins
    +HolderSupplyConfig holders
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
  class MarketHub {
    +repositoryFor(market) MarketRepository
    +repositoryOf(market) MarketRepository
    +markets List~Market~
  }
  class BybitRepository {
    +String category
    +String baseUrl
    +String streamBaseUrl
  }
  class HyperliquidRepository {
    +MarketKind kind
    +String baseUrl
    +String streamUrl
    -HyperliquidCatalog _catalog
  }
  class CoinbaseRepository {
    +String baseUrl
    +String streamUrl
  }
  class Market {
    <<enumeration>>
    binanceSpot
    bybitSpot
    bybitPerpetual
    hyperliquidSpot
    hyperliquidPerpetual
    coinbaseSpot
    +String id
    +MarketSource source
    +MarketKind kind
    +fromId(id)$ Market
  }
  class Listing {
    +Market market
    +String symbol
    +key String
    +coin String
    +of(market, symbol)$ Listing
    +parse(key)$ Listing
  }
  class LiveConnection {
    +connect() Future~LiveSocket~
    +parse(message) T
    +List~Duration~ backoff
    +Duration silenceTimeout
    +subscribe() List~String~
    +keepAlive (every, message)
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
    +statusOf(market) LiveStatus
    +errorOf(market) Object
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
    +fetchStablecoinDays() Future
  }
  class StablecoinConfig {
    +bool enabled
    +StablecoinForm form
  }
  class StablecoinForm {
    <<enumeration>>
    issuedRedeemed
    net
  }
  class Stablecoin {
    <<enumeration>>
    usdt
    usdc
    +String asset
    +String symbol
    +int color
  }
  class StablecoinSupplyRow {
    +DateTime day
    +double issued
    +double supply
  }
  class StablecoinFlow {
    +double issued
    +double redeemed
    +double net
  }
  class StablecoinFeed {
    -OnChainRepository _repository
    -StablecoinSeries _series
    +retryAfter 1 h
    +state StablecoinState
    +ensure() Future
    +retry() Future
  }
  class HolderSupplyConfig {
    +bool enabled
    +HolderForm form
  }
  class HolderForm {
    <<enumeration>>
    holdingTime
    holdingAmount
  }
  class HolderCoin {
    <<enumeration>>
    btc
    eth
    +fromAsset(asset)$ HolderCoin
    +supports(form) bool
  }
  class HolderDay {
    +DateTime day
    +List~double~ values
  }
  class HolderSeries {
    +HolderCoin coin
    +HolderForm form
    +List~HolderDay~ days
    +latest HolderDay
    +merge(newer) HolderSeries
  }
  class BGeometricsRepository {
    +fetchDays(coin, form, from) Future
    +requestsOf(coin, form)$ int
  }
  class HoldersFeed {
    -HolderSupplyRepository _repository
    -SettingsStore _store
    +retryAfter 1 h
    +overlap 7 days
    +budgetPerHour 6
    +budgetPerDay 12
    +stateOf(coin, form) HoldersState
    +ensure(coin, form) Future
    +retry(coin, form) Future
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
  PriceFeed *-- DayOpen : one per watchlist listing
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
  IndicatorSetup *-- StablecoinConfig
  StablecoinConfig --> StablecoinForm
  StablecoinFeed --> OnChainRepository : fetchStablecoinDays()
  StablecoinFeed --> StablecoinState : state
  StablecoinFeed ..> Stablecoin : yesterday per coin
  CoinMetricsRepository ..> StablecoinSupplyRow : parseStablecoinDays()
  CoinMetricsRepository ..> StablecoinFlow : stablecoinFlows()
  StablecoinFlow ..> Stablecoin : per coin and UTC day
  IndicatorSetup *-- HolderSupplyConfig
  HolderSupplyConfig --> HolderForm
  HolderSeries *-- HolderDay
  HolderSeries --> HolderCoin
  HoldersFeed --> HolderSupplyRepository : fetchDays(), requestCount()
  HoldersFeed --> SettingsStore : holders.coin.form, holdersRequests, holdersAttempts
  HoldersFeed --> HoldersState : stateOf()
  HoldersFeed ..> HolderSeries : merge()
  BGeometricsRepository ..> HolderDay : parseHodlWaves(), combineBalanceBands(), combineEthHoldingTime()
  BGeometricsRepository ..> MarketDataException : network, status (429 = quota)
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
  CandleFeed --> MarketRepository : the listing's market, source symbol
  PriceFeed --> MarketHub : one fetch, stream, day-open loop per market
  PriceFeed ..> Listing : keys ↔ source symbols
  MarketHub --> Market
  MarketHub o-- MarketRepository : one per market
  Listing --> Market
  Market --> MarketSource
  Market --> MarketKind
  BybitRepository ..> LiveConnection : subscribe one topic per message, ping 20 s
  HyperliquidRepository ..> LiveConnection : catalog before subscribing, ping 30 s
  CoinbaseRepository ..> LiveConnection : ticker / market_trades, heartbeats
  CoinbaseRepository ..> Trade : foldTrade()
  AlertMonitor --> AppState
  AlertMonitor --> MarketHub : watchPrices() per market
  AlertMonitor ..> Listing : source symbol → listing key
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
    +String symbol (listing key)
    +String initialInterval
    +AppState state
    +MarketHub hub
    +AlertMonitor monitor
    +MvrvFeed mvrv
    +StablecoinFeed stablecoins
    +HoldersFeed holders
    +CoinIconFeed icons
    -_title() avatar, symbol, source line
    -_ensureMvrv()
    -_ensureStablecoins()
    -_ensureHolders()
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
    +slotEnd(i) DateTime
    +slotStartAt(x) DateTime
    +inPricePane(p) bool
    +inPlot(p) bool
    +noteSize Function
    +noteRect(note) Rect
    +PriceRange priceRange
  }
  class PriceRange {
    +double lo
    +double hi
    +height double
  }
  class PricePan {
    +Offset down
    +PriceRange base
    +bool cancelled
    +threshold$ double
    +update(focal, shown, paneHeight, maxHigh) PriceRange
    +cancel()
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
    +PaneHeights paneHeights
    +onPaneHeightsChanged(heights)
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
    +PriceRange priceRange
    +bool moonPhases
    +moonMarkRadius$ double
    +moonMarkInset$ double
    +frame(size) ChartFrame
    +moonMarks(size) List
    +bool showDateLines
    +dateLineDash$ double
    +dateLineGap$ double
    +dateLineWidth$ double
    +Color dateLineColor
    +dateLines(size) List
    +verticalLines(size) List
    +verticalLabelRect(size, line) Rect
    +verticalLabelHeight$ double
    +labelLayout(text, color, fontSize, maxWidth)$ TextPainter
    +noteBoxSize(note)$ Size
    +strokeOf(drawing, selected)$ record
    +labelTextOn(fill)$ Color
    +List~double~ subShares
    +int activeBorder
    +Color accentColor
    +activeBorderWidth$ double
    -_range(frame, pane)
    -_drawAxisLabels(canvas, frame, pane)
    -_paintBand(...)
    -_paintDelta(...)
  }
  class PaneLayout {
    +List~double~ subShares
    +borderZone$ double
    +priceTop double
    +priceBottom double
    +priceHeight double
    +subPaneTop(k) double
    +subPaneHeight(k) double
    +separators List~double~
    +borderAt(y, upperOnly) int
  }
  class PaneHeights {
    +Map~ChartPane,double~ shares
    +empty$ PaneHeights
    +priceMin$ double
    +priceMax$ double
    +subMin$ double
    +subMax$ double
    +isValid bool
    +withShown(kinds, shares) PaneHeights
    +toJson() Map
    +fromJson(json)$ PaneHeights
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
  class StablecoinPane {
    +Map values
    +StablecoinForm form
    +StablecoinPaneStatus status
    +StablecoinLatest latest
    +StablecoinDayNote dayNote
    +onRetry()
  }
  class HoldersPane {
    +List values
    +HolderForm form
    +HoldersPaneStatus status
    +HolderDay latest
    +bool intraday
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
  WatchlistScreen --> MarketHub
  WatchlistScreen *-- PriceFeed : owns, pauses when not current; statusOf() → row-offline-KEY
  SymbolSearchScreen --> MarketHub : fetchPrices() of every market, retry per market
  SymbolSearchScreen ..> Listing : searchListings()
  WatchlistScreen ..> ListSort : sortSymbols() of the shown list
  WatchlistScreen ..> WatchGroup : chips, name / delete / groups dialogs
  WatchlistScreen ..> SymbolSearchScreen : Navigator.push
  WatchlistScreen --> CoinAvatar : leading, 40 px, showSource
  SymbolSearchScreen --> CoinAvatar : leading, 32 px, showSource
  ChartScreen --> CoinAvatar : title, 28 px
  ChartScreen ..> Listing : Listing.parse(), sourceAndKind()
  CoinAvatar --> CoinIconFeed : ensure(), stateOf(), addListener()
  CoinAvatar ..> Listing : iconCoinOf(), source mark of the market
  CoinAvatar ..> MarketSource : badgeLetters(), badgeColor()
  AlertsScreen ..> AppStrings : titleOf(key)
  WatchlistScreen ..> ChartRoute : pushNamed(location)
  FinChartApp ..> AppRoute : parse()
  FinChartApp ..> WatchlistScreen : creates
  FinChartApp ..> ChartScreen : creates
  FinChartApp ..> AlertsScreen : creates
  FinChartApp --> AlertMonitor : owns, firings → SnackBar
  FinChartApp ..> AppVersion : parseAppVersion(appVersion), appVersionDefine by default (030)
  WatchlistScreen --> AppVersion : about dialog, null = development build (030)
  AlertsScreen --> AppState : alertDrawings, setAlert, deleteAlert
  AlertsScreen --> AlertMonitor : permission banner
  ChartScreen --> AlertMonitor : ensurePermission()
  ChartScreen --> AppState : drawingsFor, add / update / removeDrawing, setAlert
  ChartScreen ..> _NoteDialog : place / edit a note
  CandleChart ..> ChartFrame : hit tests, placing (painter.frame())
  CandleChartPainter ..> ChartFrame : paint coordinates
  CandleChart *-- PricePan : vertical part of a drag (022)
  CandleChart ..> PriceRange : moved range (view state)
  ChartFrame --> PriceRange : priceRange
  PricePan ..> PriceRange : movePriceRange()
  ChartScreen ..> ChartRoute : updates URL on interval switch
  ChartScreen --> AppState
  ChartScreen --> MarketHub : repositoryOf(listing.market)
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
  CandleChart ..> PaneLayout : legend positions, borderAt()
  CandleChartPainter ..> PaneLayout : paint positions
  CandleChart ..> PaneHeights : resolveSubShares(), resizeBorder() (028)
  MacdPane --> MacdResult
  ChartScreen --> MvrvFeed : ensure(), stateOf(), support()
  IndicatorSheet --> MvrvFeed : ensureCatalog(), support()
  ChartScreen ..> MvrvPane : mvrvForCandles(), mvrvLatest()
  ChartScreen --> StablecoinFeed : ensure(), state, retry()
  ChartScreen ..> StablecoinPane : stablecoinForCandles(), stablecoinLatest()
  ChartScreen --> HoldersFeed : ensure(), stateOf(), retry()
  ChartScreen ..> HoldersPane : holderSupplyForCandles()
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
nullable; `StablecoinPane.values` is `Map<Stablecoin, List<StablecoinFlow?>>` (one list per coin as long as the
candles), `StablecoinPane.latest` a record `({DateTime day, Map<Stablecoin, StablecoinFlow> flows})?` (the latest day
every coin has), `StablecoinPane.onRetry` and `ChartScreen.stablecoins` nullable; `StablecoinSeries` is
`Map<Stablecoin, Map<DateTime, StablecoinFlow>>`; `HoldersPane.values` is `List<List<double>?>` (one value per group
of the form for each candle), `HoldersPane.latest`, `onRetry` and `ChartScreen.holders` nullable;
`ListId.groupId` is `String?` (`null` for "All"), `ListSort.key` is `SortKey?` (`null` = manual order),
`AppState.renameGroup()` returns `GroupNameError?` and `createGroup()` a record `({GroupNameError? error, String? id})`;
`PriceFeed.now` is the injectable clock (tests); `SettingsStore.loadX()` are the loaders of
the legacy indicator keys (`loadIndicators()`, `loadRsi()`, ...), used only by `loadLegacySetup()`. Screens and widgets read
their texts from `AppStrings.of(context)`; models (`ChartPane`, `CvdConfig`) have no display labels
apart from indicator abbreviations such as `MA50`, `BB(20, 2)`, `RSI(14)`.
Details of Delta/CVD and the pane order are in [legacy/volume-delta-cvd.md](legacy/volume-delta-cvd.md)
and [legacy/pane-order.md](legacy/pane-order.md).

## Stored Data

Since 018 every value or key suffix that held a symbol holds a **listing key**: the bare symbol for Binance spot
(`BTCUSDT`, exactly what earlier versions stored) and `<market id>:<symbol>` for the other markets
(`bybit-perpetual:BTCUSDT`, `hyperliquid-spot:HYPE/USDC`, `coinbase-spot:BTC-USD`). No key or format changed and
nothing is migrated: data of earlier versions are Binance spot entries as they are. `<SYMBOL>` below means the listing
key; coin icons stay keyed by coin, so the same coin on several markets shares one stored icon.

| Key | Type | Content |
| --- | --- | --- |
| `watchlist` | `List<String>` | Watchlist listing keys, in the manual order of "All" (moved by `moveSymbol(ListId.all, ...)`) |
| `groups` | JSON string (`"v": 1`) | `{"v":1,"groups":[{"id":"g1","name":"Majors","symbols":["BTCUSDT"]}]}` in creation order; written by the group mutators, `addSymbol` with a group and `removeSymbol`. Unreadable: no groups; groups with an invalid id (`g<n>`) or an empty or too long name are skipped, of groups sharing an id or a name (ignoring case) the first is kept; `AppState` drops symbols not in the watchlist and repeats |
| `listSorts` | JSON string (`"v": 1`) | `{"v":1,"sorts":{"all":"change-desc","g1":"name-asc"}}`; lists in the manual order are absent; written by `setSort` and `deleteGroup`. Unreadable: every list manual; unknown lists or sorts are skipped |
| `shownList` | `String` | `all` or a group id; written by `showList`, `createGroup` and `deleteGroup`. Missing, unreadable or naming no existing group: "All" |
| `defaultSetup` | JSON string (`IndicatorSetup`, `"v": 1`) | The setup a symbol starts with; written by `makeDefault()`. Absent: the legacy keys are read; unreadable: `IndicatorSetup.defaults` |
| `setup.<SYMBOL>` | JSON string (`IndicatorSetup`, `"v": 1`) | The symbol's own setup; written on first open, by every valid mutator and by `resetSymbol()`. Missing parts take their defaults; an unreadable value is skipped (the symbol uses the default setup). Since 012 also `"mvrv":{"enabled":false}` and `"mvrv"` in `paneOrder` (older setups get it appended); on-chain values are never stored, only kept in `MvrvFeed` for the run. Since 024 also `"stablecoins":{"enabled":false,"form":"issuedRedeemed"}` (`form` `issuedRedeemed` or `net`; an unknown form reads as the default) and `"stablecoins"` in `paneOrder` after `"mvrv"` (older setups get it appended); the stablecoin days live only in `StablecoinFeed` for the run. Since 029 also `"holders":{"enabled":false,"form":"holdingTime"}` (`form` `holdingTime` or `holdingAmount`; an unknown form reads as the default) and `"holders"` in `paneOrder` after `"stablecoins"` (older setups get it appended); unlike the other on-chain values, the holder days are stored (`holders.<coin>.<form>`) |
| `view.<SYMBOL>.<interval>` | JSON string (`RememberedView`, `"v": 1`: `visible`, `rightGap` or `lastTime` in UTC milliseconds) | The chart's remembered view; written by `saveView()` at the end of a gesture, removed by `resetSymbol()`; unreadable values or keys are skipped |
| `drawings.<SYMBOL>` | JSON string (`"v": 1`) | `{"v":1,"drawings":[{"id":"d1","type":"hline","price":51000,"alert":{"repeat":"once","state":"waiting","watching":"rising","lastFired":null}},{"id":"d2","type":"trend","a":{"t":<ms>,"p":50000},"b":{"t":<ms>,"p":52000}}]}` in drawing order (009); since 011 also `{"id":"d3","type":"fib","first":{…},"second":{…}}` (points in the order set) and `{"id":"d4","type":"text","at":{…},"text":"breakout"}`, both without an alert; since 026 also `{"id":"d5","type":"vline","t":<UTC ms>}` (no price, no alert; an unreadable `t` skips the entry; older builds skip the type). Since 013 every entry may carry `"style":{"color":<ARGB>,"size":0–3}`, written only when it differs from the kind's default (older entries read as the default; an unreadable part falls back per part, the drawing is kept) (an `alert` member on them is ignored; an invalid text or equal Fibonacci moments skip the entry). The alert and its state live inside its line. Written by the drawing and alert mutators and by `updateAlert()` after an evaluation; an empty list removes the key. Unreadable key: no drawings for that symbol; unreadable entry skipped; unreadable alert dropped with the line kept. `resetSymbol()` and `removeSymbol()` leave it alone |
| `drawingStyles` | JSON string (`"v": 1`) | `{"v":1,"trend":{"color":4293467747,"size":2}}`: the style last chosen per drawing kind (`hline`, `trend`, `fib`, `text`), app-wide (013); written by `setDrawingStyle()` when it changes; a kind never restyled is absent and uses its default. Missing, wrong version or unreadable: empty; an unreadable kind is left out |
| `indicators` | JSON array | Legacy (before 007): moving averages (`IndicatorConfig`); read only while `defaultSetup` is absent, never written or deleted |
| `bollinger` / `volume` / `delta` / `cvd` / `rsi` / `macd` | JSON object | Legacy (before 007): indicator settings; read the same way; missing, corrupt or invalid values fall back to defaults |
| `paneOrder` | `List<String>` | Legacy (before 007): vertical pane order (`ChartPane.name`); missing types are appended at the end |
| `language` | `String` | Interface language tag (`AppLanguage.tag`: `zh-Hant`, `en`); missing, unknown or non-string values fall back to `zh-Hant` |
| `moonPhases` | `bool` | Moon phase marks on every chart (023); written by `setMoonPhases()` when it changes. Missing or not a bool: off. Not part of `IndicatorSetup`, so reset and make default leave it alone; the phase moments are computed, never stored |
| `dateLines` | `bool` | Date lines on every chart (025); written by `setDateLines()` when it changes. Missing or not a bool: off. Not part of `IndicatorSetup`, so reset and make default leave it alone; the period starts are computed, never stored |
| `paneHeights` | JSON string (`"v": 1`) | `{"v":1,"shares":{"rsi":0.22,"volume":0.12}}`: the share of the plot height per sub-pane kind the user resized by dragging a pane border, app-wide (028); written by `setPaneHeights()` when a drag ends with changed heights (every shown kind's displayed share) and on a double tap of a border (`{"v":1,"shares":{}}`). The price pane is never stored (it takes the rest). Missing, another version or unreadable: the default layout; an entry with an unknown kind, `price`, a non-number or a share outside 8–50 % is left out. Not part of `IndicatorSetup`, so reset and make default leave it alone |
| `holders.<coin>.<form>` | JSON string (`HolderSeries`, `"v": 1`) | `{"v":1,"coin":"btc","form":"holdingTime","days":[["2026-12-08",14180396.8,5742351.9],...]}`: the days of one coin and form loaded from BGeometrics (029; `btc.holdingTime`, `btc.holdingAmount`, `eth.holdingTime`), one row per UTC day with one value per group; written by `HoldersFeed` after every successful load (merged with the stored days). Unreadable, another version or naming another coin or form: absent (loaded again); a bad row is left out. A failed write keeps the days for the run only |
| `holdersRequests` | JSON string (`"v": 1`) | `{"v":1,"t":[<UTC ms>,...]}`: the times of the holder requests of the last 24 h (029), one entry per request, the app-wide budget of 6 an hour and 12 a day; written before each load. Unreadable: empty; an entry that is not an integer is left out; times a day old or in the future are dropped |
| `holdersAttempts` | JSON string (`"v": 1`) | `{"v":1,"btc.holdingTime":<UTC ms>}`: the last try per holder series (029), written with every try, also one the budget refused, so a restart keeps the hour between tries. Unreadable: empty; an unknown series or a non-integer is left out |
| `coinIcon.<COIN>` | JSON string (`"v": 1`) | `{"v":1,"svg":"<svg ...>"}`: the downloaded icon of one coin (017), written once after a download that is SVG, at most 32 KB and renders; never removed (removing a symbol keeps its icon). Unreadable, another version or not SVG: absent (downloaded again). A failed write (full web storage) keeps the icon for the run only |
| `coinIconMisses` | JSON string (`"v": 1`) | `{"v":1,"KAS":<ms>}`: the last failed download per coin, UTC milliseconds (017); a coin is asked again only 24 h after it; a success removes it; an empty map removes the key. Unreadable: empty; an entry that is not a number is left out |

Releases (030) store nothing in the app or in `SharedPreferences`. A release is a tag `v<MAJOR.MINOR.PATCH>` on a merge
commit of `main` and a GitHub release (title `fin_chart v<version>`, notes ending with
`<!-- fin_chart-release build=<BUILD> -->`, exactly one asset `fin_chart-v<version>-debug-signed.apk`); every decision
is a pull request comment starting with `<!-- fin_chart-release-decision -->`. The version reaches the app only through
the `FIN_CHART_VERSION` define of the release build; `pubspec.yaml` keeps `0.1.0+1`.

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
- 2026-11-30: more market sources (`018-more-market-sources`): five markets next to Binance spot, three new external
  services accepted by the owner, all public and key-free: Bybit spot and linear perpetuals (`api.bybit.com`,
  `stream.bybit.com`), Hyperliquid spot and perpetuals (`api.hyperliquid.xyz`), Coinbase spot (REST on the Exchange API
  `api.exchange.coinbase.com`, live data on the Advanced Trade WebSocket). An entry is a listing (`Market` + source
  symbol) addressed by a listing key in every place that held a symbol (`watchlist`, groups, `setup.` / `view.` /
  `drawings.` keys, routes, `AppState` parameters); a bare key is Binance spot, so nothing is migrated and old links
  still open. `FinChartApp` builds a `MarketHub`; `PriceFeed` and `AlertMonitor` work per market (one fetch, stream and
  day-open loop each, own status and errors, `statusOf()` / `errorOf()`) and translate keys to source symbols and back,
  dropping symbols they did not ask for; `CandleFeed` is unchanged. `LiveConnection` gained `subscribe` messages and a
  `keepAlive`. Hyperliquid rows and alerts use mid prices (`allMids`, no last trade price for all pairs at once); its
  live connection subscribes only catalog coins (an unknown coin silently breaks later subscriptions). Coinbase
  publishes no candle stream, so its live candle is folded from trades (`foldTrade()`) on a REST seed and refetched
  when the period closes. The Advanced Trade REST API was replaced by the Exchange API during implementation (owner
  decision): its CORS answers only a few origins, so the web app could not load it; the Exchange API has no 4 h or
  weekly candles, which are built from hours and days. Day opens of rows without one are asked and merged per market,
  missing rows retried like failures. Every alert message names its listing (`listingTitle()`, Binance included). The
  principle "a new market is a new `MarketRepository`, without changing screens" is restated as "a repository plus a
  `Market` value and its source icon"; the screens changed once, to address listings. New integration groups `bybit`,
  `hyperliquid` and `coinbase`; SC-004 timing (`mixed_sources_perf_test.dart`): a watchlist mixed over six markets
  stays within 1 ms per row and 10 % for live updates. See [018-more-market-sources](018-more-market-sources/plan.md).
- 2026-12-01 (020): local and GitHub check flows. One item list, `scripts/check_items.sh`, drives `scripts/check.sh`
  (every local item for every commit, the integration tests on the emulator and in headless Chrome included; results
  recorded under the committed tree in `.dev/checks/`), the GitHub workflows (`.github/workflows/checks.yml`: one
  `ci/<item>` job per item through `scripts/check.sh --only`; `session-log.yml`: the handoff-note rule for pull requests
  into `develop`), the reports (`pre-push` → `scripts/report_checks.sh`: one `local/<item>` commit status per item) and
  the branch protection (`scripts/github_protection.sh`: `develop` and `main` only through pull requests with every
  required check green, admins included). The GitHub side is verified by scripts: the `github-settings` item compares
  the protection on every commit, `scripts/verify_pr_checks.sh` with `tool/verify_checks.dart` checks every pushed
  head's contexts, timing and blocked state. Merges into `develop` and `main` are made on GitHub; the merge-hook
  integration run, the merge-time session-log check and `sync_develop.sh` were removed (constitution 2.2.0). The
  repository was published as a new public repository with its history rewritten to the owner's noreply address
  (`docs/history-rewrite.md`). See [020-github-ci-checks](020-github-ci-checks/plan.md).
- 2026-12-06 (021): commit checks chosen by the kind of change. The pre-commit hook also hands over the parent tree
  (`FIN_CHART_PARENT_TREE` = `HEAD^{tree}`); `scripts/check.sh` derives the commit's kind from the changed paths
  (documents = `.md`, code = everything else: documents only, code only, both, none) and runs an item only when the
  kind includes one of its `changes` (a new field of the item list) or the parent tree has no recorded success for it;
  every other item is carried as `success` with the summary `skipped: <kind>; passed on parent tree <tree>`, naming the
  tree where it last ran. No kind, and every item runs, when the committed tree is `none:<reason>`, either tree is
  missing or not a tree, or the working tree has untracked files or differs from the committed tree; manual runs,
  `--only`, `scripts/report_checks.sh --run` and GitHub always run every item, and no option or variable chooses a
  kind. The three consistency tests (`readme_test`, `check_items_test`, `integration_manifest_test`) moved from
  `test/tool/` to `test/consistency/` and became the `consistency` item (`scripts/test.sh --consistency`, required as
  `local/consistency` and `ci/consistency` on `develop` and `main`); `language` and `consistency` check both kinds
  (constitution 2.3.0). See [021-commit-checks-by-change](021-commit-checks-by-change/plan.md).
- 2026-12-07 (022): vertical movement of the price pane. The price range is *fitted* (as before) or *moved*: a
  one-pointer drag that starts in the price pane rows (price axis included) and not on the selected drawing moves the
  range once it is more than 10 px from the press vertically, by the whole vertical distance, so prices follow the
  pointer; the horizontal part pans as before. The moved range is absolute (`PriceRange`), kept during pans, zooms and
  live updates, limited to `[min(0, lo), max(lo, 10 × highest high)]` for its lowest price, and passed through
  `CandleChartPainter.priceRange` into `ChartFrame`, so painting, hit tests and placing drawings keep one geometry. A
  gesture that ever had two pointers never moves prices. The `price-fit` button (bottom right of the price pane, shown
  while moved) and every load (`viewResetCount`) fit it again; it is view state of `CandleChart` and never stored.
  See [022-price-vertical-pan](022-price-vertical-pan/plan.md).
- 2026-12-07 (023): moon phase marks. New and full moon moments are computed on the device by Meeus, *Astronomical
  Algorithms*, chapter 49 (mean phase, periodic terms, A1-A14) minus ΔT (Espenak-Meeus polynomial, years clamped to
  2005-2050), in `lib/models/moon_phase.dart`; against a table recorded once from the U.S. Naval Observatory API
  (2009-2040, 791 events, a test fixture) the largest difference is 42 s. The painter asks for the events of the visible
  span on every paint (from the first candle's start, empty area included; `moonMarks()` shared with the tests) and
  draws a disc (new) or ring (full) of radius 5 under the candles on the bottom edge of the price pane, at `xOfTime()`
  like drawings; at most 1 ms per frame on 1 000 candles (weekly: about 0.4 ms for 477 marks). The legend names the phase
  and its UTC moment only with the crosshair on a candle whose span (`ChartFrame.slotEnd()`) holds it. One app-wide
  switch stored under `moonPhases`, outside `IndicatorSetup`, so "Reset this chart" and "Make default" leave it alone.
  See [023-moon-phase-marks](023-moon-phase-marks/plan.md).
- 2026-12-08 (024): daily USDT and USDC issuance and redemption as a sixth sub-pane. One request to the Coin Metrics
  Community API (the MVRV Z service) for `IssTotNtv` (coins created that UTC day, never negative) and `SplyCur` of the
  multi-chain assets `usdt` and `usdc`; redeemed = max(0, created − supply change), so the net form (issued − redeemed)
  agrees with the bars on every day; the first day and a day after a gap have no flow. `OnChainRepository` gains
  `fetchStablecoinDays()` rather than a second interface; an app-wide `StablecoinFeed` (one series for the whole app,
  reloaded at most hourly while a coin lacks yesterday, retry from the legend, nothing stored) sits next to `MvrvFeed`.
  Although the data is the same for every listing, the switch and the form (issued / redeemed or net) stay per symbol in
  `IndicatorSetup` with `ChartPane.stablecoins` last (owner's answer: the pane takes height, so its place belongs to each
  chart's pane order; the app-wide pattern of 023 is for overlays without a pane). Bars are stacked per candle (USDT
  first, issuance up, redemption down; weekly candles sum their published days) in two palette colours, so both coins
  stay readable at 1 000 candles; about 0.5 ms more per paint on 1 000 candles (limit 1 ms), after the axis range
  stopped building the stacked segments of every visible candle on each of its three calls per paint. The stablecoin and MVRV Z
  legends both credit Coin Metrics. See [024-stablecoin-supply-flows](024-stablecoin-supply-flows/plan.md).
- 2026-12-08 (025): vertical date lines. A faint dashed line at every period start in view, through the price pane
  and every sub-pane: days on 15m and 1h charts, Monday weeks on 4h, months on 1d, years on 1w, all in UTC. The starts
  come from `lib/models/date_period.dart` (`periodStarts()`: truncation, then calendar arithmetic, never fixed
  durations for months and years); the painter asks for the visible span on every paint (`dateLines()`, shared with the
  tests, from the first candle's start to the right plot edge with both edges included) and places each line at
  `xOfTime()` like drawings, so a January 1st inside a weekly candle lands inside it and the empty area has its lines.
  All dashes go into one `drawRawPoints()` call right after the grid and the pane separators and before the per-pane
  clips, so the lines reach every pane and stay behind everything; about 0.02-0.06 ms per paint on 1 000 candles
  (limit 1 ms). While a new interval loads over the previous interval's candles the lines already follow the chosen
  interval, as drawings and moon marks do. One app-wide switch after the moon phase switch, stored under `dateLines`,
  outside `IndicatorSetup` (owner's answer); no labels. The hand-placed vertical line tool is a later feature. See
  [025-vertical-date-lines](025-vertical-date-lines/plan.md).
- 2026-12-08 (026): the vertical line drawing tool. `VerticalLine` is a fifth drawing kind (`vline`: a UTC moment and a
  style, no price) that extends `Drawing` directly, so the alert code excludes it by type. One tap of `tool-vline` on the
  price pane places it at the start of the candle slot under the tap (`ChartFrame.slotStartAt()`, extrapolated by the
  interval left of the first and right of the newest candle; owner's answers: snapped, allowed before the first candle);
  a drag moves it one slot at a time. It is the one kind drawn and hit across every pane (owner's answer: selected in
  any pane it crosses): painted in a pass of its own after the sub-panes under one clip of the plot, above every pane's
  contents and above the 025 date lines, and tested first by `hitDrawing()`, which still limits the other kinds to the
  price pane. Its moment is labelled on the time axis in its colour with `formatTime()`, the axis labels' own format,
  which shows local time, so the label matches the axis under it while the stored moment stays UTC. The drawing row's
  buttons became compact so five tools and three actions fit a 360 px phone. 50 lines with labels add about 0.25 ms per
  paint on 1 000 candles (limit 2 ms). See [026-vertical-line-tool](026-vertical-line-tool/plan.md).
- 2026-12-08 (027): the timing tests (`test-timing`) run on the owner's machine only. Their budgets belong to that
  machine, and on GitHub's shared runners `ci/test-timing` (never required) failed or lagged on most recent pull
  requests without new information, leaving them "unstable". The item's "where" field is `local`, so `--ci-json` and
  with it the workflow matrix leave it out; `local/test-timing` stays required on `develop` and `main` and is reported
  on push as before. The paint-time cases of the chart painter moved to `test/widget/candle_chart_paint_perf_test.dart`,
  so they run alone in the timing run instead of among the other tests (011's Fibonacci case had failed once by 7 us
  under that load; alone it uses about a third of its budget). See [027-local-timing-checks](027-local-timing-checks/plan.md).
- 2026-12-09 (028): adjustable pane heights. A drag on the border between two neighbouring panes (12 px above and below
  each separator, decided at pointer down before every other gesture) moves only those two panes, within the owner's
  limits: price pane 30-90 %, each sub-pane 8-50 % of the plot height. The heights are one app-wide value (owner's
  answer), `PaneHeights`: a share per sub-pane kind the user resized, so a kind keeps its share on every symbol, market,
  interval and pane order, and the price pane always takes the rest; outside `IndicatorSetup`, so reset and make default
  leave it, stored under `paneHeights`. A kind never resized takes the equal share of the rule before 028, so nothing
  stored means the earlier layout exactly. When the shown kinds' shares leave the price pane under 30 %, the part of
  each above 8 % is scaled by one factor for that chart only (`resolveSubShares()`); the first design scaled whole
  shares, which could take a share below 8 %, and was corrected before any code. A drag follows the pointer once past
  the touch slop, by the whole distance from the press (`resizeBorder()` always starts from the press, so the sum stays
  one); a press that lifts within the slop is a border tap, and two within 300 ms and 100 px (pointer time stamps, no
  timer, so single taps elsewhere are never delayed) reset every kind. When the drag ends, every shown kind's displayed
  share is stored, so a scaled chart does not jump. The border is painted in the theme's primary colour, 2 px, while
  dragged, and a mouse over a zone shows the row-resize cursor. Under a sub-pane legend that takes taps (MVRV and
  stablecoin retry) only the 12 px above the border resize. A border-drag frame costs about 0.85 of a pan frame
  (limit 1.1). See [028-pane-height-resize](028-pane-height-resize/plan.md).
- 2026-12-11: holder supply sub-pane (`029-wallet-count-pane`): `HoldersPane` (`ChartPane.holders`, after the stablecoin
  pane) shows the coins held per group for BTC and ETH, by holding time (more / less than a year) or, for BTC only, by
  balance in five bands, as lines on one axis; `HolderSupplyConfig` in `IndicatorSetup`. The second on-chain source,
  BGeometrics (`api.bitcoin-data.com`, no key), behind `HolderSupplyRepository`; Coin Metrics Community has none of these
  series. Its limit of 10 requests an hour and 15 a day per address made the feed the first on-chain feed that stores its
  days on the device (`holders.<coin>.<form>`), refreshes them incrementally from the newest day minus 7 only when a day
  is missing and the last try (`holdersAttempts`) is an hour old, and keeps an app-wide budget of 6 / 12 (`holdersRequests`); the repository reports `requestCount()` so the
  feed needs no knowledge of the source. ETH's free series are a week late and have no balance form (owner's decision of
  2026-12-09). With this seventh sub-pane kind, seven sub-panes at once take 8 % each (028's lower limit) instead of an
  equal share. See [029-wallet-count-pane](029-wallet-count-pane/plan.md).
- 2026-12-12: releases and version numbers (`030-release-tag-versioning`): after every merge of `develop` into `main` the
  assistant runs `scripts/release.sh propose` and asks the owner; a yes runs `publish`, which builds a release APK signed
  with the debug key from the merge commit, verifies its version name, version code and signer, and publishes the GitHub
  release through a draft so the tag (created by GitHub at the merge commit) and the release appear together or not at
  all; a no runs `decline`. Version rule `0.MINOR.PATCH+BUILD` (feature → MINOR, fixes or documents → PATCH, BUILD + 1),
  computed by the pure `tool/release_plan.dart` from the `specs/NNN-*` directories added since the previous tag and
  their `specs/README.md` rows (`Bug fix:` rows are fixes). The version lives only in the tag (owner-confirmed change of
  FR-007): bumping `pubspec.yaml` would need one more pull request into the protected `develop` before the decision. The
  app shows it in a new About entry of the watchlist menu (`AppVersion`, `FinChartApp.appVersion` from the
  `FIN_CHART_VERSION` define; "development build" otherwise), which also makes the licence page reachable. Decisions are
  pull request comments; undecided merges are listed at session start; two check items were added and made required:
  `release-script-tests` (both) and the read-only `github-releases` (local, exit 3 = not verified like
  `github-settings`). See [030-release-tag-versioning](030-release-tag-versioning/plan.md).
- 2026-12-12: bug fix `031-fix-no-ff-merge-option`: `scripts/install_dev_config.sh` no longer forces merge commits on
  `develop` / `main` (`mergeOptions = --no-ff`, a leftover of the local merge flow before 020) and removes them where an
  earlier run wrote them; it sets `pull.ff = only`, so updating a local branch after a GitHub merge only fast-forwards,
  with no local merge commit and no full check run. The hooks and `core.hooksPath` are unchanged; explicit merges on work
  branches still run the merge hook. `scripts/test_git_hooks.sh` runs the real install script in throwaway repositories
  with a remote. See [031-fix-no-ff-merge-option](031-fix-no-ff-merge-option/plan.md).
