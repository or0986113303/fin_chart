#!/usr/bin/env bash
# Install the VS Code and Claude Code settings from dev_config/ into the
# project's .vscode/ and .claude/ directories.
#
# These settings include items that run automatically, so they are not
# installed by default. Review them before running this script:
#   - dev_config/vscode/tasks.json      runs scripts/session_show.sh when the folder is opened
#   - dev_config/claude/settings.json   Claude Code hooks and command allowlist
#   - dev_config/claude/hooks/          scripts run on session start/end and after editing .dart files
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

echo "將安裝以下檔案（已存在的同名檔會被覆蓋）："
(cd dev_config/vscode && find . -type f | sed 's|^\./|  .vscode/|')
(cd dev_config/claude && find . -type f | sed 's|^\./|  .claude/|')
echo "並設定 git core.hooksPath = dev_config/git/hooks（commit 前自動執行 scripts/check.sh）"
echo "與 branch.develop / branch.main 的 mergeOptions = --no-ff（合併時一律產生合併提交，hook 才會執行）"

if [ "${1:-}" != "-y" ]; then
  read -r -p "確定安裝？[y/N] " answer
  case "$answer" in
    y|Y|yes|YES) ;;
    *) echo "已取消。"; exit 0 ;;
  esac
fi

mkdir -p .vscode .claude
cp -r dev_config/vscode/. .vscode/
cp -r dev_config/claude/. .claude/
chmod +x .claude/hooks/* scripts/*.sh dev_config/git/hooks/* 2>/dev/null || true
if git rev-parse --git-dir >/dev/null 2>&1; then
  git config core.hooksPath dev_config/git/hooks
  # Fast-forward merges create no commit and run no hooks, so force a merge commit.
  for branch in develop main; do
    git config "branch.$branch.mergeOptions" --no-ff
  done
  echo "已啟用 git hooks：dev_config/git/hooks（pre-commit、pre-merge-commit、post-merge、post-commit）"
  echo "已設定合併到 develop、main 時使用 --no-ff"
else
  echo "[注意] 尚未初始化 git，略過 git hooks；git init 後請重新執行本腳本。"
fi
echo "安裝完成。請在 VS Code 執行「Developer: Reload Window」，並重新開啟 Claude Code 工作階段讓 hooks 生效。"
