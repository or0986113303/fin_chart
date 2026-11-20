#!/usr/bin/env bash
# Mirror the VS Code and Claude Code settings from dev_config/ into the
# project's .vscode/ and .claude/ directories, so the installed copies are
# exactly the same as dev_config/: new and changed files are copied and files
# that no longer exist in dev_config/ are DELETED. The planned changes are
# shown first and applied only after confirmation (or with -y).
#
# Preserved in .claude/ (never copied over or deleted):
#   settings.local.json   personal Claude Code settings (git-ignored)
#   worktrees/            worktrees created by Claude Code
#
# These settings include items that run automatically. Review them first:
#   - dev_config/vscode/tasks.json      runs scripts/session_show.sh when the folder is opened
#   - dev_config/claude/settings.json   Claude Code hooks and command allow list
#   - dev_config/claude/hooks/          scripts run on session start/end and after editing .dart files
#   - dev_config/claude/skills/         Spec Kit skills (refresh with scripts/speckit_sync.sh)
#   - dev_config/git/hooks/             runs scripts/check.sh before git commit / merge, and
#                                       requires a docs/SESSION_LOG.md note before merging
#                                       into develop (core.hooksPath points here; files
#                                       are not copied). Merges into develop and main are
#                                       set to --no-ff because fast-forward merges skip hooks.
#                                       After a merge into main, develop is fast-forwarded
#                                       to main (post-merge / post-commit).
#
# Usage: scripts/install_dev_config.sh [-y]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

assume_yes=false
[ "${1:-}" = "-y" ] && assume_yes=true

command -v rsync >/dev/null || { echo "[install] rsync is required (sudo apt install rsync)." >&2; exit 1; }

# rsync compares content (--checksum), not timestamps or permissions, so an
# unchanged file is never reported; execute bits are set after the copy.
RSYNC=(rsync -r -l --checksum --delete)
CLAUDE_PRESERVE=(--exclude=/settings.local.json --exclude=/worktrees/)

# Abort when `specify init` / an upgrade / `specify extension add` produced
# skills that were not pulled into dev_config/ yet: mirroring would delete or
# downgrade them.
check_speckit_synced() {
  [ -d .claude/skills ] || return 0
  local installed synced name
  local -a missing=()
  installed="$(python3 -c 'import json; print(json.load(open(".specify/init-options.json"))["speckit_version"])' 2>/dev/null || true)"
  synced="$(cat dev_config/speckit-version 2>/dev/null || true)"
  for dir in .claude/skills/speckit-*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    [ -d "dev_config/claude/skills/$name" ] || missing+=("$name")
  done
  if [ "${#missing[@]}" -gt 0 ] || { [ -n "$installed" ] && [ "$installed" != "$synced" ]; }; then
    echo "[install] Spec Kit skills in .claude/skills/ are newer than dev_config/:" >&2
    [ "${#missing[@]}" -gt 0 ] && echo "  missing in dev_config/: ${missing[*]}" >&2
    [ "$installed" != "$synced" ] && echo "  installed Spec Kit $installed, dev_config/ synced from ${synced:-none}" >&2
    echo "Run scripts/speckit_sync.sh first, review the diff, then run this script again." >&2
    exit 1
  fi
}

# Print the planned changes of "${RSYNC[@]}" "$@" as add / update / delete lines.
plan() {
  local dst="${*: -1}"
  "${RSYNC[@]}" --dry-run --itemize-changes "$@" | while IFS= read -r line; do
    # --itemize-changes prints an 11-character change code, a space, then the path.
    local path="${line:12}"
    case "$line" in
      '*deleting '*) echo "  delete  $dst$path" ;;
      '>f+++++++++ '*) echo "  add     $dst$path" ;;
      '>f'*) echo "  update  $dst$path" ;;
      'cL+++++++++ '*) echo "  add     $dst$path (symlink)" ;;
    esac
  done
}

check_speckit_synced

mkdir -p .vscode .claude
claude_plan="$(plan "${CLAUDE_PRESERVE[@]}" dev_config/claude/ .claude/)"
vscode_plan="$(plan dev_config/vscode/ .vscode/)"

echo "Planned changes (preserved: .claude/settings.local.json, .claude/worktrees/):"
if [ -z "$claude_plan$vscode_plan" ]; then
  echo "  none, .claude/ and .vscode/ already match dev_config/"
else
  [ -n "$claude_plan" ] && echo "$claude_plan"
  [ -n "$vscode_plan" ] && echo "$vscode_plan"
fi
echo "Git: core.hooksPath = dev_config/git/hooks (scripts/check.sh runs before each commit),"
echo "     branch.develop / branch.main mergeOptions = --no-ff (merges always run the hooks)"

if [ "$assume_yes" = false ]; then
  read -r -p "Apply? [y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "Cancelled; nothing changed."; exit 0 ;;
  esac
fi

"${RSYNC[@]}" "${CLAUDE_PRESERVE[@]}" dev_config/claude/ .claude/
"${RSYNC[@]}" dev_config/vscode/ .vscode/
chmod +x .claude/hooks/* scripts/*.sh dev_config/git/hooks/* 2>/dev/null || true

if git rev-parse --git-dir >/dev/null 2>&1; then
  git config core.hooksPath dev_config/git/hooks
  # Fast-forward merges create no commit and run no hooks, so force a merge commit.
  for branch in develop main; do
    git config "branch.$branch.mergeOptions" --no-ff
  done
  echo "Enabled git hooks: dev_config/git/hooks (pre-commit, pre-merge-commit, post-merge, post-commit)"
  echo "Merges into develop and main use --no-ff"
else
  echo "[note] Not a git repository yet; git hooks skipped. Run this script again after git init."
fi
echo "Done. Run \"Developer: Reload Window\" in VS Code and restart the Claude Code session so the hooks take effect."
