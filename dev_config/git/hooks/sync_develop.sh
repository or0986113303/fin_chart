#!/usr/bin/env bash
# After a merge commit lands on main, fast-forward develop to main so both
# branches point at the same commit (no extra divergent line in the graph).
#
# Called by post-merge (normal merges) and post-commit (merges finished with
# `git commit` after resolving conflicts). Only moves develop when:
#   - the current branch is main,
#   - HEAD is a merge commit,
#   - develop is an ancestor of HEAD (a pure fast-forward, nothing is lost).
# The ref update is guarded by develop's old value, and no new commit is made.
set -uo pipefail

branch="$(git symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
[ "$branch" = "main" ] || exit 0

# A merge commit has a second parent.
git rev-parse --quiet --verify HEAD^2 >/dev/null 2>&1 || exit 0

develop="$(git rev-parse --quiet --verify refs/heads/develop 2>/dev/null || true)"
[ -n "$develop" ] || exit 0

head="$(git rev-parse HEAD)"
[ "$develop" != "$head" ] || exit 0

if ! git merge-base --is-ancestor "$develop" "$head"; then
  echo "[sync-develop] develop has commits that main does not; not syncing automatically." >&2
  exit 0
fi

if git update-ref -m "sync-develop: fast-forward to main" \
  refs/heads/develop "$head" "$develop"; then
  echo "[sync-develop] Fast-forwarded develop to main ($(git rev-parse --short "$head"))."
else
  echo "[sync-develop] Failed to sync develop; run manually: git branch -f develop main" >&2
fi
exit 0
