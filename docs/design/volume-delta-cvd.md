# 成交量差 Delta 與累積成交量差 CVD

- 日期：2026-11-19
- 分支：`feature/cvd-delta`
- 狀態：已實作（設計文件補寫）

## 背景與目標

參考 ExoCharts 與 ATAS 的訂單流（order flow）指標，在圖表加上：

- **Delta**：每根 K 線「主動買量 − 主動賣量」，看這根 K 線是誰在主導成交。
- **CVD**（Cumulative Volume Delta）：Delta 的累計，看一段時間的買賣力道趨勢，常用來對照價格背離。

使用者看到的是一個副圖：Delta 紅綠柱狀圖，加上一條 CVD 線，兩者可以分別開關。

## 需求與限制

- Delta、CVD 可各自開關；CVD 可選「不重置／每日／每週」重新累計（以 UTC 計，對應 ATAS 依時段重置的做法）。
- 設定要保存；資料損毀時退回預設值。
- 限制：
  - 只能用 `data-api.binance.vision` 的公開 REST。K 線第 10 欄是「主動買入基礎資產量」（taker buy base volume），
    每根 K 線可以直接算出 Delta，但拿不到「每個價位」的買賣量。
  - 指標必須是不依賴 Flutter 的純函式，輸出與輸入等長、缺值為 `null`。
  - 其他資料來源可能沒有主動買量，要能顯示「—」而不是出錯。

## 方案比較

### 資料來源

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A. K 線主動買量 | `Delta = 2 × takerBuy − volume` | 不需額外請求或套件；與現有 K 線同步 | 只到 K 線層級，沒有逐價位 footprint |
| B. 逐筆成交 `aggTrades` | 下載成交明細，自行依 K 線與價位彙總 | 可做真正的 footprint（ExoCharts／ATAS 的核心） | 資料量大（1000 根日線要數百萬筆）、需分頁與限流處理，與目前架構差距大 |

**選擇 A**。先以 K 線層級提供 Delta／CVD；footprint 列為未決事項，日後另開設計。

### 呈現方式

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A. 兩個獨立副圖 | Delta 一個、CVD 一個 | 各自刻度、實作單純 | 佔兩個副圖的高度，主圖變矮 |
| B. 同一副圖、各自縮放 | Delta 柱狀圖 + CVD 線疊在一起 | 省空間，可直接對照兩者 | 右側刻度只能標一組 |

**選擇 B**（使用者要求）。右側刻度標 CVD（用線的顏色），只開 Delta 時改標 Delta 的上下界與 0。
CVD 畫成連接線（最初實作為無影線的 K 棒，見決策紀錄）。

## 設計

### 元件架構圖

```mermaid
flowchart TB
  subgraph screenLayer["screens"]
    chart["ChartScreen<br/>_subPane(ChartPane.delta)"]:::changed
  end
  subgraph widgetLayer["widgets"]
    cc["CandleChart / CandleChartPainter<br/>_paintDelta()"]:::changed
    sheet["IndicatorSheet<br/>Delta／CVD 區塊"]:::changed
  end
  subgraph stateLayer["state"]
    appState["AppState<br/>delta / cvd"]:::changed
  end
  subgraph dataLayer["data"]
    bin["BinanceRepository<br/>parseKlines()"]
    store["SettingsStore<br/>delta / cvd key"]:::changed
  end
  subgraph indicatorLayer["indicators"]
    vd["volume_delta.dart<br/>volumeDelta() / cumulativeDelta()"]:::new
  end
  subgraph modelLayer["models"]
    candle["Candle<br/>+takerBuyVolume"]:::changed
    dcfg["DeltaConfig"]:::new
    ccfg["CvdConfig<br/>reset: CvdReset"]:::new
  end
  util["util/format<br/>formatSignedVolume()"]:::changed

  bin --> candle
  chart --> vd
  chart --> appState
  chart --> cc
  sheet --> appState
  appState --> store
  appState --> dcfg
  appState --> ccfg
  ccfg --> vd
  cc --> util

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### 流程圖：K 線到副圖

```mermaid
flowchart TD
  A["Binance klines 第 6 欄 volume、第 10 欄 takerBuyVolume"] --> B["Candle.fromBinance()<br/>欄位不足時 takerBuyVolume = null"]
  B --> C["ChartScreen：deltas = volumeDelta(volumes, takerBuys)"]
  C --> D{"Delta 或 CVD 開啟?"}
  D -- 否 --> Z["不產生副圖"]
  D -- 是 --> E{"CVD 開啟?"}
  E -- 是 --> F["cumulativeDelta(deltas, times, reset)"]
  E -- 否 --> G["cvd = null"]
  F --> H["DeltaPane(deltas 或 null, cvd 或 null)"]
  G --> H
  H --> I["CandleChartPainter._paintDelta()"]
  I --> J["Delta：以 0 為中心的刻度畫柱狀圖"]
  I --> K["CVD：依可見範圍自身的上下界畫線"]
```

### 流程圖：CVD 累計與重置

```mermaid
flowchart TD
  S["total = 0, i = 0"] --> A{"i < n?"}
  A -- 否 --> done["回傳 out"]
  A -- 是 --> B{"i > 0 且 reset ≠ none<br/>且 sessionStart(t[i]) ≠ sessionStart(t[i-1])?"}
  B -- 是 --> C["total = 0"]
  B -- 否 --> D
  C --> D{"delta[i] == null?"}
  D -- 是 --> E["out[i] = null（total 不變）"]
  D -- 否 --> F["total += delta[i]<br/>out[i] = total"]
  E --> N["i++"]
  F --> N
  N --> A
```

`sessionStart`：`daily` 取 UTC 日期 00:00；`weekly` 取該週一 00:00（UTC）。

### 類別圖

```mermaid
classDiagram
  class SubPane {
    <<sealed>>
  }
  class DeltaPane {
    +String deltaLabel
    +List~double~ deltas
    +String cvdLabel
    +List~double~ cvd
    +Color cvdColor
  }
  class CvdReset {
    <<enumeration>>
    none
    daily
    weekly
  }
  class DeltaConfig {
    +bool enabled
    +label String
    +fromJson(json)$ DeltaConfig
    +toJson() Map
  }
  class CvdConfig {
    +bool enabled
    +CvdReset reset
    +int lineColor$
    +label String
    +fromJson(json)$ CvdConfig
    +toJson() Map
  }
  class Candle {
    +double volume
    +double takerBuyVolume
  }
  class AppState {
    +DeltaConfig delta
    +CvdConfig cvd
    +setDelta(config) Future~bool~
    +setCvd(config) Future~bool~
  }
  class CandleChartPainter {
    -_deltaRange(frame, pane)
    -_cvdRange(frame, pane)
    -_paintDelta(canvas, frame, pane)
  }

  SubPane <|-- DeltaPane
  SubPane <|-- VolumePane
  SubPane <|-- RsiPane
  SubPane <|-- MacdPane
  CvdConfig --> CvdReset
  AppState *-- DeltaConfig
  AppState *-- CvdConfig
  ChartScreen ..> DeltaPane : 建立
  ChartScreen ..> Candle : volume / takerBuyVolume
  CandleChartPainter ..> DeltaPane : 繪製
  SettingsStore ..> DeltaConfig : toJson / fromJson
  SettingsStore ..> CvdConfig : toJson / fromJson
```

`DeltaPane.deltas` 與 `cvd` 的實際型別是 `List<double?>?`（整個為 `null` 表示該系列關閉；建構時至少要有一個）。
`Candle.takerBuyVolume` 為 `double?`。

### 資料與保存

| key | JSON | 預設 | 損毀時 |
| --- | --- | --- | --- |
| `delta` | `{"enabled": bool}` | 關閉 | 預設值 |
| `cvd` | `{"enabled": bool, "reset": "none" \| "daily" \| "weekly"}` | 關閉、不重置 | 未知的 reset 名稱 → `byName` 拋例外 → 預設值 |

## 對既有程式的影響

- `Candle` 新增可為 `null` 的 `takerBuyVolume`，既有建構呼叫不需修改。
- `CandleChartPainter`：MACD 的範圍計算改用共用的 `_paddedRange()`／`_unpadded()`，零線改用 `_drawZeroLine()`，行為不變。
- `_drawAxisLabels()` 的文字顏色可依副圖改變（CVD 刻度用線的顏色）。

## 測試計畫

- `test/indicators/volume_delta_test.dart`：Delta 公式、缺值、長度不符；CVD 不重置、缺值保留累計、每日／每週重置、缺值後重置、重置時缺少 times。
- `test/data/binance_repository_test.dart`：解析第 10 欄、欄位不足時為 `null`。
- `test/util/format_test.dart`：`formatSignedVolume()` 正值加 `+`。
- `test/state/app_state_test.dart`：預設值、保存、損毀資料、只在變更時通知。
- `test/widget/app_flow_test.dart`：`FakeRepository` 的 Delta 交替 ±0.5；開關、每日重置後 CVD 等於當根 Delta、與成交量／RSI 的上下位置、只開其中一個時副圖仍存在。

## 未決事項

- 逐價位 footprint（`aggTrades` 或 WebSocket 成交流）。
- CVD 重置以 UTC 計，是否需要改用使用者時區或交易所時段。
- 即時更新（WebSocket）後，最後一根 K 線的 Delta／CVD 需要跟著更新。

## 決策紀錄

- **CVD 由 K 棒改為連接線，與 Delta 合併在同一副圖**：最初 CVD 是獨立副圖、無影線 K 棒（開 = 前一根累計、收 = 本根累計，參考 ExoCharts）。
  使用者要求改為連接線並與 Delta 同圖；`cumulativeDelta()` 因此改為只回傳累計值（移除 `CvdResult`），`CvdPane` 併入 `DeltaPane`。
- 本文件為實作後補寫（「設計先行」規則在此功能之後才建立）。
