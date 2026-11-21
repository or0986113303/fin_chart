# Architecture

- Describes: `develop` (after Delta/CVD, pane order, URL routing and localization were merged)
- Status: Implemented (written after the fact)

## Background and Goals

A Flutter market chart app (Android, Web) whose interaction model follows the TradingView mobile
app: watchlist → chart → indicators. Market data comes from the public Binance REST API.
This document describes the current overall structure and is the reference for every plan's
Design Delta. When a feature changes a component, flow or class drawn here, update this document
on the same branch.

## Design Principles

| Principle | Approach | Reason |
| --- | --- | --- |
| Indicators separate from UI | Indicators are pure functions in `lib/indicators/` that return a `List<double?>` as long as the input | Independent of Flutter and directly unit-testable; the chart only draws |
| Replaceable market data source | Screens only know the `MarketRepository` interface | Tests use `FakeRepository`; a new market only adds an implementation |
| No state management package | `AppState` (`ChangeNotifier`) is passed down through constructors; screens listen with `ListenableBuilder` | Few dependencies, obvious data flow |
| Settings saved on change | `AppState` validates → updates → `notifyListeners()` → `SettingsStore` | Restored when the app reopens; corrupt data falls back to defaults |
| Closed set of sub-pane types | `SubPane` is a sealed class; orderable panes are listed in the `ChartPane` enum | When a sub-pane is added, the analyzer points out every `switch` that misses it |
| Layout separate from painting | `PaneLayout` only computes pane positions and is shared by `CandleChart` (legends) and `CandleChartPainter` | Legends and panes cannot drift apart; testable on its own |
| UI text from a strings layer | Every user-visible text is a member of the abstract `AppStrings` (`lib/l10n/`), implemented by `AppStringsZhHant` (default) and `AppStringsEn`; widgets read `AppStrings.of(context)`; models and data carry no display text (`AppStrings.paneName()`, `cvdLabel()`, `errorText()`) | A text missing in one language is an analyzer error; the language follows only `AppState.language`, never the device; no generated code or new packages |
| Chinese only in the text resource | `scripts/check_language.sh` classifies CJK in Dart files with `tool/language_scan.dart` (comment / text / code); only text (string literal content) in `lib/l10n/app_strings_zh_hant.dart` passes | The repository stays English-only without an allow list; comments and code in the resource are still checked |

## Component Diagram

Solid arrows mean "uses / calls"; dotted arrows mean "creates and passes in".

```mermaid
flowchart TB
  subgraph entry["entry point"]
    main["main()"]
    app["FinChartApp<br/>named routes, initial stack"]
  end

  subgraph routingLayer["routing"]
    routes["AppRoute<br/>HomeRoute / ChartRoute"]
  end

  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>watchlist and prices"]
    search["SymbolSearchScreen<br/>symbol search"]
    chart["ChartScreen<br/>interval switch, indicator calculation, sub-panes in order"]
  end

  subgraph widgetLayer["widgets"]
    cc["CandleChart<br/>gestures, legends"]
    layout["PaneLayout<br/>pane positions"]
    painter["CandleChartPainter<br/>price pane + bands + sub-panes"]
    sheet["IndicatorSheet<br/>indicator settings, pane order"]
  end

  subgraph l10nLayer["l10n (strings layer)"]
    strings["AppStrings<br/>of(context), delegate, appLocale()"]
    zhHant["AppStringsZhHant<br/>(text resource)"]
    en["AppStringsEn"]
  end

  subgraph stateLayer["state"]
    appState["AppState"]
  end

  subgraph dataLayer["data"]
    repo["MarketRepository<br/>(interface)"]
    bin["BinanceRepository"]
    store["SettingsStore"]
  end

  subgraph indicatorLayer["indicators (pure functions)"]
    ma["sma / ema / movingAverage"]
    bb["bollinger"]
    rsiF["rsi"]
    macdF["macd"]
    vd["volumeDelta / cumulativeDelta"]
  end

  subgraph modelLayer["models"]
    candle["Candle"]
    configs["IndicatorConfig / BollingerConfig / VolumeConfig<br/>DeltaConfig / CvdConfig / RsiConfig / MacdConfig"]
    order["ChartPane (pane order)"]
    lang["AppLanguage<br/>zh-Hant / en"]
  end

  subgraph devChecks["development checks (not part of the app)"]
    scan["tool/language_scan.dart<br/>CJK as comment / text / code"]
    checkLang["scripts/check_language.sh"]
    check["scripts/check.sh<br/>analyzer + tests + language check"]
    assertSh["scripts/assertion_report.sh<br/>report only, never fails"]
    assertTool["tool/assertion_report.dart<br/>assertions changed / removed, skip added"]
    replyTool["tool/reply_language.dart<br/>Stop hook: reply in Chinese?"]
  end

  util["util/format"]
  binance[("Binance REST<br/>data-api.binance.vision")]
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
  painter --> layout

  watch --> appState
  chart --> appState
  sheet --> appState
  watch --> repo
  chart --> repo
  bin -. implements .-> repo
  bin --> binance
  bin --> candle

  appState --> store
  store --> prefs
  appState --> configs
  appState --> order
  store --> order

  chart --> ma
  chart --> bb
  chart --> rsiF
  chart --> macdF
  chart --> vd
  chart --> order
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
  assertSh --> assertTool
  assertTool -. "git diff since merge-base with develop" .-> testDir[("test/")]
  stopHook[("Claude Code Stop hook<br/>stop_reply_language.sh")] --> replyTool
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
  participant R as MarketRepository

  M->>AS: AppState(SettingsStore())
  M->>AS: load()
  AS->>SS: loadWatchlist / loadIndicators / loadBollinger / loadVolume / loadDelta / loadCvd / loadRsi / loadMacd / loadPaneOrder / loadLanguage
  SS->>P: getString / getStringList / get
  P-->>SS: JSON, tag or null
  SS-->>AS: settings, or null (missing, corrupt, invalid)
  Note over AS: defaults are used for null (language: zh-Hant)
  M->>W: runApp(FinChartApp(state, BinanceRepository()))
  Note over W: MaterialApp.locale = appLocale(state.language),<br/>AppStrings.delegate + GlobalMaterialLocalizations.delegates
  W->>R: fetchPrices()
  R-->>W: Map symbol → price, or MarketDataException (kept as the error object)
  W->>AS: read watchlist (ListenableBuilder)
```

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

`_requestId` makes sure that, when the interval is switched quickly, only the result of the last
request is used.

```mermaid
flowchart TD
  A0["Tap a watchlist symbol"] --> A1["pushNamed(/chart/SYMBOL?interval=1d)<br/>the URL follows"]
  R0["Reload or open a chart URL directly"] --> R1["AppRoute.parse(defaultRouteName)<br/>initial stack: home + chart"]
  A1 --> A["onGenerateRoute → ChartScreen(symbol, initialInterval)"]
  R1 --> A
  A --> B["ChartScreen.initState()"]
  B --> C["_load(): id = ++_requestId, show progress bar"]
  C --> D["repository.fetchCandles(symbol, interval)"]
  D --> E{"Succeeded?"}
  E -- yes --> F{"mounted and id == _requestId?"}
  E -- no --> G{"mounted and id == _requestId?"}
  F -- no --> X["Discard the result"]
  G -- no --> X
  F -- yes --> H["setState: _candles = result"]
  G -- yes --> I["setState: _error = error object<br/>build shows AppStrings.errorText(error) and a retry button"]
  H --> J["_buildChart()"]
  J --> K["Close prices → moving averages, Bollinger Bands<br/>volume and taker buy volume → Delta"]
  K --> K2["Walk paneOrder: append enabled sub-panes in order<br/>record pricePaneIndex at the price pane"]
  K2 --> L["CandleChart(overlays, bands, subPanes, pricePaneIndex)"]
  M["Interval ChoiceChip"] --> M2["routeInformationUpdated(replace)<br/>URL changes to the new interval"]
  M2 --> C
```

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
  S->>AS: setRsi(config.copyWith(...))
  alt invalid parameters
    AS-->>S: false
    S->>S: show error text, settings unchanged
  else same as current
    AS-->>S: true (no notification)
  else valid and changed
    AS->>AS: update field
    AS-->>C: notifyListeners()
    C->>C: recalculate indicators
    C->>CC: new overlays / bands / subPanes
    AS->>SS: saveRsi(config)
    AS-->>S: true
  end
```

### Painting the chart

```mermaid
flowchart TD
  A["CandleChartPainter.paint()"] --> B["Visible range first..last from visible and offset"]
  B --> B2["PaneLayout: price pane priceTop..priceBottom, sub-pane tops, separators"]
  B2 --> C["Price range: candle highs/lows + moving averages + band edges, plus 6% margin"]
  C --> D["Grid, price labels, pane separators"]
  D --> E["Price pane (clipped): band fill → candles → moving averages → crosshair"]
  E --> F{"More sub-panes?"}
  F -- yes --> G["_PaneFrame: position from PaneLayout.subPaneTop()"]
  G --> H["_range() → _drawAxisLabels()"]
  H --> I["switch(pane): _paintVolume / _paintDelta / _paintRsi / _paintMacd"]
  I --> J["Crosshair extends into the sub-pane"]
  J --> F
  F -- no --> K["Last price label, time labels"]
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
  }
  class SubPane {
    <<sealed>>
  }
  class AppRoute {
    <<sealed>>
    +location String
    +parse(name)$ AppRoute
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
  MarketRepository <|.. BinanceRepository
  Exception <|.. MarketDataException
  StatelessWidget <|-- FinChartApp
  AppRoute <|-- HomeRoute
  AppRoute <|-- ChartRoute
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
```

### Dependencies (state, data, settings)

```mermaid
classDiagram
  class AppState {
    -SettingsStore _store
    +List~String~ watchlist
    +List~IndicatorConfig~ indicators
    +BollingerConfig bollinger
    +VolumeConfig volume
    +DeltaConfig delta
    +CvdConfig cvd
    +RsiConfig rsi
    +MacdConfig macd
    +List~ChartPane~ paneOrder
    +AppLanguage language
    +load() Future
    +setLanguage(language) Future~bool~
    +addSymbol(symbol) Future~bool~
    +removeSymbol(symbol) Future
    +addIndicator(config) Future~bool~
    +removeIndicator(id) Future
    +setBollinger(config) Future~bool~
    +setVolume(config) Future~bool~
    +setDelta(config) Future~bool~
    +setCvd(config) Future~bool~
    +setRsi(config) Future~bool~
    +setMacd(config) Future~bool~
    +movePaneBy(pane, step) Future~bool~
    +setPaneOrder(order) Future~bool~
  }
  class SettingsStore {
    +loadX() Future
    +saveX(config) Future
    -_loadConfig(key, fromJson, isValid)
    -_saveJson(key, json)
  }
  class BinanceRepository {
    +String baseUrl
    -http.Client _client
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

  AppState --> SettingsStore : save and load
  AppState *-- IndicatorConfig
  AppState *-- BollingerConfig
  AppState *-- VolumeConfig
  AppState *-- DeltaConfig
  AppState *-- CvdConfig
  AppState *-- RsiConfig
  AppState *-- MacdConfig
  AppState --> ChartPane : paneOrder
  AppState --> AppLanguage : language
  SettingsStore ..> AppLanguage : tag / fromTag()
  IndicatorConfig --> MaType
  CvdConfig --> CvdReset
  SettingsStore ..> IndicatorConfig : toJson / fromJson
  SettingsStore ..> BollingerConfig : toJson / fromJson
  SettingsStore ..> VolumeConfig : toJson / fromJson
  SettingsStore ..> DeltaConfig : toJson / fromJson
  SettingsStore ..> CvdConfig : toJson / fromJson
  SettingsStore ..> RsiConfig : toJson / fromJson
  SettingsStore ..> MacdConfig : toJson / fromJson
  SettingsStore ..> ChartPane : parsePaneOrder()
  BinanceRepository ..> Candle : parseKlines()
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
  }
  class CandleChart {
    +List~Candle~ candles
    +List~ChartOverlay~ overlays
    +List~ChartBand~ bands
    +List~SubPane~ subPanes
    +int pricePaneIndex
    +bool showTime
  }
  class CandleChartPainter {
    +double visible
    +double offset
    +int selected
    +int pricePaneIndex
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
  WatchlistScreen ..> SymbolSearchScreen : Navigator.push
  WatchlistScreen ..> ChartRoute : pushNamed(location)
  FinChartApp ..> AppRoute : parse()
  FinChartApp ..> WatchlistScreen : creates
  FinChartApp ..> ChartScreen : creates
  ChartScreen ..> ChartRoute : updates URL on interval switch
  ChartScreen --> AppState
  ChartScreen --> MarketRepository
  ChartScreen ..> IndicatorSheet : showModalBottomSheet
  ChartScreen ..> CandleChart : creates
  ChartScreen ..> BollingerResult : bollinger()
  ChartScreen ..> MacdResult : macd()
  ChartScreen ..> DeltaPane : volumeDelta() / cumulativeDelta()
  IndicatorSheet --> AppState
  CandleChart *-- ChartOverlay
  CandleChart *-- ChartBand
  CandleChart *-- SubPane
  CandleChart ..> CandleChartPainter : creates
  CandleChart ..> PaneLayout : legend positions
  CandleChartPainter ..> PaneLayout : paint positions
  MacdPane --> MacdResult
```

In the diagrams, `List~double~` is really `List<double?>` (`null` where there is not enough data);
`DeltaPane.deltas` / `cvd` are `List<double?>?` (`null` means the series is off);
`CandleChartPainter.selected` is `int?`; `Candle.takerBuyVolume` is `double?`;
`MarketDataException.statusCode` is `int?` (`null` for network errors). Screens and widgets read
their texts from `AppStrings.of(context)`; models (`ChartPane`, `CvdConfig`) have no display labels
apart from indicator abbreviations such as `MA50`, `BB(20, 2)`, `RSI(14)`.
Details of Delta/CVD and the pane order are in [legacy/volume-delta-cvd.md](legacy/volume-delta-cvd.md)
and [legacy/pane-order.md](legacy/pane-order.md).

## Stored Data

| Key | Type | Content |
| --- | --- | --- |
| `watchlist` | `List<String>` | Watchlist symbols |
| `indicators` | JSON array | Moving averages (`IndicatorConfig`) |
| `bollinger` / `volume` / `delta` / `cvd` / `rsi` / `macd` | JSON object | Indicator settings; missing, corrupt or invalid values fall back to defaults |
| `paneOrder` | `List<String>` | Vertical pane order (`ChartPane.name`); missing types are appended at the end |
| `language` | `String` | Interface language tag (`AppLanguage.tag`: `zh-Hant`, `en`); missing, unknown or non-string values fall back to `zh-Hant` |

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
