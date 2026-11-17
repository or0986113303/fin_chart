#!/usr/bin/env bash
# PostToolUse hook（Edit|Write）：Claude 每次修改 .dart 檔後，立即排版並執行解析器。
# 解析器有 error / warning 時以 exit 2 結束，stderr 會回饋給 Claude 讓它立刻修正。
set -uo pipefail
project="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
source "$project/scripts/_env.sh"

file="$(python3 -c 'import json,sys
try:
    print(json.load(sys.stdin).get("tool_input", {}).get("file_path", ""))
except Exception:
    print("")' 2>/dev/null)"

case "$file" in
  *.dart) ;;
  *) exit 0 ;;
esac
[ -f "$file" ] || exit 0
command -v dart >/dev/null 2>&1 || exit 0

cd "$project" || exit 0
dart format "$file" >/dev/null 2>&1 || true

out="$(dart analyze "$file" 2>&1 | strip_ansi)"
status=$?
printf '%s\n' "$out" > "$LOG_DIR/analyze-file-latest.log"

if [ "$status" -ne 0 ]; then
  {
    echo "程式碼解析器在 $file 回報問題，請先修正再繼續："
    printf '%s\n' "$out" | tail -n 40
  } >&2
  exit 2
fi
exit 0
