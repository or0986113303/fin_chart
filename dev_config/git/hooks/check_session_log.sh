#!/usr/bin/env bash
# Called by pre-commit during a merge (pre-merge-commit execs pre-commit).
# When merging into develop, every merged branch must have changed
# docs/SESSION_LOG.md, i.e. a handoff note was committed on that branch.
#
# Finding the merged commits:
#   - pre-merge-commit: MERGE_HEAD is not written yet; git passes the command
#     in GIT_REFLOG_ACTION (e.g. "merge feature/foo"), so resolve its arguments.
#   - `git commit` after resolving conflicts: MERGE_HEAD exists.
set -uo pipefail

log_file="docs/SESSION_LOG.md"
target="$(git symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
[ "$target" = "develop" ] || exit 0

heads=()
git_dir="$(git rev-parse --git-dir)"
if [ -f "$git_dir/MERGE_HEAD" ]; then
  while read -r sha; do
    [ -n "$sha" ] && heads+=("$sha")
  done < "$git_dir/MERGE_HEAD"
else
  read -r -a words <<< "${GIT_REFLOG_ACTION:-}"
  if [ "${words[0]:-}" = "merge" ]; then
    for word in "${words[@]:1}"; do
      case "$word" in -*) continue ;; esac
      sha="$(git rev-parse --quiet --verify "$word^{commit}" 2>/dev/null || true)"
      [ -n "$sha" ] && heads+=("$sha")
    done
  fi
fi

if [ "${#heads[@]}" -eq 0 ]; then
  cat >&2 <<EOF

[session-log] 無法判斷這次合併到 develop 的來源分支（GIT_REFLOG_ACTION=${GIT_REFLOG_ACTION:-}）。
請改用 git merge <分支名稱> 合併，或先確認該分支已寫好 $log_file 的交接筆記。
EOF
  exit 1
fi

missing=()
for head in "${heads[@]}"; do
  base="$(git merge-base HEAD "$head")"
  if [ -z "$(git diff --name-only "$base" "$head" -- "$log_file")" ]; then
    missing+=("$(git name-rev --name-only "$head" 2>/dev/null || echo "$head")")
  fi
done

if [ "${#missing[@]}" -eq 0 ]; then
  echo "[session-log] 已找到被合併分支的交接筆記（$log_file）。"
  exit 0
fi

cat >&2 <<EOF

[session-log] 合併到 develop 前，必須先在被合併的分支寫好交接筆記。
  分支 ${missing[*]} 自分岔點以來沒有修改 $log_file。
請先取消這次合併（git merge --abort），切回該分支，
在 $log_file 最下方新增「完成 / 現況 / 下一步」一段並 commit，再重新合併。
EOF
exit 1
