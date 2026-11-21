#!/usr/bin/env bash
# Stop hook: sends the turn back once when the final reply is English prose
# without Traditional Chinese. The decision is made by tool/reply_language.dart,
# which prints {"decision":"block","reason":...} or nothing.
# Never blocks the session on its own failure: always exits 0.
# Contract: specs/004-dev-guardrails/contracts/guardrails.md ("Stop hook").
set -uo pipefail

# The project root: CLAUDE_PROJECT_DIR, or the first directory above this script
# that contains scripts/_env.sh (works from .claude/hooks/ and dev_config/claude/hooks/).
project="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$project" ]; then
  dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  while [ "$dir" != "/" ] && [ ! -f "$dir/scripts/_env.sh" ]; do
    dir="$(dirname "$dir")"
  done
  project="$dir"
fi
source "$project/scripts/_env.sh" 2>/dev/null || exit 0
command -v dart >/dev/null 2>&1 || exit 0

dart "$PROJECT_DIR/tool/reply_language.dart" 2>/dev/null || true
exit 0
