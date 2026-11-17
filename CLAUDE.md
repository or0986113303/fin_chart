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
| Web 執行 | `flutter run -d web-server --web-port 8080`，再用 Windows 瀏覽器開 http://localhost:8080 |
| Android APK | `flutter build apk --debug` |
| 顯示上次工作紀錄 | `scripts/session_show.sh` |

所有測試與解析器輸出都會存到 `.dev/logs/`：
`test-latest.log`、`analyze-latest.log`，以及對應的 `*-latest.status`（含 exit code）。

## 開發流程（每次修改都要走完）

1. **先寫或更新測試**：新增邏輯（指標計算、資料解析、狀態變更）時，同時在 `test/` 補上單元測試。
2. **執行 `scripts/check.sh`**，不要只憑閱讀判斷程式正確。
3. **失敗時讀記錄檔**：讀 `.dev/logs/analyze-latest.log` 與 `.dev/logs/test-latest.log` 的完整內容，
   說明失敗的根本原因，提出解法後再修改。
4. **修改後重新執行 `scripts/check.sh`**，重複步驟 3–4，直到解析器零問題、測試全數通過。
   同一個問題連續三輪仍未解決時，停下來向使用者說明嘗試過的做法與卡住的原因。
5. **不可為了通過而削弱檢查**：不刪除或跳過失敗的測試、不放寬斷言、
   不加 `// ignore:`、不修改 `analysis_options.yaml` 來隱藏問題；確有必要時先徵得使用者同意。

（以下 hooks 需先執行過 `scripts/install_dev_config.sh` 才會啟用；未啟用時請自行在每次修改後執行 `scripts/check.sh`，並在開始時執行 `scripts/session_show.sh`。）

每次用 Edit / Write 修改 `.dart` 檔後，hook 會自動排版並對該檔執行 `dart analyze`；
有 error 或 warning 時會直接回報，請立即修正後再繼續。

## Git 分支

- `develop`：日常開發的預設分支，所有 commit 都先進這裡。
- `main`：只放穩定版本；由 `develop` 在 `scripts/check.sh` 全數通過時合併過來，不直接在 `main` 上 commit。
- 較大的功能可從 `develop` 開 `feature/<名稱>` 分支，完成並通過檢查後合併回 `develop`。
- Commit 前需確認 `scripts/check.sh` 通過；commit 訊息使用英文（見 Response Language）。

## 工作階段紀錄（每次開啟專案都要接續上次進度）

- **開始時**：SessionStart hook 會顯示 `docs/SESSION_LOG.md` 最後一段、
  `.dev/session/last_session.md`（上次關閉時的互動摘錄）與最近一次檢查結果。
  先向使用者摘要上次進度與未完成事項，再開始工作。
- **結束前**（使用者表示要收工、或完成一個段落時）：在 `docs/SESSION_LOG.md` 最下方新增一段，
  標題為日期與主題，內容固定三項：**完成**、**現況**（含檢查是否通過）、**下一步**。
- 互動摘錄由 SessionEnd hook 自動保存，不需手動處理。
  需要完整對話時，使用 `last_session.md` 中列出的 `claude --resume <id>`。

## 架構

```
lib/
  main.dart                      進入點：載入設定後啟動 App
  app.dart                       MaterialApp 與主題
  models/candle.dart             K 線資料
  models/indicator_config.dart   均線設定（類型、週期、顏色）
  indicators/moving_average.dart sma() / ema() / movingAverage()，純函式
  data/market_repository.dart    行情來源介面
  data/binance_repository.dart   Binance 公開行情實作
  data/settings_store.dart       SharedPreferences 保存自選與指標
  state/app_state.dart           ChangeNotifier：自選清單、指標清單
  screens/                       watchlist / symbol_search / chart
  widgets/candle_chart.dart      CustomPainter K 線圖與手勢
  widgets/indicator_sheet.dart   指標管理面板
test/                            與 lib/ 對應的單元測試與 Widget 測試
```

原則：
- 指標計算保持為不依賴 Flutter 的純函式，放在 `lib/indicators/`，每個都要有單元測試。
- 畫面不直接呼叫 HTTP；一律透過 `MarketRepository`，測試時以假實作替換。
- 新增市場（台股、美股等）時新增一個 `MarketRepository` 實作，不改動畫面。
- 相依套件維持精簡；新增套件前先說明理由。

## 行情資料

- REST：`https://data-api.binance.vision`（公開行情、免金鑰）
  - K 線：`GET /api/v3/klines?symbol=BTCUSDT&interval=1d&limit=1000`
  - 報價與商品清單：`GET /api/v3/ticker/price`
- 即時串流（尚未實作）：`wss://data-stream.binance.vision/ws/<symbol>@kline_<interval>`

## 後續功能（參考 TradingView，依優先順序）

1. 即時更新：以 WebSocket 更新最後一根 K 線與自選報價。
2. 更多指標：成交量、布林通道、RSI、MACD（副圖）。
3. 每個商品／週期各自記住指標設定與顯示範圍。
4. 自選清單排序、分組、漲跌幅顯示。
5. 畫線工具（趨勢線、水平線）、價格提醒。
6. 其他市場資料來源。

TradingView 僅作為功能與操作方式的參考，不複製其商標、圖示或介面素材。
其開源專案 https://github.com/tradingview （例如 lightweight-charts）可參考圖表互動設計。
