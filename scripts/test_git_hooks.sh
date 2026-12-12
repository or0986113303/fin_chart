#!/usr/bin/env bash
# Tests for the git hooks in dev_config/git/hooks (020 contract H1-H7: the full check, integration
# included, for every commit and merge; the tree and the git environment handed to it; pre-push
# starting the reporter; no hook moving develop; the session-log rule as a GitHub check).
# The merge-only integration step and the merge-time session-log check of 014 were removed with
# the owner's approval (020 T026, 2026-12-01).
#
# Every case works in a throwaway repository that uses a copy of the real hooks
# (core.hooksPath); the full check and the reporter are replaced by fakes
# (FIN_CHART_CHECK_SCRIPT, FIN_CHART_REPORT_SCRIPT) that record their calls in
# FAKE_HOOK_CALLS; the full check exits FAKE_CHECK_EXIT.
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
# Fake full check: records the call and what the hook handed over (020 contract H7); with
# FAKE_CHECK_GIT it also commits in a repository of its own, as several real checks do.
echo "check" >> "$FAKE_HOOK_CALLS"
echo "index=${GIT_INDEX_FILE:-} tree=${FIN_CHART_RECORD_TREE:-} parent=${FIN_CHART_PARENT_TREE-unset}" > "$FAKE_HOOK_ENV"
if [ -n "${FAKE_CHECK_GIT:-}" ]; then
  own="$(mktemp -d)"
  git init -q "$own" && echo x > "$own/x" && git -C "$own" add x &&
    git -C "$own" -c core.hooksPath=/dev/null commit -q -m own || { rm -rf "$own"; exit 7; }
  rm -rf "$own"
fi
exit "${FAKE_CHECK_EXIT:-0}"
FAKE
cat > "$fakes/report.sh" <<'FAKE'
#!/usr/bin/env bash
echo "report $*" >> "$FAKE_HOOK_CALLS"
FAKE
chmod +x "$fakes/check.sh" "$fakes/report.sh"

export FAKE_HOOK_CALLS="$tmp_root/calls.txt"
export FAKE_HOOK_ENV="$tmp_root/env.txt"
export FIN_CHART_CHECK_SCRIPT="$fakes/check.sh"
export FIN_CHART_REPORT_SCRIPT="$fakes/report.sh"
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

# --- 1: a merge runs the full check once (H1); the integration tests are part of it
repo="$(new_repo r1)"
feature "$repo" f1 note
out="$(merge_into "$repo" develop f1)"
expect "1 a merge into develop with passing checks is completed" merged "$repo" f1
expect "2 the merge ran the full check once and nothing else (H1, H2)" test "$(calls)" = "check"

# --- 3: a failing full check cancels the merge
repo="$(new_repo r3)"
feature "$repo" f3 note
out="$(FAKE_CHECK_EXIT=1 merge_into "$repo" develop f3)"
expect "6 a failing full check cancels the merge" not_merged "$repo" f3
git -C "$repo" merge --abort 2> /dev/null

# --- 4: merge into main
repo="$(new_repo r4)"
feature "$repo" f4 note
out="$(merge_into "$repo" main f4)"
expect "8 a merge into main runs the full check once" test "$(calls)" = "check"
expect "9 the merge into main is completed" merged "$repo" f4

# --- 5: merge into another branch
repo="$(new_repo r5)"
feature "$repo" f5 note
git -C "$repo" branch other develop
out="$(merge_into "$repo" other f5)"
expect "10 a merge into another branch runs the same full check" test "$(calls)" = "check"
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
expect "13 committing a resolved merge runs the full check" test "$(calls)" = "check"
expect "14 the resolved merge is completed" merged "$repo" f7

# --- 8: the session-log rule left the hook for GitHub (H2; ci/session-log, cases 19-22)
repo="$(new_repo r8)"
feature "$repo" f8
out="$(merge_into "$repo" develop f8)"
expect "23 a local merge without a handoff note is not stopped by the hook any more (H2)" merged "$repo" f8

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
  'git -C "$1" log --format=%s -1 | grep -qF "Merge f9" && [ "$2" = "check" ]' \
  _ "$repo" "$(calls)"

# --- 11: the tree and the git environment handed to the check (H7)
repo="$(new_repo r11)"
git -C "$repo" checkout -q develop
echo "changed" >> "$repo/file.txt"
: > "$FAKE_HOOK_CALLS"
FAKE_CHECK_GIT=1 git -C "$repo" commit -qam "with -a" > /dev/null 2>&1
expect "24 git commit -a: the check creating its own repository passes (no inherited index)" bash -c \
  'git -C "$1" log --format=%s -1 | grep -qF "with -a"' _ "$repo"
expect "25 git commit -a: the check sees no GIT_INDEX_FILE" grep -qE '^index= ' "$FAKE_HOOK_ENV"
expect "26 git commit -a: the recorded tree is the committed tree" bash -c \
  'grep -qF "tree=$(git -C "$1" rev-parse "HEAD^{tree}")" "$2"' _ "$repo" "$FAKE_HOOK_ENV"
echo "staged" >> "$repo/file.txt"
git -C "$repo" add file.txt
echo "left out" >> "$repo/docs/SESSION_LOG.md"
git -C "$repo" commit -q -m "partial" > /dev/null 2>&1
expect "27 a commit leaving changes out hands over no tree, with the reason" \
  grep -qE '^index= tree=none:.+' "$FAKE_HOOK_ENV"
git -C "$repo" checkout -q -- docs/SESSION_LOG.md

# --- 15: the parent tree handed to the check (021 contract H8)
# parent_seen: the parent tree the fake check was given ("unset" when the variable was missing).
parent_seen() { sed -nE 's/.* parent=(.*)$/\1/p' "$FAKE_HOOK_ENV"; }
git -C "$repo" reset -q --hard
before="$(git -C "$repo" rev-parse 'HEAD^{tree}')"
echo "h8" >> "$repo/file.txt"
git -C "$repo" commit -qam "h8 normal" > /dev/null 2>&1
expect "34 H8: a commit hands over the tree of HEAD before the commit" test "$(parent_seen)" = "$before"
amended="$(git -C "$repo" rev-parse 'HEAD^{tree}')"
git -C "$repo" commit -q --amend -m "h8 amended" > /dev/null 2>&1
expect "35 H8: an amend hands over the tree of the commit being amended" test "$(parent_seen)" = "$amended"
first="$tmp_root/r15-first"
git init -q -b main "$first"
mkdir -p "$first/dev_config/git"
cp -r "$root/dev_config/git/hooks" "$first/dev_config/git/"
git -C "$first" config core.hooksPath dev_config/git/hooks
git -C "$first" add -A
git -C "$first" commit -q -m "first" > /dev/null 2>&1
expect "36 H8: a first commit hands over an empty parent tree" bash -c \
  'git -C "$1" log --format=%s -1 | grep -qF first && [ -z "$2" ]' _ "$first" "$(parent_seen)"
feature "$repo" h8-merge
git -C "$repo" checkout -q develop
develop_tree="$(git -C "$repo" rev-parse 'HEAD^{tree}')"
git -C "$repo" merge -q --no-ff -m "Merge h8-merge" h8-merge > /dev/null 2>&1
expect "37 H8: a merge hands over the tree of the first parent" bash -c \
  'git -C "$1" log --format=%s -1 | grep -qF "Merge h8-merge" && [ "$2" = "$3" ]' \
  _ "$repo" "$(parent_seen)" "$develop_tree"

# --- 12: pre-push starts the reporter and never blocks (H3, H4)
remote="$tmp_root/remote.git"
git init -q --bare "$remote"
git -C "$repo" remote add origin "$remote"
: > "$FAKE_HOOK_CALLS"
start=$SECONDS
FIN_CHART_GH=/nonexistent/gh git -C "$repo" push -q origin develop > /dev/null 2>&1
push_status=$?
expect "28 a push succeeds at once even without gh (H3)" bash -c \
  '[ "$1" -eq 0 ] && [ $(( $2 - $3 )) -le 5 ]' _ "$push_status" "$SECONDS" "$start"
expect "29 the reporter is started for the pushed head (H3)" bash -c \
  'for i in 1 2 3 4 5 6 7 8 9 10; do grep -qF "report --after-push $2" "$1" && exit 0; sleep 0.2; done; exit 1' \
  _ "$FAKE_HOOK_CALLS" "$(git -C "$repo" rev-parse develop)"
mkdir -p "$repo/.dev/logs"
printf 'time=2026-12-01 10:00:00\nexit=1\nunsent=abc:analyze\n' > "$repo/.dev/logs/report-latest.status"
echo "more" >> "$repo/file.txt"
git -C "$repo" -c core.hooksPath=/dev/null commit -qam "more"
out="$(git -C "$repo" push origin develop 2>&1)"
expect "30 the previous failed report is shown with the resend command (H4)" bash -c \
  'grep -qF "the previous report was not sent" <<< "$1" && grep -qF "scripts/report_checks.sh" <<< "$1"' _ "$out"

# --- 13: no hook moves develop (H5)
repo="$(new_repo r13)"
feature "$repo" f13 note
develop_before="$(git -C "$repo" rev-parse develop)"
out="$(merge_into "$repo" main f13)"
expect "31 a merge into main leaves develop where it was (H5)" \
  test "$(git -C "$repo" rev-parse develop)" = "$develop_before"
expect "32 no post-merge, post-commit or sync_develop.sh hook exists (H5)" bash -c \
  '! ls "$1"/dev_config/git/hooks | grep -qE "^(post-merge|post-commit|sync_develop\.sh)$"' _ "$repo"

# --- 14: every hook is executable in git, so a fresh clone runs it (found on GitHub, 020: the
# repository lives on a mount with core.fileMode false, and pre-push was committed as 100644)
expect "33 every hook of dev_config/git/hooks is executable in git" bash -c \
  'cd "$1" && [ -n "$(git ls-files -s dev_config/git/hooks)" ] && ! git ls-files -s dev_config/git/hooks | grep -v "^100755"' \
  _ "$root"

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

# --- 031: the git settings of scripts/install_dev_config.sh (specs/031-fix-no-ff-merge-option,
# contracts/install-git-settings.md G1-G9). The real install script runs in throwaway repositories
# with a bare remote; the owner's global and system git configuration are hidden (gi below), so a
# global pull.rebase or pull.ff cannot change what the cases see, and the script cannot write there.

gi() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git "$@"; }

# install_repo NAME: develop and main at one commit, pushed to a bare remote (develop tracking it),
# with a copy of the real install script and git hooks and empty dev_config/claude and vscode.
install_repo() {
  local dir="$tmp_root/$1" remote="$tmp_root/$1-remote.git"
  gi init -q --bare -b develop "$remote"
  gi init -q -b develop "$dir"
  mkdir -p "$dir/scripts" "$dir/dev_config/git" "$dir/dev_config/claude" "$dir/dev_config/vscode"
  cp "$root/scripts/install_dev_config.sh" "$dir/scripts/"
  cp -r "$root/dev_config/git/hooks" "$dir/dev_config/git/"
  touch "$dir/dev_config/claude/.keep" "$dir/dev_config/vscode/.keep"
  printf '.claude/\n.vscode/\n' > "$dir/.gitignore"
  echo "a" > "$dir/file.txt"
  gi -C "$dir" add -A
  gi -C "$dir" -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -q -m "initial"
  gi -C "$dir" config commit.gpgsign false
  gi -C "$dir" branch main
  gi -C "$dir" remote add origin "$remote"
  gi -C "$dir" -c core.hooksPath=/dev/null push -q -u origin develop main 2> /dev/null
  printf '%s' "$dir"
}

# run_install DIR: runs DIR's copy of the install script with -y and standard input closed; leaves
# its output in $out and its exit code in $status.
run_install() {
  out="$(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 bash "$1/scripts/install_dev_config.sh" -y 2>&1 < /dev/null)"
  status=$?
}

# The install script mirrors dev_config/ with rsync: without it every case below would fail for
# another reason, so its absence fails here by name (analysis L1).
expect "34 rsync is installed (scripts/install_dev_config.sh needs it; 031)" bash -c 'command -v rsync > /dev/null'

# no_merge_options DIR: neither develop nor main has a mergeOptions value.
no_merge_options() {
  ! gi -C "$1" config --get-all branch.develop.mergeoptions > /dev/null &&
    ! gi -C "$1" config --get-all branch.main.mergeoptions > /dev/null
}

# G1, G2, G4, G5: a fresh run
repo="$(install_repo i1)"
run_install "$repo"
expect "35 the setup succeeds in a repository (031)" test "$status" -eq 0
expect "36 core.hooksPath is dev_config/git/hooks (G1)" \
  test "$(gi -C "$repo" config --local core.hooksPath)" = dev_config/git/hooks
expect "37 a fresh run sets no mergeOptions on develop or main (G2)" no_merge_options "$repo"
expect "38 pull.ff is only in the repository configuration (G4)" \
  test "$(gi -C "$repo" config --local pull.ff)" = only
expect "39 the summary says pulls only fast-forward (G5)" grep -qiF "fast-forward" <<< "$out"
expect "40 the summary no longer prints --no-ff (G5)" bash -c '! grep -qF -- "--no-ff" <<< "$1"' _ "$out"
header="$(sed -n '1,/^set -euo pipefail/p' "$root/scripts/install_dev_config.sh")"
expect "41 the script header no longer describes --no-ff and names fast-forward-only pulls (FR-004)" \
  bash -c '! grep -qF -- "--no-ff" <<< "$1" && grep -qiF "fast-forward" <<< "$1"' _ "$header"

# G3, G6: a repository an earlier run left with forced merge commits (a key written twice too)
repo="$(install_repo i2)"
gi -C "$repo" config branch.develop.mergeOptions --no-ff
gi -C "$repo" config --add branch.develop.mergeOptions --no-ff
gi -C "$repo" config branch.main.mergeOptions --no-ff
gi -C "$repo" config branch.feature.mergeOptions --no-ff
run_install "$repo"
expect "42 the setup succeeds over the old setting (031)" test "$status" -eq 0
expect "43 the old mergeOptions of develop and main are removed, every value (G3)" no_merge_options "$repo"
expect "44 another branch's mergeOptions stays (G3)" \
  test "$(gi -C "$repo" config branch.feature.mergeoptions)" = --no-ff
settings_before="$(gi -C "$repo" config --local --list | sort)"
run_install "$repo"
expect "45 a second run succeeds and leaves the same settings (G6)" \
  bash -c '[ "$1" -eq 0 ] && [ "$2" = "$3" ]' _ "$status" "$settings_before" \
  "$(gi -C "$repo" config --local --list | sort)"

# Outside a git repository the git settings are skipped (spec Edge Cases, analysis E1).
plain="$tmp_root/i-plain"
mkdir -p "$plain/scripts" "$plain/dev_config/claude" "$plain/dev_config/vscode"
cp "$root/scripts/install_dev_config.sh" "$plain/scripts/"
run_install "$plain"
expect "46 outside a git repository the setup succeeds and skips the git settings" \
  bash -c '[ "$1" -eq 0 ] && grep -qF "Not a git repository yet" <<< "$2"' _ "$status" "$out"

# G7, G8: pulls after a merge made elsewhere (on GitHub)
repo="$(install_repo i3)"
run_install "$repo"
other="$tmp_root/i3-other"
gi clone -q -b develop "$tmp_root/i3-remote.git" "$other"
echo "b" >> "$other/file.txt"
gi -C "$other" -c core.hooksPath=/dev/null commit -q -am "merged on GitHub"
gi -C "$other" push -q origin develop 2> /dev/null
remote_head="$(gi -C "$other" rev-parse HEAD)"
: > "$FAKE_HOOK_CALLS"
gi -C "$repo" pull -q > /dev/null 2>&1 < /dev/null
expect "47 a pull after the remote moved fast-forwards to the remote commit (G7)" \
  test "$(gi -C "$repo" rev-parse HEAD)" = "$remote_head"
expect "48 the pull made no merge commit (G7)" test -z "$(gi -C "$repo" log --merges --format=%H)"
expect "49 the pull ran no hook (G7)" test -z "$(calls)"
echo "c" >> "$other/file.txt"
gi -C "$other" -c core.hooksPath=/dev/null commit -q -am "another merge on GitHub"
gi -C "$other" push -q origin develop 2> /dev/null
echo "d" > "$repo/local.txt"
gi -C "$repo" add local.txt
gi -C "$repo" -c core.hooksPath=/dev/null commit -q -m "local only"
head_before="$(gi -C "$repo" rev-parse HEAD)"
: > "$FAKE_HOOK_CALLS"
gi -C "$repo" pull -q > /dev/null 2>&1 < /dev/null
pull_status=$?
expect "50 a pull that would need a merge commit is refused (G8)" test "$pull_status" -ne 0
expect "51 the refused pull leaves HEAD and makes no merge commit (G8)" \
  bash -c '[ "$(git -C "$1" rev-parse HEAD)" = "$2" ] && [ -z "$(git -C "$1" log --merges --format=%H)" ]' \
  _ "$repo" "$head_before"
expect "52 the refused pull ran no hook (G8)" test -z "$(calls)"
gi -C "$repo" merge --abort > /dev/null 2>&1

# G9: the hooks still check commits and explicit merges on a work branch (US2, SC-003)
repo="$(install_repo i4)"
run_install "$repo"
gi -C "$repo" checkout -q -b 999-work develop
echo "work" > "$repo/work.txt"
gi -C "$repo" add work.txt
: > "$FAKE_HOOK_CALLS"
gi -C "$repo" commit -q -m "work" > /dev/null 2>&1
expect "53 a commit on a work branch still runs the full check once (G9)" test "$(calls)" = "check"
gi -C "$repo" checkout -q develop
echo "develop moved" >> "$repo/file.txt"
gi -C "$repo" -c core.hooksPath=/dev/null commit -q -am "develop moved"
gi -C "$repo" checkout -q 999-work
: > "$FAKE_HOOK_CALLS"
gi -C "$repo" merge -q -m "Merge develop" develop > /dev/null 2>&1
expect "54 git merge develop on a work branch still makes a merge commit (G9)" \
  test "$(gi -C "$repo" rev-list --parents -1 HEAD | wc -w)" -eq 3
expect "55 that merge still runs the full check once (G9)" test "$(calls)" = "check"

# FR-007: the documents of the merge flow (the repository's own files, read only; analysis D1, A1)
expect "56 CLAUDE.md says to update a branch with git pull --ff-only after a GitHub merge (FR-007)" \
  grep -qF -- "git pull --ff-only" "$root/CLAUDE.md"
expect "57 neither CLAUDE.md nor the install script forces merge commits (a line with mergeOptions and --no-ff)" \
  bash -c '! grep -h -- "--no-ff" "$1" "$2" | grep -qF "mergeOptions"' _ "$root/CLAUDE.md" \
  "$root/scripts/install_dev_config.sh"

echo
echo "[git-hooks-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
