#!/usr/bin/env bash
# SessionStart hook：輸出會加入 Claude 的對話脈絡，讓它知道上次做到哪裡。
set -uo pipefail
cd "${CLAUDE_PROJECT_DIR:-$(dirname "${BASH_SOURCE[0]}")/../..}" || exit 0

bash scripts/session_show.sh 2>/dev/null || true

cat <<'EOF'

[給 Claude 的指示]
以上是這個專案上一次關閉時的紀錄。開始工作前：
1. 用兩三句話向使用者摘要上次的進度與未完成事項。
2. 若最近一次檢查為失敗，先讀 .dev/logs/ 下對應的 *-latest.log 並提出修正方案。
3. 依 CLAUDE.md 的開發流程繼續。
EOF
exit 0
