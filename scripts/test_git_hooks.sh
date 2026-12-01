#!/usr/bin/env bash
# Tests for the git hooks in dev_config/git/hooks (merge rules of
# specs/014-integration-tests/contracts/integration-run.md "Merge hook", and the
# session-log rule of the "Git Branches" section of CLAUDE.md).
#
# Every case works in a throwaway repository that uses a copy of the real hooks
# (core.hooksPath); the full check and the integration script are replaced by
# fakes (FIN_CHART_CHECK_SCRIPT, FIN_CHART_INTEGRATION_SCRIPT) that record their
# calls in FAKE_HOOK_CALLS and exit FAKE_CHECK_EXIT / FAKE_INTEGRATION_EXIT.
# Nothing outside the temporary directory is touched.
#
# Usage: scripts/test_git_hooks.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

# clean_git_env: removes the git variables inherited from a git command that runs this script
# (GIT_REFLOG_ACTION, GIT_INDEX_FILE, GIT_DIR, ...); author and committer identities stay. The
# pre-commit hook of a real merge runs scripts/check.sh, and git keeps an inherited
# GIT_REFLOG_ACTION, so "merge <outer branch>" leaked into every throwaway repository below
# (found merging 014 into develop; case 18).
clean_git_env() {
  local name
  for name in $(compgen -e | grep '^GIT_'); do
    case "$name" in
      GIT_AUTHOR_* | GIT_COMMITTER_*) ;;
      *) unset "$name" ;;
    esac
  done
}
clean_git_env

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

fakes="$tmp_root/fakes"
mkdir -p "$fakes"
cat > "$fakes/check.sh" <<'FAKE'
#!/usr/bin/env bash
echo "check" >> "$FAKE_HOOK_CALLS"
exit "${FAKE_CHECK_EXIT:-0}"
FAKE
cat > "$fakes/integration_test.sh" <<'FAKE'
#!/usr/bin/env bash
echo "integration" >> "$FAKE_HOOK_CALLS"
echo "[FAIL] device market candles: fake failure"
exit "${FAKE_INTEGRATION_EXIT:-0}"
FAKE
chmod +x "$fakes/check.sh" "$fakes/integration_test.sh"

export FAKE_HOOK_CALLS="$tmp_root/calls.txt"
export FIN_CHART_CHECK_SCRIPT="$fakes/check.sh"
export FIN_CHART_INTEGRATION_SCRIPT="$fakes/integration_test.sh"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid

# new_repo NAME: a repository with main and develop at one commit and the real hooks installed.
new_repo() {
  local dir="$tmp_root/$1"
  git init -q -b main "$dir"
  mkdir -p "$dir/dev_config/git" "$dir/docs"
  cp -r "$root/dev_config/git/hooks" "$dir/dev_config/git/"
  echo "# Session log" > "$dir/docs/SESSION_LOG.md"
  echo "a" > "$dir/file.txt"
  git -C "$dir" add -A
  git -C "$dir" -c core.hooksPath=/dev/null commit -q -m "initial"
  git -C "$dir" config core.hooksPath dev_config/git/hooks
  git -C "$dir" config commit.gpgsign false
  git -C "$dir" branch develop
  printf '%s' "$dir"
}

# feature REPO NAME [note]: a branch from develop with one commit; "note" also changes the session log.
feature() {
  local repo="$1" name="$2"
  git -C "$repo" checkout -q -b "$name" develop
  echo "$name" >> "$repo/file.txt"
  [ "${3:-}" = note ] && echo "## $name" >> "$repo/docs/SESSION_LOG.md"
  git -C "$repo" add -A
  git -C "$repo" -c core.hooksPath=/dev/null commit -q -m "$name"
}

# merge_into REPO TARGET BRANCH: merge BRANCH into TARGET with the hooks; prints git's output.
merge_into() {
  git -C "$1" checkout -q "$2"
  : > "$FAKE_HOOK_CALLS"
  git -C "$1" merge --no-ff -m "Merge $3" "$3" 2>&1
}

# calls: the recorded hook calls on one line.
calls() { tr '\n' ' ' < "$FAKE_HOOK_CALLS" | sed 's/ $//'; }

# expect NAME CONDITION...: assert that the command CONDITION succeeds.
expect() {
  local name="$1"
  shift
  if "$@"; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name (calls: $(calls))"
    failed=$((failed + 1))
  fi
}

merged() { git -C "$1" log --format=%s -1 | grep -qF "Merge $2"; }
not_merged() { ! merged "$@"; }

# --- 1 / 2: merge into develop, integration passing then failing
repo="$(new_repo r1)"
feature "$repo" f1 note
out="$(merge_into "$repo" develop f1)"
expect "1 a merge into develop with passing checks is completed" merged "$repo" f1
expect "2 the full check ran before the integration tests" test "$(calls)" = "check integration"

repo="$(new_repo r2)"
feature "$repo" f2 note
out="$(FAKE_INTEGRATION_EXIT=1 merge_into "$repo" develop f2)"
expect "3 a failing integration run cancels the merge into develop" not_merged "$repo" f2
expect "4 the cancellation shows the integration summary" grep -qF "fake failure" <<< "$out"
expect "5 the cancellation names the integration log" grep -qF ".dev/logs/integration-latest.log" <<< "$out"
git -C "$repo" merge --abort 2> /dev/null

# --- 3: a failing full check stops before the integration tests
repo="$(new_repo r3)"
feature "$repo" f3 note
out="$(FAKE_CHECK_EXIT=1 merge_into "$repo" develop f3)"
expect "6 a failing full check cancels the merge" not_merged "$repo" f3
expect "7 the integration tests did not run after a failing check" test "$(calls)" = "check"
git -C "$repo" merge --abort 2> /dev/null

# --- 4: merge into main
repo="$(new_repo r4)"
feature "$repo" f4 note
out="$(merge_into "$repo" main f4)"
expect "8 a merge into main runs the integration tests" test "$(calls)" = "check integration"
expect "9 the merge into main is completed" merged "$repo" f4

# --- 5: merge into another branch
repo="$(new_repo r5)"
feature "$repo" f5 note
git -C "$repo" branch other develop
out="$(merge_into "$repo" other f5)"
expect "10 a merge into another branch runs no integration tests" test "$(calls)" = "check"
expect "11 the merge into another branch is completed" merged "$repo" f5

# --- 6: a normal commit
repo="$(new_repo r6)"
git -C "$repo" checkout -q develop
echo "b" >> "$repo/file.txt"
git -C "$repo" add -A
: > "$FAKE_HOOK_CALLS"
git -C "$repo" commit -q -m "normal" 2>&1
expect "12 a normal commit on develop runs only the full check" test "$(calls)" = "check"

# --- 7: a conflict resolved, then git commit on develop
repo="$(new_repo r7)"
feature "$repo" f7 note
git -C "$repo" checkout -q develop
echo "conflict" > "$repo/file.txt"
git -C "$repo" add -A
git -C "$repo" -c core.hooksPath=/dev/null commit -q -m "develop change"
: > "$FAKE_HOOK_CALLS"
git -C "$repo" merge --no-ff -m "Merge f7" f7 > /dev/null 2>&1
echo "resolved" > "$repo/file.txt"
git -C "$repo" add -A
: > "$FAKE_HOOK_CALLS"
git -C "$repo" commit -q --no-edit 2>&1
expect "13 committing a resolved merge on develop runs the integration tests" test "$(calls)" = "check integration"
expect "14 the resolved merge is completed" merged "$repo" f7

# --- 8: the session-log rule still applies
repo="$(new_repo r8)"
feature "$repo" f8
out="$(merge_into "$repo" develop f8)"
expect "15 a merge into develop without a handoff note is cancelled" not_merged "$repo" f8
expect "16 the session-log message is shown" grep -qF "handoff note" <<< "$out"
expect "17 nothing else ran when the note is missing" test "$(calls)" = ""
git -C "$repo" merge --abort 2> /dev/null

# --- 9: run from inside a real merge's hook (found merging 014 into develop): git keeps an
# inherited GIT_REFLOG_ACTION, so without clean_git_env every inner merge and commit looked like
# the outer "merge 014-integration-tests" and the cases above failed.
repo="$(new_repo r9)"
feature "$repo" f9 note
out="$(
  export GIT_REFLOG_ACTION="merge leaked-outer-branch" GIT_INDEX_FILE="$tmp_root/leaked-index"
  clean_git_env
  merge_into "$repo" develop f9
)"
expect "18 git variables inherited from an outer merge do not leak into the cases" bash -c \
  'git -C "$1" log --format=%s -1 | grep -qF "Merge f9" && [ "$2" = "check integration" ]' \
  _ "$repo" "$(calls)"

# --- 10: the session-log rule as a GitHub check (020 contract H6): --base / --head
repo="$(new_repo r10)"
feature "$repo" with-note note
feature "$repo" without-note
session_log="$repo/dev_config/git/hooks/check_session_log.sh"
base="$(git -C "$repo" rev-parse develop)"
expect "19 --base/--head passes when the branch changed docs/SESSION_LOG.md" bash -c \
  'cd "$1" && bash "$2" --base "$3" --head "$4"' _ "$repo" "$session_log" "$base" \
  "$(git -C "$repo" rev-parse with-note)"
out="$(cd "$repo" && bash "$session_log" --base "$base" --head "$(git -C "$repo" rev-parse without-note)" 2>&1)"
status=$?
expect "20 --base/--head fails without a handoff note" test "$status" -eq 1
expect "21 the failure names the session log file" grep -qF "docs/SESSION_LOG.md" <<< "$out"
develop_ahead="$(git -C "$repo" rev-parse with-note)"
expect "22 the comparison starts at the merge base (later develop commits do not count)" bash -c \
  'cd "$1" && ! bash "$2" --base "$3" --head "$4"' _ "$repo" "$session_log" "$develop_ahead" \
  "$(git -C "$repo" rev-parse without-note)"

echo
echo "[git-hooks-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
