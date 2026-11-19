# 整體架構

- 對應：`develop`（Delta／CVD、圖表順序、網址路由合併後）
- 狀態：已實作（補寫）

## 背景與目標

Flutter 看盤 App（Android、Web），操作方式參考 TradingView 行動版：自選清單 → 圖表 → 指標。
行情來自 Binance 公開 REST API。這份文件描述目前的整體結構，供新功能設計時對照；
功能改到這裡畫出的元件、流程或類別時，要在同一個分支更新本文件。

## 設計原則

| 原則 | 做法 | 理由 |
| --- | --- | --- |
| 指標與畫面分離 | 指標是 `lib/indicators/` 的純函式，輸出與輸入等長的 `List<double?>` | 不依賴 Flutter，可直接單元測試；圖表只負責畫 |
| 行情來源可替換 | 畫面只認得 `MarketRepository` 介面 | 測試用 `FakeRepository`；新增市場只加實作 |
| 不用狀態管理套件 | `AppState`（`ChangeNotifier`）由建構子往下傳，畫面以 `ListenableBuilder` 監聽 | 相依精簡、資料流一目了然 |
| 設定變更即保存 | `AppState` 驗證 → 更新 → `notifyListeners()` → `SettingsStore` | 重新開啟 App 時還原；讀到壞資料退回預設值 |
| 副圖型別封閉 | `SubPane` 是 sealed class；可排序的圖列在 `ChartPane` enum | 新增副圖時，解析器會指出所有漏掉的 `switch` |
| 版面與繪製分離 | `PaneLayout` 只算各圖位置，`CandleChart`（圖例）與 `CandleChartPainter` 共用 | 圖例與圖不會錯位；可單獨測試 |

## 元件架構圖

箭頭表示「使用／呼叫」，虛線表示「建立並傳入」。

```mermaid
flowchart TB
  subgraph entry["進入點"]
    main["main()"]
    app["FinChartApp<br/>具名路由、初始堆疊"]
  end

  subgraph routingLayer["routing"]
    routes["AppRoute<br/>HomeRoute / ChartRoute"]
  end

  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>自選清單與報價"]
    search["SymbolSearchScreen<br/>搜尋商品"]
    chart["ChartScreen<br/>週期切換、計算指標、依順序產生副圖"]
  end

  subgraph widgetLayer["widgets"]
    cc["CandleChart<br/>手勢、圖例"]
    layout["PaneLayout<br/>各圖位置"]
    painter["CandleChartPainter<br/>主圖 + 通道 + 副圖"]
    sheet["IndicatorSheet<br/>指標設定、圖表順序"]
  end

  subgraph stateLayer["state"]
    appState["AppState"]
  end

  subgraph dataLayer["data"]
    repo["MarketRepository<br/>（介面）"]
    bin["BinanceRepository"]
    store["SettingsStore"]
  end

  subgraph indicatorLayer["indicators（純函式）"]
    ma["sma / ema / movingAverage"]
    bb["bollinger"]
    rsiF["rsi"]
    macdF["macd"]
    vd["volumeDelta / cumulativeDelta"]
  end

  subgraph modelLayer["models"]
    candle["Candle"]
    configs["IndicatorConfig / BollingerConfig / VolumeConfig<br/>DeltaConfig / CvdConfig / RsiConfig / MacdConfig"]
    order["ChartPane（圖表順序）"]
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
  browser[("瀏覽器網址列<br/>/#/chart/SYMBOL?interval=")]
  browser -- "啟動時 defaultRouteName" --> app
  chart -- "切換週期時更新" --> browser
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
```

## 主要流程

### 啟動與自選報價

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
  AS->>SS: loadWatchlist / loadIndicators / loadBollinger / loadVolume / loadDelta / loadCvd / loadRsi / loadMacd / loadPaneOrder
  SS->>P: getString / getStringList
  P-->>SS: JSON 或 null
  SS-->>AS: 設定，或 null（缺少、損毀、不合法）
  Note over AS: null 時使用預設值
  M->>W: runApp(FinChartApp(state, BinanceRepository()))
  W->>R: fetchPrices()
  R-->>W: Map symbol → price
  W->>AS: 讀取 watchlist（ListenableBuilder）
```

### 開啟圖表與載入 K 線

`_requestId` 讓快速切換週期時，只採用最後一次請求的結果。

```mermaid
flowchart TD
  A0["點選自選商品"] --> A1["pushNamed(/chart/SYMBOL?interval=1d)<br/>網址隨之更新"]
  R0["重新整理或直接開啟圖表網址"] --> R1["AppRoute.parse(defaultRouteName)<br/>初始堆疊：首頁 + 圖表"]
  A1 --> A["onGenerateRoute → ChartScreen(symbol, initialInterval)"]
  R1 --> A
  A --> B["ChartScreen.initState()"]
  B --> C["_load()：id = ++_requestId，顯示進度條"]
  C --> D["repository.fetchCandles(symbol, interval)"]
  D --> E{"成功?"}
  E -- 是 --> F{"mounted 且 id == _requestId?"}
  E -- 否 --> G{"mounted 且 id == _requestId?"}
  F -- 否 --> X["丟棄結果"]
  G -- 否 --> X
  F -- 是 --> H["setState：_candles = 結果"]
  G -- 是 --> I["setState：_error = 訊息，顯示重試按鈕"]
  H --> J["_buildChart()"]
  J --> K["收盤價 → 均線、布林通道<br/>成交量與主動買量 → Delta"]
  K --> K2["依 paneOrder 走訪：已開啟的副圖依序加入<br/>遇到主圖時記下 pricePaneIndex"]
  K2 --> L["CandleChart(overlays, bands, subPanes, pricePaneIndex)"]
  M["切換週期 ChoiceChip"] --> M2["routeInformationUpdated(replace)<br/>網址改為新週期"]
  M2 --> C
```

### 變更指標設定

```mermaid
sequenceDiagram
  actor U as 使用者
  participant S as IndicatorSheet
  participant AS as AppState
  participant SS as SettingsStore
  participant C as ChartScreen（ListenableBuilder）
  participant CC as CandleChart

  U->>S: 開關或輸入參數後按「套用」
  S->>AS: setRsi(config.copyWith(...))
  alt 參數不合法
    AS-->>S: false
    S->>S: 顯示錯誤文字，設定不變
  else 與目前相同
    AS-->>S: true（不通知）
  else 合法且有變更
    AS->>AS: 更新欄位
    AS-->>C: notifyListeners()
    C->>C: 重新計算指標
    C->>CC: 新的 overlays / bands / subPanes
    AS->>SS: saveRsi(config)
    AS-->>S: true
  end
```

### 圖表繪製

```mermaid
flowchart TD
  A["CandleChartPainter.paint()"] --> B["由 visible、offset 算出可見範圍 first..last"]
  B --> B2["PaneLayout：主圖 priceTop..priceBottom、各副圖上緣、分隔線"]
  B2 --> C["價格範圍：K 線高低 + 均線 + 通道上下軌，加 6% 邊距"]
  C --> D["格線、價格刻度、各圖分隔線"]
  D --> E["主圖（裁切）：通道填色 → K 線 → 均線 → 十字線"]
  E --> F{"還有副圖?"}
  F -- 是 --> G["_PaneFrame：位置來自 PaneLayout.subPaneTop()"]
  G --> H["_range() → _drawAxisLabels()"]
  H --> I["switch(pane)：_paintVolume / _paintDelta / _paintRsi / _paintMacd"]
  I --> J["十字線延伸到副圖"]
  J --> F
  F -- 否 --> K["最新價標籤、時間刻度"]
```

## 類別圖

### 繼承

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

### 相依（狀態、資料、設定）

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
    +load() Future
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

  AppState --> SettingsStore : 保存與載入
  AppState *-- IndicatorConfig
  AppState *-- BollingerConfig
  AppState *-- VolumeConfig
  AppState *-- DeltaConfig
  AppState *-- CvdConfig
  AppState *-- RsiConfig
  AppState *-- MacdConfig
  AppState --> ChartPane : paneOrder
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

### 相依（畫面與圖表）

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
  FinChartApp ..> WatchlistScreen : 建立
  FinChartApp ..> ChartScreen : 建立
  ChartScreen ..> ChartRoute : 切換週期時更新網址
  ChartScreen --> AppState
  ChartScreen --> MarketRepository
  ChartScreen ..> IndicatorSheet : showModalBottomSheet
  ChartScreen ..> CandleChart : 建立
  ChartScreen ..> BollingerResult : bollinger()
  ChartScreen ..> MacdResult : macd()
  ChartScreen ..> DeltaPane : volumeDelta() / cumulativeDelta()
  IndicatorSheet --> AppState
  CandleChart *-- ChartOverlay
  CandleChart *-- ChartBand
  CandleChart *-- SubPane
  CandleChart ..> CandleChartPainter : 建立
  CandleChart ..> PaneLayout : 圖例位置
  CandleChartPainter ..> PaneLayout : 繪製位置
  MacdPane --> MacdResult
```

圖中 `List~double~` 實際型別是 `List<double?>`（資料不足處為 `null`）；`DeltaPane.deltas`／`cvd` 為 `List<double?>?`（`null` 表示該系列關閉）；
`CandleChartPainter.selected` 為 `int?`；`Candle.takerBuyVolume` 為 `double?`。
Delta／CVD 與圖表順序的細節見 [volume-delta-cvd.md](volume-delta-cvd.md)、[pane-order.md](pane-order.md)。

## 保存資料

| key | 型別 | 內容 |
| --- | --- | --- |
| `watchlist` | `List<String>` | 自選商品代碼 |
| `indicators` | JSON 陣列 | 均線清單（`IndicatorConfig`） |
| `bollinger` / `volume` / `delta` / `cvd` / `rsi` / `macd` | JSON 物件 | 各指標設定；缺少、損毀或不合法時退回預設值 |
| `paneOrder` | `List<String>` | 圖表上下順序（`ChartPane.name`）；缺少的類型補在最後 |

## 決策紀錄

- 本文件於 2026-11-19 依現有程式補寫，往後隨功能分支更新。
- 2026-11-19：加入 Delta／CVD（`DeltaPane`、`volume_delta.dart`、`DeltaConfig`／`CvdConfig`）與圖表順序（`ChartPane`、`PaneLayout`、`pricePaneIndex`）。
- 2026-11-19：網址路由（`lib/routing/app_routes.dart`），網頁重新整理後還原圖表頁，見 [web-route-restore.md](web-route-restore.md)。
