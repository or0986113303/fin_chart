#!/usr/bin/env bash
# 執行程式碼解析器（flutter analyze），並把輸出存到 .dev/logs/ 供分析。
# 用法：scripts/analyze.sh          只分析
#       scripts/analyze.sh --fix    先套用 dart fix 與 dart format，再分析
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

if [ "${1:-}" = "--fix" ]; then
  echo "[analyze] 套用自動修正（dart fix --apply）與排版（dart format）"
  dart fix --apply 2>&1 | strip_ansi | tee "$LOG_DIR/fix-latest.log"
  dart format lib test 2>&1 | strip_ansi | tee -a "$LOG_DIR/fix-latest.log"
fi

stamp="$(date +%Y%m%d-%H%M%S)"
log="$LOG_DIR/analyze-$stamp.log"

flutter analyze --no-pub 2>&1 | strip_ansi | tee "$log"
status=${PIPESTATUS[0]}

cp "$log" "$LOG_DIR/analyze-latest.log"
{
  echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
  echo "exit=$status"
  echo "issues=$(grep -cE '^\s*(error|warning|info) [•-] ' "$log" || true)"
  echo "log=.dev/logs/analyze-$stamp.log"
} > "$LOG_DIR/analyze-latest.status"

ls -1t "$LOG_DIR"/analyze-2*.log 2>/dev/null | tail -n +21 | xargs -r rm -f

echo
if [ "$status" -eq 0 ]; then
  echo "[analyze] 沒有問題。記錄：.dev/logs/analyze-latest.log"
else
  echo "[analyze] 解析器回報問題（exit=$status）。記錄：.dev/logs/analyze-latest.log"
fi
exit "$status"
