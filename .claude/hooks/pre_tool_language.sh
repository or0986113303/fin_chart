#!/usr/bin/env bash
# PreToolUse hook (AskUserQuestion, Bash): denies a question or a command
# description written in English prose, once per identical input. The decision
# is made by tool/reply_language.dart --hook pre-tool, which prints the deny
# JSON or nothing. Never blocks the session on its own failure: always exits 0.
# Contract: specs/006-reply-language-guards/contracts/guardrails.md ("Pre-tool check").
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

dart "$PROJECT_DIR/tool/reply_language.dart" --hook pre-tool 2>/dev/null || true
exit 0
