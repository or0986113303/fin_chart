#!/usr/bin/env bash
# Report of test assertions and test cases changed or removed on the current
# branch since it forked from develop, and of added skip markers
# (tool/assertion_report.dart). Information for review only: always exits 0.
# Contract: specs/004-dev-guardrails/contracts/guardrails.md ("Report wrapper").
#
# Usage: scripts/assertion_report.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR" || exit 0

log="$LOG_DIR/assertions-latest.log"
if command -v dart >/dev/null 2>&1; then
  dart tool/assertion_report.dart > "$log" 2>&1
else
  echo '[assertions] dart not found: report skipped.' > "$log"
fi
cat "$log"
exit 0
