#!/usr/bin/env bash
# Called by pre-commit during a merge (pre-merge-commit execs pre-commit).
# When merging into develop, every merged branch must have changed
# docs/SESSION_LOG.md, i.e. a handoff note was committed on that branch.
#
# Finding the merged commits:
#   - pre-merge-commit: MERGE_HEAD is not written yet; git passes the command
#     in GIT_REFLOG_ACTION (e.g. "merge feature/foo"), so resolve its arguments.
#   - `git commit` after resolving conflicts: MERGE_HEAD exists.
#
# As a GitHub check (020 research D9, contract H6), for a pull request into develop:
#   check_session_log.sh --base <base sha> --head <head sha>
# passes when the head changed docs/SESSION_LOG.md since its merge base with the base.
set -uo pipefail

log_file="docs/SESSION_LOG.md"

if [ "${1:-}" = --base ]; then
  base_rev="${2:-}" head_rev="${4:-}"
  if [ "${3:-}" != --head ] || [ -z "$base_rev" ] || [ -z "$head_rev" ]; then
    echo "Usage: check_session_log.sh --base <rev> --head <rev>" >&2
    exit 2
  fi
  fork="$(git merge-base "$base_rev" "$head_rev")" || exit 2
  if [ -n "$(git diff --name-only "$fork" "$head_rev" -- "$log_file")" ]; then
    echo "[session-log] The branch has a handoff note in $log_file."
    exit 0
  fi
  cat >&2 <<EOF
[session-log] A branch needs a handoff note before it is merged into develop.
  The branch has not changed $log_file since it forked.
Add a "Done / Status / Next" section at the end of $log_file on the branch, commit and push it.
EOF
  exit 1
fi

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

[session-log] Cannot tell which branch is being merged into develop (GIT_REFLOG_ACTION=${GIT_REFLOG_ACTION:-}).
Merge with \`git merge <branch>\`, after making sure the branch has a handoff note in $log_file.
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
  echo "[session-log] Found the handoff note of the merged branch ($log_file)."
  exit 0
fi

cat >&2 <<EOF

[session-log] A branch needs a handoff note before it is merged into develop.
  Branch ${missing[*]} has not changed $log_file since it forked.
Abort this merge (git merge --abort), switch to that branch, add a
"Done / Status / Next" section at the end of $log_file, commit it, and merge again.
EOF
exit 1
