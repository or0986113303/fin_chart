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
