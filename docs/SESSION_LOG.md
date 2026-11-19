# 工作交接筆記（SESSION_LOG）

每次結束工作前，在檔案最下方新增一段。格式固定為「完成 / 現況 / 下一步」，
下次開啟專案時會自動顯示最後 60 行。

---

## 2026-11-17　專案建立

**完成**
- 建立專案骨架：自選商品清單、K 線圖（拖曳／縮放／長按十字線）、可自訂 MA / EMA 均線（預設 MA100、MA200）。
- 行情來源：Binance 公開行情 `data-api.binance.vision`（免金鑰）。
- 測試：均線計算、Binance 回應解析、狀態保存、主要操作流程的 Widget 測試。
- 開發流程：`scripts/check.sh`（解析器 + 測試，輸出存 `.dev/logs/`）、Claude Code hooks、VS Code tasks。

**現況**
- 程式碼與測試是在沒有 Flutter SDK 的環境中寫成，**尚未實際執行過** `flutter analyze` 與 `flutter test`。

**下一步**
0. 若尚未執行：`bash scripts/install_dev_config.sh`（安裝 .vscode/ 與 .claude/ 設定）。
1. 執行 `scripts/check.sh`，依 `.dev/logs/analyze-latest.log`、`.dev/logs/test-latest.log` 修正到全部通過。
2. 以 Web（`flutter run -d web-server`）與 Android 實機各跑一次，確認圖表操作手感。
3. 之後的功能候選見 `CLAUDE.md` 的「後續功能」。

## 2026-11-19　MACD 副圖、commit 前自動檢查、合併至 develop

**完成**
- MACD 副圖指標（`e291c1d`）：`lib/indicators/macd.dart` 純函式、`MacdConfig` 設定與保存、圖表下方 30% 副圖（柱狀圖 + MACD／訊號線，共用捲動、縮放與十字線）、指標面板可開關與調整 12 / 26 / 9 參數；新增 13 個測試。
- `CLAUDE.md`：架構補上 MACD、`util/format.dart`；新增「實作慣例與注意事項」（`material_ui` 匯入、狀態傳遞方式、圖表座標、測試寫法、`dev_config/` 與 `.claude/` 的關係等）。
- Git hooks（`3f71fcd`）：`dev_config/git/hooks/pre-commit`、`pre-merge-commit` 在每次 commit／合併前執行 `scripts/check.sh`，未通過即取消；由 `scripts/install_dev_config.sh` 設定 `core.hooksPath` 啟用（本機已啟用）。安裝腳本註解改為英文。
- 安全性檢查（branch 相對 `main`）：未發現需修正的問題。`/security-review` 因 repo 沒有 remote（缺 `origin/HEAD`）無法直接執行，改為手動檢查同範圍。
- `feature/new-analyze-feature` 以 `--no-ff` 合併至 `develop`（`2fc57e1`），並從 `develop` 開出 `feature/dev-setup`。

**現況**
- 目前分支 `feature/dev-setup`；`develop` 在 `2fc57e1`，`main` 仍在 `1125c86`。
- `scripts/check.sh` 通過：解析器零問題、37 個測試全數通過（合併時由 pre-merge-commit hook 執行）。
- MACD 尚未在瀏覽器或 Android 實機上實際操作過。
- 專案尚未設定 git remote。

**下一步**
1. `flutter run -d web-server --web-port 8080` 實際操作 MACD 副圖（拖曳、縮放、長按十字線、參數調整）。
2. 確認無誤後將 `develop` 合併到 `main`。
3. 視需要刪除已合併的 `feature/new-analyze-feature`；設定 remote 後推送 `main`、`develop`。
4. 下一個功能候選：WebSocket 即時更新（`CLAUDE.md`「後續功能」第 1 項）或成交量／布林通道／RSI。

## 2026-11-19　成交量／RSI 副圖、合併前交接筆記檢查

**完成**
- `feature/rsi-volume`（已合併至 `develop`，`f889718`；當時尚無本規則，補記於此）：
  - `lib/indicators/rsi.dart`（Wilder 平滑）、`formatVolume()`（K/M/B）；`RsiConfig`、`VolumeConfig` 設定與保存。
  - 圖表改為可堆疊多個副圖（sealed `SubPane`：`VolumePane`、`RsiPane`、`MacdPane`），由上而下為成交量 → RSI → MACD，共用捲動、縮放與十字線；副圖合計 1 個 30%、2 個以上 50%。
  - 指標面板新增成交量（均線週期，預設 20）與 RSI（週期，預設 14）的開關與參數；新增 22 個測試（共 59 個）。
  - `CLAUDE.md` 開發流程第 6 點：`.dart` 檔一律用 Edit / Write 修改。原因是以 Bash 寫入 `/mnt/e` 的檔案，VS Code 的 Dart 分析服務收不到變更，Problems 面板出現不存在的錯誤，按 F5 被誤判為建置錯誤（`Dart: Restart Analysis Server` 可恢復）。
- `feature/session-log-rule`（本分支，`888cf78`）：
  - 規則：分支合併回 `develop` 前，必須先在該分支寫好本檔的交接筆記並 commit。
  - `dev_config/git/hooks/check_session_log.sh`：合併到 `develop` 時，被合併分支若未修改本檔即取消合併。`pre-merge-commit` 執行時尚無 `MERGE_HEAD`，改由 `GIT_REFLOG_ACTION` 取得分支；解決衝突後的 `git commit` 則用 `MERGE_HEAD`。已在暫存 clone 驗證 6 種情境。
  - `install_dev_config.sh` 設定 `branch.develop.mergeOptions=--no-ff`（快轉合併不會執行 hook）。

**現況**
- 本分支 `feature/session-log-rule` 準備合併至 `develop`；`main` 仍在 `1125c86`。
- `scripts/check.sh` 通過：解析器零問題、59 個測試全數通過。
- 成交量、RSI、MACD 副圖都尚未在瀏覽器或 Android 實機上實際操作過。
- 已合併但未刪除的分支：`feature/new-analyze-feature`、`feature/dev-setup`、`feature/rsi-volume`。

**下一步**
1. 按 F5（Web）實際操作三種副圖：拖曳、縮放、長按十字線、參數調整，以及三個副圖同時開啟時的版面。
2. 確認無誤後將 `develop` 合併到 `main`。
3. 刪除已合併的功能分支；設定 remote 後推送 `main`、`develop`。
4. 下一個功能候選：WebSocket 即時更新（`CLAUDE.md`「後續功能」第 1 項）或布林通道。
5. 考慮把開發目錄移到 WSL 檔案系統（`~/projects/fin_chart`），避免 `/mnt/e` 的檔案監看問題。

## 2026-11-19　清理分支、develop 合併至 main、main 改用 --no-ff

**完成**
- 刪除已合併的功能分支：`feature/new-analyze-feature`、`feature/dev-setup`、`feature/rsi-volume`、`feature/session-log-rule`。
- `develop` 以 `--no-ff` 合併至 `main`（`cdffaae`），合併前 `scripts/check.sh` 通過；`main` 現含 MACD／RSI／成交量副圖與所有開發流程設定。
- `feature/main-no-ff`（本分支，`f827a41`）：`install_dev_config.sh` 對 `develop` 與 `main` 都設定 `mergeOptions=--no-ff`，使 `develop` → `main` 的合併也一定產生合併提交並執行 hook；已在暫存 repo 驗證不加參數的 `git merge` 會產生合併提交。`CLAUDE.md` 同步說明。

**現況**
- 本分支 `feature/main-no-ff` 準備合併至 `develop`；`main` 在 `cdffaae`。
- `scripts/check.sh` 通過：解析器零問題、59 個測試全數通過。
- 三種副圖仍未在瀏覽器或 Android 實機上實際操作過（已先合併至 `main`）。

**下一步**
1. 按 F5（Web）實際操作三種副圖；有問題時開 `feature/` 分支修正，再依流程合併回 `develop`、`main`。
2. 合併本分支後，視需要再將 `develop` 合併至 `main`，並刪除 `feature/main-no-ff`。
3. 設定 remote 後推送 `main`、`develop`。
4. 下一個功能候選：WebSocket 即時更新（`CLAUDE.md`「後續功能」第 1 項）或布林通道。
5. 考慮把開發目錄移到 WSL 檔案系統（`~/projects/fin_chart`）。

## 2026-11-19　develop 合併到 main 後自動對齊

**完成**
- 刪除已合併的 `feature/main-no-ff`；`develop` 合併至 `main`（`3615957`），未加 `--no-ff` 仍產生合併提交，確認 `branch.main.mergeOptions` 生效。
- `feature/sync-develop-after-main`（本分支，`c68afd5`）：
  - 問題：合併到 `main` 一律 `--no-ff`，`main` 多一個合併提交，`develop` 落後，graph 上出現兩條分岔的線。
  - `dev_config/git/hooks/sync_develop.sh`（由新增的 `post-merge`、`post-commit` 呼叫）：在 `main` 完成合併提交後，若 `develop` 是 `main` 的祖先，就把 `develop` 快轉到 `main`（`git update-ref` 並比對舊值），不產生新提交、不刪除分支；`develop` 有尚未發布的提交時不動。
  - 已在暫存 clone 驗證 4 種情境：一般發布、下一輪功能 → 發布、發布時有衝突（`post-commit`）、hotfix 合併到 `main`（`develop` 不動）。
  - `CLAUDE.md`、`install_dev_config.sh` 同步說明。

**現況**
- 本分支準備合併至 `develop`；`develop` 目前落後 `main` 兩個合併提交（先前兩次發布）。
- `scripts/check.sh` 通過：解析器零問題、59 個測試全數通過。
- 三種副圖仍未在瀏覽器或 Android 實機上實際操作過。

**下一步**
1. 將 `develop` 合併到 `main`，確認 hook 會讓 `develop` 與 `main` 指向同一個提交；之後刪除 `feature/sync-develop-after-main`。
2. 按 F5（Web）實際操作三種副圖。
3. 設定 remote 後推送 `main`、`develop`。
4. 下一個功能候選：WebSocket 即時更新或布林通道。
5. 考慮把開發目錄移到 WSL 檔案系統（`~/projects/fin_chart`）。

## 2026-11-19　布林通道

**完成**
- `feature/bollinger-bands`（本分支，`b8eccd4`）：
  - `lib/indicators/bollinger.dart`：`bollinger()` → `BollingerResult`（中軌 SMA、上／下軌 ± k·母體標準差），純函式並有單元測試。
  - `lib/models/bollinger_config.dart`：enabled、週期 2–999（預設 20）、倍數 0.1–10（預設 2）；`SettingsStore` 新增 `bollinger` key，`AppState.setBollinger()` 照既有模式驗證、通知、保存。
  - 圖表：新增 `ChartBand`（上／中／下軌 + 填色，畫在 K 線後方），價格範圍納入上下軌；圖例顯示 `BB(20, 2) 上 … 中 … 下 …`。
  - 指標面板新增「布林通道（主圖）」區塊：開關、週期、倍數（最多兩位小數），不合法時顯示錯誤且不改設定。
  - 測試：指標數值、AppState 行為與持久化、Widget 開關與重新設定流程。`CLAUDE.md` 同步架構與指標清單。

**現況**
- 本分支準備合併至 `develop`；`develop` 與 `main` 都在 `2d45d0d`。
- `scripts/check.sh` 通過：解析器零問題、72 個測試全數通過。
- 布林通道與三種副圖尚未在瀏覽器或 Android 實機上實際操作過。

**下一步**
1. 按 F5（Web）實際操作布林通道與副圖。
2. 視需要將 `develop` 合併到 `main`，並刪除 `feature/bollinger-bands`。
3. 下一個功能候選：WebSocket 即時更新（`CLAUDE.md`「後續功能」第 1 項）。
4. 設定 remote 後推送 `main`、`develop`；考慮把開發目錄移到 `~/projects/fin_chart`。

## 2026-11-19　設計先行規則與 UML 設計文件

**完成**
- `feature/design-docs-rule`（本分支，`e119d09`）：
  - `CLAUDE.md` 新增「設計先行」：新功能或結構性修改先在 `docs/design/<主題>.md` 寫背景、需求、至少兩個方案的比較與選擇理由、影響、測試計畫，並用 Mermaid 畫元件架構圖、流程圖、類別圖（繼承與相依）；先向使用者摘要設計再實作，不一致時先改文件。開發流程新增第 0 步。
  - `docs/design/_template.md`（範本）、`docs/design/README.md`（索引）、`docs/design/architecture.md`（目前 `develop` 的整體架構：元件圖、4 張流程圖、3 張類別圖、保存資料）。
- 另一個分支 `feature/cvd-delta` 已補寫 Delta／CVD 與圖表順序的設計文件，待本分支合併後再更新整體架構。

**現況**
- 本分支準備合併至 `develop`；只改文件。
- `scripts/check.sh` 通過：解析器零問題、測試全數通過（`develop` 的 72 個）。
- Mermaid 圖尚未實際渲染驗證，需在 VS Code 安裝「Markdown Preview Mermaid Support」後預覽確認。

**下一步**
1. 將 `develop` 合併進 `feature/cvd-delta`，在該分支更新 `architecture.md` 與設計文件索引，寫交接筆記後合併回 `develop`。
2. 預覽所有 Mermaid 圖，修正無法解析的語法。
3. 按 F5（Web）實際操作布林通道、Delta／CVD、圖表排序。

## 2026-11-19　成交量差 Delta／CVD 與圖表順序

**完成**
- `feature/cvd-delta`（本分支）：
  - `7643e7a` Delta／CVD：解析 Binance K 線第 10 欄主動買量（`Candle.takerBuyVolume`）；`volumeDelta()`（2·主動買量 − 成交量）、`cumulativeDelta()`（可選 UTC 每日／每週重置）。同一副圖畫 Delta 紅綠柱狀圖與 CVD 黃色連接線，各自縮放，右側刻度標 CVD；`DeltaConfig`、`CvdConfig` 分別開關並保存。CVD 原為無影線 K 棒，依使用者要求改為連接線並與 Delta 同圖。
  - `7643e7a` 圖表順序：`ChartPane`（price／volume／delta／rsi／macd）順序保存在 `paneOrder`；指標面板「圖表順序」以上移／下移調整，主圖也能移動；`PaneLayout` 計算各圖位置，`CandleChart.pricePaneIndex` 表示主圖位置。
  - `afe4548` 補寫設計文件 `docs/design/volume-delta-cvd.md`、`pane-order.md`；合併 `develop` 後更新 `architecture.md` 與索引。
- 驗證：暫時的 golden 測試渲染確認 Delta＋CVD 副圖與主圖置中排列（測試檔已刪除）。

**現況**
- 本分支已合併 `develop`（含設計先行規則），準備合併回 `develop`。
- `scripts/check.sh` 通過：解析器零問題、105 個測試全數通過。
- 尚未在瀏覽器或 Android 實機上以真實資料操作 Delta／CVD 與圖表排序；Mermaid 圖尚未實際預覽。

**下一步**
1. 按 F5（Web）用 BTCUSDT 實際確認 Delta／CVD 數值與排序操作。
2. 在 VS Code 預覽 `docs/design/` 的 Mermaid 圖，修正無法解析的語法。
3. 視需要將 `develop` 合併到 `main`，並刪除 `feature/cvd-delta`、`feature/design-docs-rule`。
4. 下一個功能（依設計先行先寫設計）：WebSocket 即時更新，或逐價位 footprint（`aggTrades`）評估。

## 2026-11-19　網頁重新整理後圖表消失（fix）

**完成**
- `fix/web-reload-blank-chart`（本分支，`cda9b00`）：
  - 原因一（App）：圖表以匿名 `MaterialPageRoute` 開啟，網址始終為 `/`，重新整理只能重建首頁。新增 `lib/routing/app_routes.dart`（`AppRoute`：`HomeRoute` `/`、`ChartRoute` `/chart/<SYMBOL>?interval=<iv>`），`FinChartApp` 依網址建立頁面與初始堆疊（首頁 + 圖表），`WatchlistScreen` 改用 `pushNamed`，`ChartScreen` 新增 `initialInterval` 並在切換週期時以 `routeInformationUpdated(replace: true)` 更新網址。
  - 原因二（開發工具）：VS Code 偵錯設定以 `flutter run --start-paused` 啟動，瀏覽器重新整理後新實例停在 `main()` 前，畫面全白。已用 VM Service 確認 isolate 為 `PauseStart`、送出 `resume` 後圖表正確還原。`dev_config/vscode/launch.json` 新增預設的「Web（不偵錯，可重新整理）」（`noDebug: true`），偵錯設定改名提醒改用 Ctrl+Shift+F5。
  - 文件：`docs/design/web-route-restore.md`（含兩個原因的決策紀錄）、`architecture.md` 更新路由；`CLAUDE.md` 新增分支命名規則（`feature/xxx-yyy-zzz`、`fix/xxx-yyy-zzz`）、頁面導覽慣例、VS Code 網頁版執行說明。
  - 測試：網址解析 9 個、Widget 流程 3 個（從圖表網址啟動、不合法網址、網址隨開圖表與切換週期更新）。

**現況**
- 本分支準備合併至 `develop`。
- `scripts/check.sh` 通過：解析器零問題、117 個測試全數通過。
- headless Chrome（不帶 `--start-paused`）驗證重新整理後還原圖表與週期；使用者尚需以新的「不偵錯」設定在 VS Code 實際確認。

**下一步**
1. 在 VS Code 選「fin_chart：Web（不偵錯，可重新整理）」，確認瀏覽器重新整理正常。
2. 視需要將 `develop` 合併到 `main`，並刪除 `fix/web-reload-blank-chart`。
3. 預覽 `docs/design/` 的 Mermaid 圖；考慮以 git hook 檢查分支命名。
4. 下一個功能（依設計先行）：WebSocket 即時更新。
