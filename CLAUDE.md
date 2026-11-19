# fin_chart — 專案指引

Flutter 金融看盤 App，功能方向參考 TradingView 行動版（自選清單 → 圖表 → 指標）。
目標平台：Android 與 Web。開發環境：WSL + VS Code（Remote - WSL）。

## Response Language

- Always reply to the user in Traditional Chinese (繁體中文), including explanations, summaries, and questions.
- Keep code, identifiers, commands, file paths, and error messages as-is (do not translate).
- Write code comments in English.
- Git commit messages and PR descriptions stay in English unless the user asks otherwise.

## 常用指令

| 目的 | 指令 |
| --- | --- |
| 完整檢查（解析器 + 測試） | `scripts/check.sh` |
| 只跑測試（可帶路徑） | `scripts/test.sh [test/indicators]` |
| 只跑解析器 | `scripts/analyze.sh` |
| 自動修正 lint 與排版後再分析 | `scripts/analyze.sh --fix` |
| Web 執行 | `flutter run -d web-server --web-port 8080`，再用 Windows 瀏覽器開 http://localhost:8080（VS Code 見下方說明） |
| Android APK | `flutter build apk --debug` |
| 顯示上次工作紀錄 | `scripts/session_show.sh` |

**VS Code 執行網頁版**（`.vscode/launch.json`，來源 `dev_config/vscode/launch.json`）：
- 「Web（不偵錯，可重新整理）」：預設使用。`noDebug: true`，瀏覽器 F5 重新整理可正常重新載入。
- 「Web 偵錯」：需要中斷點時才用。VS Code 偵錯會以 `flutter run --start-paused` 啟動，App 每次啟動都停在 `main()` 前，
  等偵錯器送出繼續執行；**瀏覽器重新整理後的新實例不會被繼續執行，畫面只剩白底與頂端載入條**。
  此模式下改用熱重新啟動（Ctrl+Shift+F5，或 `flutter run` 終端機按 `R`），不要按瀏覽器重新整理。
  這是開發工具的行為，App 程式碼無法修正（`main()` 根本未執行）。

所有測試與解析器輸出都會存到 `.dev/logs/`：
`test-latest.log`、`analyze-latest.log`，以及對應的 `*-latest.status`（含 exit code）。

## 設計先行（實作前必做）

新功能、跨多個檔案的修改、改變資料流或類別結構時，**先設計、留下文件，再寫測試與程式**。
只改單一函式內部邏輯、文字、樣式或單純修 bug 時可省略，但若改到下列圖中畫出的結構，仍要同步更新圖。

1. **思考與推理**：在 `docs/design/<主題>.md`（從 `docs/design/_template.md` 複製）寫下
   背景與目標、需求與限制、**至少兩個方案的比較與選擇理由**、對既有程式的影響、測試計畫、未決事項。
   需求不明確時先向使用者確認，不要自行假設後直接實作。
2. **畫 UML 圖**（Mermaid，寫在同一份 Markdown 的 ```` ```mermaid ```` 區塊）：
   - **元件架構圖**：`flowchart`，以 `subgraph` 分層（screens／widgets／state／data／indicators／models），
     箭頭表示「使用／呼叫」；新增或修改的元件以 `:::new`／`:::changed` 標示。
   - **流程圖**：主要操作或資料流程，用 `flowchart TD`（含判斷分支）或 `sequenceDiagram`（跨元件的呼叫順序）。
   - **類別圖**：`classDiagram`，同時表示繼承與相依：
     `<|--` 繼承／實作、`*--` 組合（擁有）、`-->` 關聯（持有欄位）、`..>` 相依（參數、呼叫、建立）；
     `sealed`、`abstract`、`enum` 用 `<<sealed>>`、`<<abstract>>`、`<<enumeration>>` 標示。只畫與本設計相關的類別與成員。
3. **先向使用者摘要設計**（選擇的方案與理由、圖中的主要變化），再開始實作。
4. **實作與設計不一致時，先更新設計文件**再改程式；文件最後的「決策紀錄」寫下改變的原因。
5. **整體架構圖** `docs/design/architecture.md` 描述目前 `develop` 的全貌；功能改到其中的元件、流程或類別時，
   在同一個分支一併更新。設計文件與程式一起 commit，並在 `docs/design/README.md` 的索引加一行。

圖的語法要能被 Mermaid 解析：標籤含中文、括號或符號時用雙引號包住（例如 `A["ChartScreen（畫面）"]`），
`classDiagram` 的泛型寫成 `List~double~`。VS Code 需安裝「Markdown Preview Mermaid Support」才能在預覽中看到圖。

## 開發流程（每次修改都要走完）

0. **依「設計先行」完成設計文件**（適用時）。
1. **先寫或更新測試**：新增邏輯（指標計算、資料解析、狀態變更）時，同時在 `test/` 補上單元測試。
2. **執行 `scripts/check.sh`**，不要只憑閱讀判斷程式正確。
3. **失敗時讀記錄檔**：讀 `.dev/logs/analyze-latest.log` 與 `.dev/logs/test-latest.log` 的完整內容，
   說明失敗的根本原因，提出解法後再修改。
4. **修改後重新執行 `scripts/check.sh`**，重複步驟 3–4，直到解析器零問題、測試全數通過。
   同一個問題連續三輪仍未解決時，停下來向使用者說明嘗試過的做法與卡住的原因。
5. **不可為了通過而削弱檢查**：不刪除或跳過失敗的測試、不放寬斷言、
   不加 `// ignore:`、不修改 `analysis_options.yaml` 來隱藏問題；確有必要時先徵得使用者同意。
6. **`.dart` 檔一律用 Edit / Write 工具修改**，不用 Bash（`sed`、heredoc、Python 等腳本）改寫或產生。
   原因：專案位於 `/mnt/e`（9p 掛載），VS Code 的 Dart 分析服務收不到 Bash 寫入造成的檔案變更，
   會沿用舊內容並在 Problems 面板顯示不存在的錯誤，按 F5 時被誤判為建置錯誤；
   而且下方的 PostToolUse hook 只在 Edit / Write 時觸發，Bash 修改的檔案會略過即時解析。
   大範圍改動就分成多次 Edit，或用 Write 重寫整個檔案。
   若 Problems 面板與 `scripts/analyze.sh` 結果不一致，請使用者執行「Dart: Restart Analysis Server」。

（以下 hooks 需先執行過 `scripts/install_dev_config.sh` 才會啟用；未啟用時請自行在每次修改後執行 `scripts/check.sh`，並在開始時執行 `scripts/session_show.sh`。）

每次用 Edit / Write 修改 `.dart` 檔後，hook 會自動排版並對該檔執行 `dart analyze`；
有 error 或 warning 時會直接回報，請立即修正後再繼續。

## Git 分支

- `develop`：日常開發的預設分支，所有 commit 都先進這裡。
- `main`：只放穩定版本；由 `develop` 在 `scripts/check.sh` 全數通過時合併過來，不直接在 `main` 上 commit。
- 工作分支一律從 `develop` 開出，完成並通過檢查後合併回 `develop`。分支名稱依用途：
  - **新功能**：`feature/xxx-yyy-zzz`（例如 `feature/websocket-live-update`）
  - **修正問題**：`fix/xxx-yyy-zzz`（例如 `fix/web-reload-blank-chart`）
  - `xxx-yyy-zzz` 為小寫英文單字以 `-` 連接（kebab-case），簡短描述內容；不使用底線、空白或中文。
  - 只改文件、規則或開發設定時，視內容歸為 `feature/`（新增規則或工具）或 `fix/`（修正錯誤）。
- **合併回 `develop` 前必須先寫交接筆記**：在該分支上於 `docs/SESSION_LOG.md` 新增一段
  （格式見「工作階段紀錄」），並 commit 到該分支，之後才執行合併。
  筆記內容涵蓋這個分支的所有工作；「現況」寫合併前的檢查結果與分支狀態。
  由 `dev_config/git/hooks/check_session_log.sh` 強制：合併到 `develop` 時，若被合併的分支自分岔點以來
  沒有修改 `docs/SESSION_LOG.md`，合併會被取消（`pre-merge-commit`，以及解決衝突後的 `git commit`）。
  快轉合併不會執行 hook，因此安裝腳本對 `develop` 與 `main` 都設定了 `mergeOptions=--no-ff`
  （`develop` → `main` 的合併也會先跑 `scripts/check.sh`）；不要用 `--ff-only` 繞過。
- **`develop` 合併到 `main` 後自動同步**：`--no-ff` 會讓 `main` 多一個合併提交，
  `dev_config/git/hooks/sync_develop.sh`（由 `post-merge`、`post-commit` 呼叫）會在合併到 `main` 後
  把 `develop` 快轉到 `main`，兩者指向同一個提交，不產生新提交也不刪除分支。
  只在 `develop` 是 `main` 的祖先時才移動；`develop` 有尚未發布的提交（例如 hotfix 直接合併到 `main`）時不動。
  hook 未啟用時手動執行：`git checkout develop && git merge --ff-only main`。
- Commit 前需確認 `scripts/check.sh` 通過；commit 訊息使用英文（見 Response Language）。
- **自動檢查**：`dev_config/git/hooks/pre-commit` 會在每次 `git commit` 前執行 `scripts/check.sh`
  （解析器 + 全部測試），未通過就取消提交；`pre-merge-commit` 對合併提交做同樣檢查。
  由 `scripts/install_dev_config.sh` 設定 `git config core.hooksPath dev_config/git/hooks` 啟用。
  檢查的是工作目錄的內容，不只暫存區。
- **不可用 `git commit --no-verify` 或 `-n` 略過檢查**（同開發流程第 5 點）；確有必要時先徵得使用者同意。

## 工作階段紀錄（每次開啟專案都要接續上次進度）

- **開始時**：SessionStart hook 會顯示 `docs/SESSION_LOG.md` 最後一段、
  `.dev/session/last_session.md`（上次關閉時的互動摘錄）與最近一次檢查結果。
  先向使用者摘要上次進度與未完成事項，再開始工作。
- **結束前**（使用者表示要收工、或完成一個段落時）：在 `docs/SESSION_LOG.md` 最下方新增一段，
  標題為日期與主題，內容固定三項：**完成**、**現況**（含檢查是否通過）、**下一步**。
- **分支合併回 `develop` 前**：同樣要先完成一段交接筆記並 commit 到該分支（見「Git 分支」）。
  使用者要求合併時，若該分支還沒有這段筆記，先寫好、commit，再合併。
- 互動摘錄由 SessionEnd hook 自動保存，不需手動處理。
  需要完整對話時，使用 `last_session.md` 中列出的 `claude --resume <id>`。

## 架構

```
lib/
  main.dart                      進入點：AppState.load() 後以 BinanceRepository 啟動 App
  app.dart                       FinChartApp：MaterialApp、深色 M3 主題（seed 0xFF2962FF）；依 AppRoute 建立頁面與初始堆疊
  routing/app_routes.dart        AppRoute（sealed）：HomeRoute `/`、ChartRoute `/chart/<SYMBOL>?interval=<iv>`；parse() / location，
                                 網頁版的網址即路由名稱，重新整理後依此還原圖表頁；ChartRoute.intervals 為週期清單
  models/candle.dart             K 線（OHLCV + takerBuyVolume 主動買量，可為 null）、Candle.fromBinance()
  models/indicator_config.dart   均線設定（MaType sma/ema、週期 2–999、ARGB 顏色、palette）
  models/macd_config.dart        MACD 設定（enabled、fast/slow/signal、isValid）
  models/rsi_config.dart         RSI 設定（enabled、period 2–999，預設 14；超買 70／超賣 30）
  models/volume_config.dart      成交量設定（enabled、均線週期 2–999，預設 20）
  models/bollinger_config.dart   布林通道設定（enabled、週期 2–999 預設 20、倍數 0.1–10 預設 2）
  models/delta_config.dart       成交量差 Delta 設定（enabled）
  models/cvd_config.dart         累積成交量差 CVD 設定（enabled、reset：CvdReset none/daily/weekly，UTC）
  models/pane_order.dart         ChartPane（price / volume / delta / rsi / macd）圖表上下順序；parsePaneOrder()、movePane()
  indicators/moving_average.dart sma() / ema() / movingAverage()，純函式
  indicators/macd.dart           macd() → MacdResult（macd / signal / histogram），純函式
  indicators/rsi.dart            rsi()：Wilder 平滑，第 period 根開始有值，無漲跌時為 50，純函式
  indicators/bollinger.dart      bollinger() → BollingerResult（middle / upper / lower），母體標準差，純函式
  indicators/volume_delta.dart   volumeDelta()（2·主動買量 − 成交量）、cumulativeDelta()（累計值，畫成連接線），
                                 依 CvdReset 在 UTC 日／週重置；以 K 線層級的主動買量估算，不是逐筆 footprint
  data/market_repository.dart    行情來源介面 + MarketDataException
  data/binance_repository.dart   Binance 實作；parseKlines() / parsePrices() 為可單測的頂層函式
  data/settings_store.dart       SharedPreferences：watchlist / indicators / macd / rsi / volume / bollinger / delta / cvd（JSON）、paneOrder（字串清單）
  state/app_state.dart           ChangeNotifier：自選清單、均線清單、布林通道、成交量／Delta／CVD／RSI／MACD 設定、圖表順序，變更即保存
  util/format.dart               formatPrice()（依價位決定小數位）、formatVolume()（K/M/B）、formatSignedVolume()（正值加 +）、formatTime()
  screens/watchlist_screen.dart  首頁：自選清單與報價（下拉重新整理）
  screens/symbol_search_screen.dart  從 fetchPrices() 的商品代碼中搜尋（最多顯示 100 筆）
  screens/chart_screen.dart      週期切換（15m/1h/4h/1d/1w）、載入 K 線、計算指標後交給 CandleChart
  widgets/candle_chart.dart      CandleChart（手勢狀態）+ CandleChartPainter（主圖 + 通道 + 多個副圖）
  widgets/indicator_sheet.dart   指標管理底部面板（新增／刪除均線；布林通道、成交量、Delta、CVD、RSI、MACD 開關與參數；圖表順序）
test/
  indicators/                    sma / ema / macd / rsi / bollinger / volume_delta 數值測試
  util/                          格式化函式
  data/                          Binance 回應解析（用 http MockClient）
  state/                         AppState 行為與持久化
  widget/app_flow_test.dart      主要操作流程；內含 FakeRepository
```

原則：
- 指標計算保持為不依賴 Flutter 的純函式，放在 `lib/indicators/`，每個都要有單元測試。
  輸出與輸入等長的 `List<double?>`，資料不足的位置為 `null`（圖表依此跳過不畫）。
- 畫面不直接呼叫 HTTP；一律透過 `MarketRepository`，測試時以假實作替換。
- 新增市場（台股、美股等）時新增一個 `MarketRepository` 實作，不改動畫面。
- 相依套件維持精簡；新增套件前先說明理由。

## 實作慣例與注意事項

- **Material 匯入**：本專案使用 `package:material_ui/material_ui.dart`，
  **不是** `package:flutter/material.dart`。新檔案請沿用相同匯入（`gestures`、`foundation` 仍從 `flutter/` 匯入）。
- **狀態傳遞**：不使用 provider 等套件。`AppState` 與 `MarketRepository` 由建構子一路往下傳
  （`FinChartApp` → `WatchlistScreen` → `ChartScreen` → `IndicatorSheet`），畫面以 `ListenableBuilder` 監聽。
- **AppState 變更方法**：先驗證，不合法回傳 `false` 且不改狀態；合法時更新 → `notifyListeners()` → 寫入 `SettingsStore`。
  均線以 `id`（`'<type>-<period>'`）去重複並依週期排序。新增設定類型時照同樣模式，並在 `SettingsStore` 加 key；
  讀取失敗或資料損毀一律回傳 `null`，由 `AppState` 退回預設值。
- **指標接到圖表的流程**：`ChartScreen._buildChart()` 用收盤價算出指標，
  主圖疊加線包成 `ChartOverlay`，主圖通道（上／中／下軌 + 填色，例如布林通道）包成 `ChartBand`，
  副圖包成 `SubPane`（sealed：`VolumePane`、`DeltaPane`、`RsiPane`、`MacdPane`），
  `CandleChart` 本身不做指標計算。上下順序（含主圖）由 `AppState.paneOrder` 決定，預設主圖 → 成交量 → Delta／CVD → RSI → MACD；
  `ChartScreen._subPane()` 依序產生已開啟的副圖，主圖位置以 `CandleChart.pricePaneIndex`（排在主圖上方的副圖數）傳入，
  各圖的上緣由 `PaneLayout` 計算。新增副圖類型時，也要在 `ChartPane` 加一個值（舊的已保存順序會自動補在最後）。
  `DeltaPane` 同時放 Delta 柱狀圖與 CVD 連接線（`DeltaConfig`、`CvdConfig` 任一開啟就顯示，另一個傳 `null`），
  兩者各自縮放；顯示 CVD 時右側刻度標示 CVD（線的顏色），否則標示 Delta。
  Delta／CVD 由成交量與 `takerBuyVolume` 計算，沒有主動買量的資料來源會顯示「—」。
  新增副圖指標時：新增一個 `SubPane` 子類別，並在 `CandleChartPainter` 的 `_range()`、`_drawAxisLabels()`、
  繪製用的 `switch` 與 `_SubPaneLegend` 補上對應分支（sealed class 會讓解析器提醒漏掉的地方）。
- **圖表座標**：`visible` = 畫面可見根數（最少 10），`offset` = 最新一根右側被捲出畫面的根數（0 表示貼齊最新）。
  副圖合計高度依數量：1 個 30%、2 個以上 50%（`subPaneShare()`），各副圖等高；右側價格軸寬 64、底部時間軸高 22。
  拖曳、縮放、長按十字線的狀態都在 `_CandleChartState`，主圖與副圖共用。
- **頁面導覽**：需要能在重新整理後還原的頁面一律用具名路由（`Navigator.pushNamed(ChartRoute(...).location)`），
  不用匿名的 `MaterialPageRoute` push；新增這類頁面時在 `AppRoute` 加子類別並補 `parse()`、`FinChartApp._buildRoute()`。
  頁面內狀態改變但要反映在網址時（例如切換週期），用 `SystemNavigator.routeInformationUpdated(..., replace: true)`。
  暫時性的選擇畫面（例如搜尋商品）可維持匿名路由。網址使用預設的 hash 形式（`/#/chart/...`）。
- **非同步載入**：`ChartScreen` 以 `_requestId` 丟棄過期的回應；`await` 之後一律先檢查 `mounted`。
- **解析器**：開啟 `strict-casts`，JSON 取值要明確轉型（`as int`、`as String`）；字串用單引號；函式要宣告回傳型別。
- **測試**：用到設定保存的測試先呼叫 `SharedPreferences.setMockInitialValues({})`；
  Widget 測試用 `FakeRepository`（正弦波假資料）並以 `Key(...)` 找元件（例如 `Key('indicators-button')`）。
  測試名稱與 UI 文字使用中文。
- **註解語言**：早期檔案的註解是中文，新寫或改寫的註解用英文（見 Response Language）。
- **開發設定檔**：`.claude/` 與 `.vscode/` 是由 `dev_config/` 複製過去的副本（內容相同）；
  git hooks 則直接使用 `dev_config/git/hooks/`（不複製，修改後立即生效）。
  要修改 hooks 或 VS Code 設定時，改 `dev_config/` 下的檔案，再執行 `scripts/install_dev_config.sh` 同步。
- **環境**：`scripts/_env.sh` 會把 `~/development/flutter/bin` 與 `~/Android/Sdk` 加進 PATH，
  所以腳本在未載入 `~/.bashrc` 的情況下也能跑；直接呼叫 `flutter` 時若找不到指令，改用 `scripts/` 下的腳本。
  `bootstrap.sh` 是 WSL 一次性安裝腳本（Flutter SDK、Android SDK、產生平台檔），日常開發不需要動它。

## 行情資料

- REST：`https://data-api.binance.vision`（公開行情、免金鑰）
  - K 線：`GET /api/v3/klines?symbol=BTCUSDT&interval=1d&limit=1000`
  - 報價與商品清單：`GET /api/v3/ticker/price`
- 即時串流（尚未實作）：`wss://data-stream.binance.vision/ws/<symbol>@kline_<interval>`

## 後續功能（參考 TradingView，依優先順序）

1. 即時更新：以 WebSocket 更新最後一根 K 線與自選報價。
2. 更多指標：其他技術指標（布林通道、成交量、Delta、CVD、RSI、MACD 已完成）。
3. 每個商品／週期各自記住指標設定與顯示範圍。
4. 自選清單排序、分組、漲跌幅顯示。
5. 畫線工具（趨勢線、水平線）、價格提醒。
6. 其他市場資料來源。

TradingView 僅作為功能與操作方式的參考，不複製其商標、圖示或介面素材。
其開源專案 https://github.com/tradingview （例如 lightweight-charts）可參考圖表互動設計。
