#!/usr/bin/env bash
# Show where the previous session ended: the handoff note, the last
# interaction excerpt and the latest check results.
# Runs when VS Code opens the folder and from the Claude Code SessionStart hook.
set -uo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/_env.sh"
cd "$PROJECT_DIR"

echo "================ Previous session ================"

if [ -f docs/SESSION_LOG.md ]; then
  echo
  echo "---- Handoff note (last 60 lines of docs/SESSION_LOG.md) ----"
  tail -n 60 docs/SESSION_LOG.md
fi

if [ -f "$SESSION_DIR/last_session.md" ]; then
  echo
  echo "---- Interaction excerpt at last close (.dev/session/last_session.md) ----"
  cat "$SESSION_DIR/last_session.md"
else
  echo
  echo "(No saved interaction excerpt yet; one is created when a Claude Code session ends.)"
fi

echo
echo "---- Latest checks ----"
for kind in analyze test; do
  if [ -f "$LOG_DIR/$kind-latest.status" ]; then
    echo "$kind: $(tr '\n' ' ' < "$LOG_DIR/$kind-latest.status")"
  else
    echo "$kind: not run yet"
  fi
done
# The GitHub side (020): the last report of local results and the last verification.
if [ -f "$LOG_DIR/report-latest.status" ] && ! grep -qx 'exit=0' "$LOG_DIR/report-latest.status"; then
  echo "report to GitHub: NOT SENT ($(tr '\n' ' ' < "$LOG_DIR/report-latest.status")); resend with scripts/report_checks.sh <rev>"
fi
if [ -f "$LOG_DIR/verify-latest.status" ] && ! grep -qx 'exit=0' "$LOG_DIR/verify-latest.status"; then
  echo "GitHub verification: FAILED ($(tr '\n' ' ' < "$LOG_DIR/verify-latest.status")); see .dev/logs/verify-latest.log"
fi

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo
  echo "---- Git status ----"
  git status --short --branch 2>/dev/null | head -n 30
fi
echo "=================================================="
