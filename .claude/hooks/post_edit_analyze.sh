#!/usr/bin/env bash
# PostToolUse hook (Edit|Write): format and analyze a .dart file right after
# Claude changes it. Analyzer errors or warnings exit with 2, so stderr is fed
# back to Claude to fix immediately.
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
    echo "The analyzer reported issues in $file; fix them before continuing:"
    printf '%s\n' "$out" | tail -n 40
  } >&2
  exit 2
fi
exit 0
