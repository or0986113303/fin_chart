#!/usr/bin/env bash
# PreToolUse hook (Edit, Write): refuses a change of a .dart file when an
# earlier Edit or Write of the same assistant message changes the same file,
# so an import or definition is analyzed before the edit that uses it. The
# decision is made by tool/edit_guard.dart --hook pre-edit, which prints the
# deny JSON or nothing. Never blocks the session on its own failure: always
# exits 0.
# Contract: specs/010-dart-edit-order-guard/contracts/edit-guard.md.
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

dart "$PROJECT_DIR/tool/edit_guard.dart" --hook pre-edit 2>/dev/null || true
exit 0
