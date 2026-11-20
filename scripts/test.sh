#!/usr/bin/env bash
# Run the unit and widget tests and save the full output in .dev/logs/.
# Usage: scripts/test.sh [extra flutter test arguments, e.g. test/indicators]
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

# Keep only the 20 most recent logs.
ls -1t "$LOG_DIR"/test-2*.log 2>/dev/null | tail -n +21 | xargs -r rm -f

echo
if [ "$status" -eq 0 ]; then
  echo "[test] All tests passed. Log: .dev/logs/test-latest.log"
else
  echo "[test] Some tests failed (exit=$status). Failure summary:"
  grep -nE '\[E\]|Some tests failed|Expected:|Actual:|Which:|══╡|The following|Error:' \
    "$LOG_DIR/test-latest.log" | head -n 60
  echo "[test] Full log: .dev/logs/test-latest.log"
fi
exit "$status"
