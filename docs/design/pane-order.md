# 圖表上下順序（主圖與副圖可調整位置）

- 日期：2026-11-19
- 分支：`feature/cvd-delta`
- 狀態：已實作（設計文件補寫）

## 背景與目標

原本主圖固定在最上方，副圖依「成交量 → RSI → MACD」的固定順序排列。
使用者希望**所有主圖與副圖都能自己調整上下位置**，並在下次開啟時保留。

## 需求與限制

- 可調整的對象：主圖（K 線）、成交量、Delta／CVD（同一副圖）、RSI、MACD。主圖也能移到副圖之間或最下方。
- 順序要保存；資料損毀時退回預設順序。日後新增副圖類型時，舊的保存資料要能自動相容。
- 未開啟的副圖不畫，但保留它在順序中的位置。
- 高度比例維持原規則：副圖合計 30%～50%、各副圖等高，主圖佔其餘。
- 先確認需求：已向使用者確認「調整位置」是指「上下順序」，不包含拖曳調整高度或垂直平移刻度。

## 方案比較

### 操作方式

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A. 指標面板的上移／下移按鈕 | 每列一個圖，旁邊有上下箭頭 | 手機與網頁都好按、容易測試、與既有面板一致 | 移動多格要點多次 |
| B. 面板內拖曳排序 | `ReorderableListView` | 一次拖到位 | 放在可捲動的底部面板中，與面板捲動手勢衝突；測試較不穩定 |
| C. 直接在圖表上拖曳圖例 | 長按副圖圖例拖動 | 最直覺 | 與圖表既有的拖曳捲動、長按十字線手勢衝突 |

**選擇 A**。

### 主圖位置的表示方式

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A. `pricePaneIndex` | `CandleChart` 仍收 `subPanes` 清單，另給「主圖上方有幾個副圖」 | 對 `CandleChart` 的 API 改動最小；副圖繪製流程不變 | 主圖與副圖是兩種表示 |
| B. 主圖也成為 `SubPane` 的一種 | 統一清單 | 概念一致 | 主圖的圖例、價格刻度、最新價標籤、通道與均線都要搬進新類別，改動大 |

**選擇 A**，並把位置計算集中到 `PaneLayout`。

## 設計

### 元件架構圖

```mermaid
flowchart TB
  subgraph screenLayer["screens"]
    chart["ChartScreen<br/>依 paneOrder 產生副圖<br/>計算 pricePaneIndex"]:::changed
  end
  subgraph widgetLayer["widgets"]
    sheet["IndicatorSheet<br/>「圖表順序」區塊"]:::changed
    cc["CandleChart<br/>+pricePaneIndex"]:::changed
    layout["PaneLayout<br/>各圖位置與分隔線"]:::new
    painter["CandleChartPainter"]:::changed
  end
  subgraph stateLayer["state"]
    appState["AppState<br/>paneOrder / movePaneBy / setPaneOrder"]:::changed
  end
  subgraph dataLayer["data"]
    store["SettingsStore<br/>paneOrder（字串清單）"]:::changed
  end
  subgraph modelLayer["models"]
    order["pane_order.dart<br/>ChartPane、parsePaneOrder、movePane"]:::new
  end

  sheet --> appState
  chart --> appState
  chart --> cc
  cc --> layout
  cc --> painter
  painter --> layout
  appState --> order
  appState --> store
  store --> order

  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### 流程圖：移動一個圖

```mermaid
sequenceDiagram
  actor U as 使用者
  participant S as IndicatorSheet
  participant AS as AppState
  participant SS as SettingsStore
  participant C as ChartScreen
  participant CC as CandleChart

  U->>S: 按某一列的上移
  S->>AS: movePaneBy(pane, -1)
  AS->>AS: movePane(order, pane, -1)
  alt 已在最上方（回傳 null）
    AS-->>S: false（按鈕本來就是停用）
  else 可移動
    AS->>AS: setPaneOrder(next)：驗證每個圖恰好一次
    AS-->>C: notifyListeners()
    AS->>SS: savePaneOrder(next)
    C->>C: 依 paneOrder 走訪，跳過未開啟的副圖
    C->>CC: subPanes + pricePaneIndex
    CC->>CC: PaneLayout 計算位置，圖例跟著移動
  end
```

### 流程圖：由順序產生副圖與主圖位置

```mermaid
flowchart TD
  A["subPanes = []，pricePaneIndex = 0"] --> B{"下一個 pane?"}
  B -- 沒有 --> Z["CandleChart(subPanes, pricePaneIndex)"]
  B -- 有 --> C{"pane == price?"}
  C -- 是 --> D["pricePaneIndex = subPanes.length"]
  C -- 否 --> E{"_subPane(pane) 不是 null?<br/>（該副圖已開啟）"}
  E -- 是 --> F["subPanes.add(...)"]
  E -- 否 --> B
  D --> B
  F --> B
```

### 流程圖：讀取保存的順序

```mermaid
flowchart TD
  A["prefs.getStringList('paneOrder')"] --> B{"有資料且型別正確?"}
  B -- 否 --> D["null → 預設順序"]
  B -- 是 --> C{"每個名稱都認得且不重複?"}
  C -- 否 --> D
  C -- 是 --> E["缺少的 ChartPane 依預設順序補在最後"]
  E --> F["使用該順序"]
```

### 類別圖

```mermaid
classDiagram
  class ChartPane {
    <<enumeration>>
    price
    volume
    delta
    rsi
    macd
    +String label
    +List~ChartPane~ defaultOrder$
  }
  class PaneOrderFunctions {
    <<utility>>
    +isValidPaneOrder(order) bool
    +parsePaneOrder(names) List~ChartPane~
    +movePane(order, pane, step) List~ChartPane~
  }
  class AppState {
    +List~ChartPane~ paneOrder
    +movePaneBy(pane, step) Future~bool~
    +setPaneOrder(order) Future~bool~
  }
  class SettingsStore {
    +loadPaneOrder() Future
    +savePaneOrder(order) Future
  }
  class CandleChart {
    +List~SubPane~ subPanes
    +int pricePaneIndex
  }
  class CandleChartPainter {
    +int pricePaneIndex
  }
  class PaneLayout {
    +double plotHeight
    +int subPaneCount
    +int pricePaneIndex
    +priceTop double
    +priceBottom double
    +subHeight double
    +subPaneTop(k) double
    +separators List~double~
  }

  AppState --> ChartPane : 持有順序
  AppState ..> PaneOrderFunctions : movePane / isValidPaneOrder
  SettingsStore ..> PaneOrderFunctions : parsePaneOrder
  ChartScreen ..> ChartPane : 依序走訪
  ChartScreen ..> CandleChart : 建立
  CandleChart ..> PaneLayout : 圖例位置
  CandleChartPainter ..> PaneLayout : 繪製位置
  IndicatorSheet ..> AppState : movePaneBy
```

`PaneOrderFunctions` 不是實際類別，代表 `pane_order.dart` 的頂層函式。`parsePaneOrder`／`movePane` 的回傳值可為 `null`。

### 版面計算

設 `n` 為副圖數、`k = pricePaneIndex`（限制在 0..n）、`h` 為副圖高、`H` 為主圖高：

- `priceTop = k × h`，`priceBottom = priceTop + H`
- 副圖 `i` 的上緣：`i < k` 時為 `i × h`，否則為 `priceBottom + (i − k) × h`
- 分隔線：所有圖的上緣中大於 0 的值

主圖的 `yOf()` 加上 `priceTop`；裁切範圍、價格刻度、十字線、最新價標籤都以 `priceTop..priceBottom` 為界。

### 資料與保存

| key | 型別 | 預設 | 損毀時 |
| --- | --- | --- | --- |
| `paneOrder` | `List<String>`（`ChartPane.name`） | `price, volume, delta, rsi, macd` | 未知或重複的名稱、型別不符 → 預設順序；缺少的補在最後 |

## 對既有程式的影響

- `CandleChart`／`CandleChartPainter` 新增 `pricePaneIndex`（預設 0，維持原行為）；`shouldRepaint` 納入。
- `ChartScreen` 的副圖建立改由 `_subPane()` 依順序產生。
- 主圖圖例的 OHLC 文字加上 `Key('price-legend')`，供測試定位。
- 新增副圖類型時，除了 `SubPane` 子類別，還要在 `ChartPane` 加一個值，並在 `_subPane()` 與 `IndicatorSheet._paneShown()` 補分支（皆為 `switch`，解析器會提醒）。

## 測試計畫

- `test/models/pane_order_test.dart`：解析與補齊、未知或重複名稱、上下移動與邊界、合法性檢查。
- `test/widget/pane_layout_test.dart`：主圖在上、中、下及沒有副圖時的位置與分隔線，超出範圍的 index 會被限制。
- `test/state/app_state_test.dart`：預設順序、移動後保存、邊界與不合法順序不通知、損毀資料。
- `test/widget/app_flow_test.dart`：未開啟標示、最上方的上移停用、移動 RSI 與主圖後各圖例的上下位置與 `pricePaneIndex`。

## 未決事項

- 拖曳分隔線調整各圖高度、各圖垂直平移／縮放（本次未納入）。
- 是否需要「每個商品／週期各自記住順序」（`CLAUDE.md`「後續功能」第 3 項）。

## 決策紀錄

- 本文件為實作後補寫（「設計先行」規則在此功能之後才建立）。
