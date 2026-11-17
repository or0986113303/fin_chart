#!/usr/bin/env bash
# 把 dev_config/ 內的 VS Code 與 Claude Code 設定安裝到專案的 .vscode/ 與 .claude/。
#
# 這些設定含有「會自動執行」的項目，因此不會自動安裝，請先看過內容再執行本腳本：
#   - dev_config/vscode/tasks.json      開啟資料夾時自動執行 scripts/session_show.sh
#   - dev_config/claude/settings.json   Claude Code hooks 與指令許可清單
#   - dev_config/claude/hooks/          工作階段開始／結束、修改 .dart 檔後自動執行的腳本
#
# 用法：scripts/install_dev_config.sh [-y]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "將安裝以下檔案（已存在的同名檔會被覆蓋）："
(cd dev_config/vscode && find . -type f | sed 's|^\./|  .vscode/|')
(cd dev_config/claude && find . -type f | sed 's|^\./|  .claude/|')

if [ "${1:-}" != "-y" ]; then
  read -r -p "確定安裝？[y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "已取消。"; exit 0 ;;
  esac
fi

mkdir -p .vscode .claude
cp -r dev_config/vscode/. .vscode/
cp -r dev_config/claude/. .claude/
chmod +x .claude/hooks/* scripts/*.sh 2>/dev/null || true
echo "安裝完成。請在 VS Code 執行「Developer: Reload Window」，並重新開啟 Claude Code 工作階段讓 hooks 生效。"
