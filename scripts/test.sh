#!/usr/bin/env bash
# 執行單元／Widget 測試，並把完整輸出存到 .dev/logs/ 供分析。
# 用法：scripts/test.sh [flutter test 的其他參數，例如 test/indicators]
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

stamp="$(date +%Y%m%d-%H%M%S)"
log="$LOG_DIR/test-$stamp.log"

flutter test --reporter expanded "$@" 2>&1 | strip_ansi | tee "$log"
status=${PIPESTATUS[0]}

cp "$log" "$LOG_DIR/test-latest.log"
{
  echo "time=$(date '+%Y-%m-%d %H:%M:%S')"
  echo "exit=$status"
  echo "log=.dev/logs/test-$stamp.log"
} > "$LOG_DIR/test-latest.status"

# 只保留最近 20 份記錄。
ls -1t "$LOG_DIR"/test-2*.log 2>/dev/null | tail -n +21 | xargs -r rm -f

echo
if [ "$status" -eq 0 ]; then
  echo "[test] 全部通過。記錄：.dev/logs/test-latest.log"
else
  echo "[test] 有測試失敗（exit=$status）。失敗摘要："
  grep -nE '\[E\]|Some tests failed|Expected:|Actual:|Which:|══╡|The following|Error:' \
    "$LOG_DIR/test-latest.log" | head -n 60
  echo "[test] 完整記錄：.dev/logs/test-latest.log"
fi
exit "$status"
