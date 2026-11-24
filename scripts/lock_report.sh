#!/usr/bin/env bash
# Report of package version changes in pubspec.lock since HEAD, and whether
# pubspec.yaml changed with them (tool/lock_report.dart). Information for
# review only: always exits 0.
# Contract: specs/006-reply-language-guards/contracts/guardrails.md ("Lock file report").
#
# Usage: scripts/lock_report.sh
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR" || exit 0

log="$LOG_DIR/lock-latest.log"
if command -v dart >/dev/null 2>&1; then
  dart tool/lock_report.dart > "$log" 2>&1
else
  echo '[lock] dart not found: report skipped.' > "$log"
fi
cat "$log"
exit 0
