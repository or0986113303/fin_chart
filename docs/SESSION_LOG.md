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
