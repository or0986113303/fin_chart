# <主題>

- 日期：YYYY-MM-DD
- 分支：`feature/<名稱>`
- 狀態：草稿／已確認／已實作

## 背景與目標

為什麼要做、使用者看到什麼改變。參考的產品或文件。

## 需求與限制

- 功能需求（使用者能做什麼）
- 非功能需求（效能、資料量、平台）
- 限制（資料來源能提供什麼、既有架構的原則，例如指標必須是純函式）

## 方案比較

| 方案 | 做法 | 優點 | 缺點 |
| --- | --- | --- | --- |
| A | | | |
| B | | | |

**選擇**：方案 ?，理由：……

## 設計

### 元件架構圖

新增的元件標 `:::new`，修改的標 `:::changed`。

```mermaid
flowchart TB
  subgraph screens
    S["ChartScreen"]:::changed
  end
  subgraph widgets
    W["NewWidget"]:::new
  end
  S --> W
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### 流程圖

```mermaid
flowchart TD
  A["使用者操作"] --> B{"條件?"}
  B -- 是 --> C["處理"]
  B -- 否 --> D["略過"]
```

### 類別圖（繼承與相依）

`<|--` 繼承／實作、`*--` 組合、`-->` 關聯（欄位）、`..>` 相依（參數、呼叫、建立）。

```mermaid
classDiagram
  class Base {
    <<abstract>>
  }
  Base <|-- Impl
  Impl ..> Helper : uses
```

### 資料與保存

新增的設定 key、JSON 格式、預設值、資料損毀時的處理。

## 對既有程式的影響

列出會修改的檔案與原因；是否影響既有保存資料的相容性。

## 測試計畫

- 單元測試：
- 狀態／保存：
- Widget 流程：

## 未決事項

## 決策紀錄

實作時與原設計不同的地方，以及原因。
