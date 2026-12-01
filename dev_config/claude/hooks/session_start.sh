#!/usr/bin/env bash
# SessionStart hook: the output is added to Claude's context so it knows where
# the previous session stopped.
set -uo pipefail
cd "${CLAUDE_PROJECT_DIR:-$(dirname "${BASH_SOURCE[0]}")/../..}" || exit 0

bash scripts/session_show.sh 2>/dev/null || true

# Verify pushed heads still unverified (a closed terminal, a timeout; 020 research D14), detached.
if [ -f scripts/verify_pr_checks.sh ]; then
  setsid nohup bash scripts/verify_pr_checks.sh > /dev/null 2>&1 < /dev/null &
fi

cat <<'EOF'

[Instructions for Claude]
The above is the record of the previous session of this project. Before starting work:
1. Summarize the previous progress and open items for the user in two or three sentences.
2. If the latest check failed, read the matching .dev/logs/*-latest.log first and propose a fix.
3. Continue according to the development workflow in CLAUDE.md and .specify/memory/constitution.md.
EOF
exit 0
