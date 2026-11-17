# fin_chart

以 Flutter 開發的金融看盤 App（Android + Web），功能方向參考 TradingView 行動版。

- 自選商品：搜尋並加入／移除商品（目前為 Binance 現貨，例如 BTCUSDT）
- K 線圖：15m / 1h / 4h / 1d / 1w，拖曳捲動、雙指或滾輪縮放、長按顯示十字線
- 均線指標：預設 MA100、MA200，可自行新增任意週期的 MA / EMA 並選擇顏色
- 自選與指標設定會保存在裝置上

## 一、第一次安裝（在 WSL 內執行一次）

開啟 WSL 終端機（Ubuntu），執行：

```bash
bash /mnt/e/SW/Code/flutter/fin_chart/bootstrap.sh
```

腳本會安裝 Flutter SDK、Android 指令列工具，把專案複製到 `~/projects/fin_chart`
（放在 WSL 檔案系統內，建置與測試速度比放在 `E:\` 快很多），執行第一次檢查，
最後用 VS Code 以 WSL 模式開啟專案。過程中會要求輸入 sudo 密碼。

安裝完成後，再執行一次設定安裝（把 `dev_config/` 內的 VS Code 工作與
Claude Code hooks 複製到 `.vscode/`、`.claude/`）：

```bash
cd ~/projects/fin_chart && bash scripts/install_dev_config.sh
```

這一步獨立出來，是因為這些設定含有會自動執行的項目（開啟資料夾時執行的工作、
Claude Code 的 hooks 與指令許可清單），請先看過 `dev_config/` 的內容再安裝。
沒有執行這一步時，「修改後自動分析」與「自動保存／顯示上次紀錄」不會啟用，
其餘腳本（`scripts/check.sh` 等）仍可手動使用。

> 之後的開發都在 WSL 的 `~/projects/fin_chart` 進行。
> `E:\SW\Code\flutter\fin_chart` 只是安裝來源，安裝後不會再同步。

## 二、日常開發

在 VS Code（左下角顯示「WSL: Ubuntu」）中：

| 動作 | 方式 |
| --- | --- |
| 解析器 + 測試 | `Ctrl+Shift+P` →「Tasks: Run Test Task」，或終端機 `scripts/check.sh` |
| 只跑測試 | 工作「Test：單元測試」，或 `scripts/test.sh` |
| 只跑解析器 | 工作「Analyze：程式碼解析器」，或 `scripts/analyze.sh` |
| 自動修正 lint | 工作「Analyze：自動修正後再分析」，或 `scripts/analyze.sh --fix` |
| Web 執行 | F5 選「fin_chart：Web」，再用 Windows 瀏覽器開 http://localhost:8080 |
| Android 執行 | 連上裝置後 F5 選「fin_chart：Android」 |

### 自動測試、分析與修正的運作方式

1. `scripts/test.sh`、`scripts/analyze.sh` 會把完整輸出存到 `.dev/logs/`
   （`test-latest.log`、`analyze-latest.log`，並保留最近 20 份）。
2. 在 VS Code 開啟 Claude Code 並交代要做的功能。`CLAUDE.md` 規定它每次修改後
   必須執行 `scripts/check.sh`，失敗時讀取記錄檔、說明原因、提出解法、修改後再跑，
   直到解析器零問題且測試全數通過。
3. Claude 每修改一個 `.dart` 檔，hook 會立即排版並對該檔執行 `dart analyze`，
   有問題時直接回饋給它修正（`.claude/hooks/post_edit_analyze.sh`，需先完成設定安裝）。

### 每次開啟專案時接續上次進度

- 結束 Claude Code 工作階段時，`.claude/hooks/session_end.py` 會把最後的互動紀錄、
  檢查結果與未提交的變更存到 `.dev/session/last_session.md`。
- `docs/SESSION_LOG.md` 是交接筆記，Claude 會在每個段落結束時寫入「完成 / 現況 / 下一步」。
- 重新開啟專案時：
  - VS Code 會自動執行工作「Session：顯示上次工作紀錄」（第一次需允許自動工作）；
  - Claude Code 啟動時 hook 會把同樣的內容交給它，並要求它先摘要上次進度。
- 需要完整對話時，使用 `last_session.md` 中列出的 `claude --resume <id>`，
  或在 Claude Code 中選擇繼續上一個對話。

## 三、在 Android 裝置上執行

WSL 內無法直接使用 Windows 的 Android 模擬器，建議用實機的無線偵錯：

1. 手機：開發人員選項 → 無線偵錯 →「使用配對碼配對裝置」。
2. WSL：`adb pair <手機IP>:<配對埠>`，輸入配對碼；再 `adb connect <手機IP>:<連線埠>`。
3. `flutter devices` 看得到手機後，F5 選「fin_chart：Android」或執行 `flutter run`。

也可以只建置 APK：`flutter build apk --debug`，
產物在 `build/app/outputs/flutter-apk/app-debug.apk`。

## 四、目錄

```
bootstrap.sh          WSL 一鍵安裝
CLAUDE.md             給 Claude Code 的專案指引與開發流程
docs/SESSION_LOG.md   工作交接筆記
scripts/              check / test / analyze / session_show / install_dev_config
dev_config/claude/    Claude Code 設定與 hooks（安裝後位於 .claude/）
dev_config/vscode/    工作、偵錯設定、建議擴充套件（安裝後位於 .vscode/）
lib/  test/           程式與測試（架構說明見 CLAUDE.md）
```

## 五、已知限制

- 行情為 Binance 公開行情（免金鑰），目前以手動重新整理更新，尚未接即時串流。
- 資料僅供開發與學習使用，不構成投資建議。
