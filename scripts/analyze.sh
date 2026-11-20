#!/usr/bin/env bash
# Run the analyzer (flutter analyze) and save its output in .dev/logs/.
# Usage: scripts/analyze.sh          analyze only
#        scripts/analyze.sh --fix    apply dart fix and dart format first, then analyze
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

if [ "${1:-}" = "--fix" ]; then
  echo "[analyze] Applying automatic fixes (dart fix --apply) and formatting (dart format)"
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

# Keep only the 20 most recent logs.
ls -1t "$LOG_DIR"/analyze-2*.log 2>/dev/null | tail -n +21 | xargs -r rm -f

echo
if [ "$status" -eq 0 ]; then
  echo "[analyze] No issues. Log: .dev/logs/analyze-latest.log"
else
  echo "[analyze] The analyzer reported issues (exit=$status). Log: .dev/logs/analyze-latest.log"
fi
exit "$status"
