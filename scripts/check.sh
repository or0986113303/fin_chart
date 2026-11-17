#!/usr/bin/env bash
# 完整檢查：解析器 + 測試。每次修改程式後執行，全部通過才算完成。
# 用法：scripts/check.sh [--fix]
set -uo pipefail
dir="$(dirname "${BASH_SOURCE[0]}")"

bash "$dir/analyze.sh" "$@"
analyze_status=$?
bash "$dir/test.sh"
test_status=$?

echo
echo "===== 檢查結果 ====="
echo "analyze: $([ $analyze_status -eq 0 ] && echo 通過 || echo "失敗 → .dev/logs/analyze-latest.log")"
echo "test:    $([ $test_status -eq 0 ] && echo 通過 || echo "失敗 → .dev/logs/test-latest.log")"

[ $analyze_status -eq 0 ] && [ $test_status -eq 0 ]
