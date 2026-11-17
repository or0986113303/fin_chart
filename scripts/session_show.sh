#!/usr/bin/env bash
# 顯示上一次關閉專案時的紀錄：交接筆記、最後的互動摘錄、最近一次檢查結果。
# VS Code 開啟資料夾時自動執行；Claude Code 啟動時也會由 SessionStart hook 呼叫。
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

echo "================ 上次工作紀錄 ================"

if [ -f docs/SESSION_LOG.md ]; then
  echo
  echo "---- 交接筆記（docs/SESSION_LOG.md 最後 60 行）----"
  tail -n 60 docs/SESSION_LOG.md
fi

if [ -f "$SESSION_DIR/last_session.md" ]; then
  echo
  echo "---- 上次關閉時的互動紀錄（.dev/session/last_session.md）----"
  cat "$SESSION_DIR/last_session.md"
else
  echo
  echo "（尚無自動保存的互動紀錄；第一次結束 Claude Code 工作階段後會產生）"
fi

echo
echo "---- 最近一次檢查 ----"
for kind in analyze test; do
  if [ -f "$LOG_DIR/$kind-latest.status" ]; then
    echo "$kind: $(tr '\n' ' ' < "$LOG_DIR/$kind-latest.status")"
  else
    echo "$kind: 尚未執行"
  fi
done

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo
  echo "---- Git 狀態 ----"
  git status --short --branch 2>/dev/null | head -n 30
fi
echo "=============================================="
