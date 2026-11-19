# 網頁重新整理後還原圖表頁（網址路由）

- 日期：2026-11-19
- 分支：`fix/web-reload-blank-chart`
- 狀態：已實作

## 背景與目標

**問題**：網頁版在圖表頁按瀏覽器 F5 重新整理後，沒有圖表畫面，只剩自選清單。

**重現**（`flutter run -d web-server` debug 模式 + headless Chrome，透過 CDP 操作）：

| 情境 | 結果 |
| --- | --- |
| 首頁重新整理 | 正常顯示自選清單 |
| 進入 BTCUSDT 圖表後重新整理 | **回到自選清單，圖表消失**；網址前後都是 `http://localhost:8081/` |
| 已保存各種指標設定、圖表順序後重新整理再進圖表 | 正常，沒有例外或空白頁（排除設定資料造成啟動失敗） |

**根本原因**：`WatchlistScreen._openChart()` 以 `Navigator.push(MaterialPageRoute(...))` 開啟圖表，
這種匿名路由不會改變網址。瀏覽器重新整理會重新啟動整個 Flutter 程式，啟動時只看得到網址 `/`，
因此只建立首頁；圖表頁的資訊（商品、週期）沒有保存在任何地方。
Flutter Web 不支援跨重新整理的狀態還原（`RestorationManager` 只在 Android／iOS 有效）。

**目標**：重新整理後回到同一個商品與週期的圖表；瀏覽器的上一頁、網址分享也一併可用。

## 需求與限制

- 圖表頁的網址要包含商品與週期；重新整理、直接輸入網址都能開到該圖表。
- 重新整理後的頁面堆疊要有首頁在下面，App 內的返回鍵與瀏覽器上一頁都能回到自選清單。
- 切換週期時更新網址（取代目前的歷史紀錄，不新增一筆，避免上一頁要按很多次）。
- 網址內容不合法（未知週期、商品代碼含非英數字）時：週期退回 `1d`；商品不合法則回到首頁。
- 不新增相依套件；Android 行為不變。
- `flutter run -d web-server` 沒有伺服器端網址改寫，因此使用預設的 hash 網址（`/#/chart/BTCUSDT`），
  不改成 path 網址策略（path 策略在正式部署時需要伺服器把所有路徑導回 `index.html`）。

## 方案比較

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A. 具名路由 + 網址解析 | `MaterialApp.onGenerateRoute` 解析 `/chart/<SYMBOL>?interval=<iv>`；`pushNamed` 開圖表 | 網址即狀態：重新整理、上一頁、分享網址都可用；Flutter 內建、無套件 | 需新增路由解析與初始路由堆疊 |
| B. 保存「最後開啟的圖表」 | 開圖表時把商品／週期寫入 `SharedPreferences`，啟動時若有就直接開圖表 | 實作小；Android 重開 App 也會回到圖表 | 網址不變、上一頁無效；關掉圖表後還要記得清除，否則每次開 App 都跳進圖表；多個分頁會互相覆蓋 |
| C. `Router` API／`go_router` | 宣告式路由 | 功能完整、深層連結 | 改動整個導覽架構；`go_router` 是新套件 |
| D. 狀態還原 `RestorationManager` | `restorationScopeId` + `restorablePush` | 標準的狀態還原機制 | Flutter Web 不支援，無法解決此問題 |

**選擇 A**：直接對應「網址就是畫面狀態」，不新增套件，改動集中在 `FinChartApp`、`WatchlistScreen`、`ChartScreen`。
B 的副作用（App 開啟就跳進圖表）不符合一般使用習慣；C 對目前只有兩層頁面的 App 過重。

## 設計

### 路由格式

| 網址（hash 之後） | 畫面 | 堆疊 |
| --- | --- | --- |
| `/` | 自選清單 | `[首頁]` |
| `/chart/BTCUSDT` | BTCUSDT 圖表，週期 `1d` | `[首頁, 圖表]` |
| `/chart/BTCUSDT?interval=4h` | BTCUSDT 圖表，週期 `4h` | `[首頁, 圖表]` |
| `/chart/btcusdt?interval=9x` | 商品轉大寫、週期退回 `1d` | `[首頁, 圖表]` |
| `/chart/BTC%2FUSDT`、`/foo` 等 | 自選清單 | `[首頁]` |

商品代碼只接受 `[A-Z0-9]{1,20}`（轉大寫後）。週期只接受 `15m/1h/4h/1d/1w`，清單由路由檔集中定義，`ChartScreen` 共用。

### 元件架構圖

```mermaid
flowchart TB
  subgraph entry["進入點"]
    app["FinChartApp<br/>onGenerateRoute / onGenerateInitialRoutes"]:::changed
  end
  subgraph routing["routing"]
    routes["app_routes.dart<br/>AppRoute.parse() / location"]:::new
  end
  subgraph screenLayer["screens"]
    watch["WatchlistScreen<br/>pushNamed(ChartRoute)"]:::changed
    chart["ChartScreen<br/>+initialInterval<br/>切換週期時更新網址"]:::changed
  end
  engine[("瀏覽器網址列<br/>（hash URL）")]

  engine -- "啟動時 defaultRouteName" --> app
  app --> routes
  watch --> routes
  chart --> routes
  app --> watch
  app --> chart
  watch -- "pushNamed：Navigator 回報新網址" --> engine
  chart -- "routeInformationUpdated(replace)" --> engine

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### 流程圖：重新整理後還原

```mermaid
sequenceDiagram
  actor U as 使用者
  participant B as 瀏覽器
  participant App as FinChartApp
  participant R as AppRoute
  participant N as Navigator
  participant C as ChartScreen

  U->>B: 在 /#/chart/BTCUSDT?interval=4h 按 F5
  B->>App: 重新啟動，defaultRouteName = "/chart/BTCUSDT?interval=4h"
  App->>R: AppRoute.parse(name)
  R-->>App: ChartRoute(BTCUSDT, 4h)
  App->>N: onGenerateInitialRoutes → [首頁, 圖表]
  N->>C: ChartScreen(symbol: BTCUSDT, initialInterval: 4h)
  C->>C: _load() 取得 4h K 線
  U->>C: 按返回鍵
  C->>N: pop → 回到自選清單
```

### 流程圖：開圖表與切換週期

```mermaid
flowchart TD
  A["點選自選商品"] --> B["pushNamed(ChartRoute(symbol).location)"]
  B --> C["onGenerateRoute → AppRoute.parse()"]
  C --> D{"ChartRoute?"}
  D -- 是 --> E["MaterialPageRoute(settings.name = 網址) → ChartScreen"]
  D -- 否 --> F["首頁"]
  E --> G["Navigator 向瀏覽器回報 /chart/SYMBOL"]
  G --> H["使用者切換週期"]
  H --> I["_interval = 新週期，_load()"]
  I --> J["SystemNavigator.routeInformationUpdated(<br/>/chart/SYMBOL?interval=新週期, replace: true)"]
```

### 類別圖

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
  FinChartApp ..> WatchlistScreen : 建立
  FinChartApp ..> ChartScreen : 建立
  WatchlistScreen ..> ChartRoute : location
  ChartScreen ..> ChartRoute : intervals / location
```

`AppRoute` 放在新檔 `lib/routing/app_routes.dart`，只依賴 Dart 核心（`Uri`），可直接單元測試。

## 對既有程式的影響

- `FinChartApp`：`home:` 改為 `onGenerateRoute`、`onGenerateInitialRoutes`（皆依 `AppRoute` 建立頁面）。
- `WatchlistScreen._openChart()`：改用 `pushNamed`；加入商品的搜尋頁維持匿名路由（暫時性的選擇畫面，不需要網址）。
- `ChartScreen`：新增 `initialInterval`（預設 `1d`）；`intervals` 改用 `ChartRoute.intervals`；切換週期時更新網址。
- Android：沒有網址列，`routeInformationUpdated` 不影響行為；具名路由行為與原本相同。
- 既有測試以 `find.text('BTCUSDT')` 點進圖表，不受影響。
- `architecture.md` 的元件圖、「開啟圖表」流程與畫面類別圖要同步更新。

## 測試計畫

- `test/routing/app_routes_test.dart`：
  - `/`、空字串、未知路徑 → `HomeRoute`
  - `/chart/BTCUSDT` → 週期 `1d`；`?interval=4h` → `4h`；未知週期 → `1d`；小寫轉大寫
  - 不合法商品（含 `/`、符號、過長、空白）→ `HomeRoute`
  - `location` 與 `parse` 互為反函式
- `test/widget/app_flow_test.dart`：
  - 以 `defaultRouteNameTestValue = '/chart/ETHUSDT?interval=4h'` 啟動 → 直接顯示 ETHUSDT 圖表、`4h` 已選取；按返回鍵回到自選清單
  - 點選商品後，`Navigator` 的目前路由名稱為 `/chart/BTCUSDT`
  - 切換週期後送出 `routeInformationUpdated`（攔截 `SystemChannels.navigation` 訊息）且 `replace: true`
- 手動驗證：以 headless Chrome 重跑重現步驟，重新整理後應顯示同一張圖表。

## 未決事項

- 是否改用 path 網址策略（去掉 `#`）：需要正式部署時的伺服器設定，之後部署時再決定。
- 自選清單的報價在圖表頁重新整理後會於回到首頁時重新抓取（與目前行為相同）。

## 決策紀錄

- 2026-11-19 使用者確認方案 A 後實作。
- `ChartRoute.location` 一律帶上 `?interval=`（含預設的 `1d`），網址格式固定，`parse(location)` 必定得到同一個路由。
- 不另設 `onUnknownRoute`：`onGenerateRoute` 對任何名稱都會回傳頁面（無法解析時為首頁），不會出現未知路由。
- 切換週期時直接呼叫 `SystemNavigator.routeInformationUpdated`，不限定 Web：
  Flutter 的 `Navigator` 本身在所有平台都以同一方式回報路由（`WidgetsApp` 設定 `reportsRouteUpdateToEngine: true`），行為一致。
- 驗證：headless Chrome 在 `/#/chart/BTCUSDT?interval=1d` 與切到 4h 後重新整理，都還原到同一張圖表；按返回鍵回到 `/` 的自選清單。
- **追加：VS Code 偵錯模式下重新整理仍是白畫面（第二個原因）**
  - 使用者以 VS Code F5 執行時，重新整理後畫面全白、只有頂端載入條，網址已是新的 `/#/chart/BTCUSDT?interval=4h`。
  - 原因：VS Code 的偵錯設定實際執行 `flutter run --machine --start-paused -d web-server ...`。
    `--start-paused` 讓 App 停在 `main()` 前等偵錯器繼續執行；初次載入時偵錯器會繼續執行，
    但瀏覽器重新整理產生的新實例沒有被繼續執行，`main()` 從未執行。上一次驗證用的是不帶 `--start-paused` 的 `flutter run`，因此沒有重現。
  - 驗證：以 `--start-paused` 啟動後開啟圖表網址 → 空白、沒有 `Starting application` 紀錄，VM Service 顯示 isolate 為 `PauseStart`；
    透過 VM Service 送出 `resume` 後，App 立即啟動並正確顯示 BTCUSDT 4h 圖表（路由修正本身有效）。
  - 處理（使用者選擇方案 A）：`dev_config/vscode/launch.json` 新增預設的「Web（不偵錯，可重新整理）」設定（`noDebug: true`，不帶 `--start-paused`）；
    原偵錯設定改名標示限制，偵錯時改用熱重新啟動。`CLAUDE.md` 記錄操作方式。
    其他考慮過的做法：只改操作習慣（易忘）、改用 `-d chrome`（WSL 需另裝或指定 Chrome，且無法保證重新整理後不再停住）。
