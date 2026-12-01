#!/usr/bin/env bash
# Tests for the check flow scripts of 020 (specs/020-github-ci-checks/contracts/check-flows.md):
# scripts/check.sh driven by the item list (K1–K5, P4) and scripts/check_flutter_version.sh.
#
# Every case runs the real scripts against fake items (FIN_CHART_CHECK_ITEMS), a fake
# flutter (FIN_CHART_FLUTTER) and logs in a temporary directory (FIN_CHART_LOG_DIR);
# nothing outside the temporary directory is written.
#
# Usage: scripts/test_check_report.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

# clean_git_env: removes the git variables a git hook passes down (GIT_INDEX_FILE, ...), so the
# throwaway repositories below never use the outer repository's index (020 research D4).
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
# The same for what scripts/check.sh hands to a run (this script runs inside the pre-commit
# hook's check): every case sets what it needs itself.
unset FIN_CHART_RECORD_TREE FIN_CHART_RUN_ALL FIN_CHART_CLOCK FIN_CHART_CHECKS_DIR FIN_CHART_CHECK_ITEMS \
  FIN_CHART_GH FIN_CHART_VERIFY_TOOL FIN_CHART_VERIFY_SCRIPT

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

# expect NAME COMMAND...: one case; passes when COMMAND succeeds.
expect() {
  local name="$1"
  shift
  if "$@"; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name"
    failed=$((failed + 1))
  fi
}

contains() { grep -qF -- "$2" <<< "$1"; }
lacks() { ! grep -qF -- "$2" <<< "$1"; }

export FIN_CHART_LOG_DIR="$tmp_root/logs"
export FIN_CHART_CHECK_REPORTS=0
marks="$tmp_root/marks"
mkdir -p "$FIN_CHART_LOG_DIR" "$marks"

# fake ITEM EXIT [SECONDS]: a command that records ITEM and its arguments, moves the fake clock
# (FIN_CHART_CLOCK reads $tmp_root/clock) forward by SECONDS without waiting, and exits EXIT.
fake() {
  local file="$tmp_root/fake-$1.sh"
  cat > "$file" <<FAKE
#!/usr/bin/env bash
echo "$1 \$*" >> "$marks/calls"
clock="$tmp_root/clock"
[ -f "\$clock" ] && echo \$(( \$(cat "\$clock") + ${3:-0} )) > "\$clock"
echo "output of $1"
exit $2
FAKE
  printf 'bash %s' "$file"
}

# items FILE LINE...: writes an item list (name|where|required|output|log|command).
items() {
  local file="$1"
  shift
  printf '%s\n' "$@" > "$file"
}

# run_check ARGS...: runs scripts/check.sh with the current FIN_CHART_CHECK_ITEMS; prints its
# output and leaves its exit code in $status.
run_check() {
  rm -f "$marks/calls"
  out="$(bash "$root/scripts/check.sh" "$@" 2>&1)"
  status=$?
}
calls() { cat "$marks/calls" 2> /dev/null; }

# --- K1: a full run, every local item in order
list="$tmp_root/items-pass"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 0)" \
  "test|both|both|capture|test-latest.log|$(fake test 0)" \
  "ci-only|ci|ci|capture|ci-only-latest.log|$(fake ci-only 0)" \
  "integration-device|local|local|tee|integration-device-latest.log|$(fake integration-device 0)"
export FIN_CHART_CHECK_ITEMS="$list"
run_check
expect "1 a full run with passing items exits 0" test "$status" -eq 0
expect "2 every local item runs once, in order" test "$(calls | cut -d' ' -f1 | tr '\n' ' ')" = "analyze test integration-device "
expect "3 an item that runs only on GitHub is not run locally" lacks "$(calls)" "ci-only"
expect "4 the result table has one line per local item" bash -c '[ "$(grep -cE "^(analyze|test|integration-device): passed$" <<< "$1")" -eq 3 ]' _ "$out"
expect "5 a captured item's output goes to its log" grep -qF "output of test" "$FIN_CHART_LOG_DIR/test-latest.log"
expect "6 a tee item's output is printed and saved" bash -c 'grep -qF "output of integration-device" <<< "$1" && grep -qF "output of integration-device" "$2"' _ "$out" "$FIN_CHART_LOG_DIR/integration-device-latest.log"

env_probe="$tmp_root/env-probe.sh"
printf '#!/usr/bin/env bash\necho "tree=${FIN_CHART_RECORD_TREE:-} all=${FIN_CHART_RUN_ALL:-}" > "%s/probe"\n' \
  "$tmp_root" > "$env_probe"
items "$list" "probe|local|local|capture|probe-latest.log|bash $env_probe"
FIN_CHART_RECORD_TREE=none:outer FIN_CHART_RUN_ALL=1 bash "$root/scripts/check.sh" > /dev/null 2>&1
expect "6a what the caller hands to check.sh never reaches the items (found in the hook, 020)" \
  grep -qx "tree= all=" "$tmp_root/probe"

list="$tmp_root/items-fail"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 1)" \
  "test|both|both|capture|test-latest.log|$(fake test 0)" \
  "integration-device|local|local|tee|integration-device-latest.log|$(fake integration-device 0)" \
  "integration-web|both|local|tee|integration-web-latest.log|$(fake integration-web 0)"
export FIN_CHART_CHECK_ITEMS="$list"
run_check
expect "7 a failing item fails the run" test "$status" -ne 0
expect "8 the items after a failing one still run" contains "$(calls)" "test"
expect "9 the integration items are not run after an earlier failure" bash -c '! grep -q integration <<< "$1"' _ "$(calls)"
expect "10 the table says which item failed and where its log is" contains "$out" "analyze: FAILED -> .dev/logs/analyze-latest.log"
expect "11 the table shows the integration items as not run" contains "$out" "integration-web: not run"
expect "12 a failing captured item's log is printed" contains "$out" "output of analyze"

# --- K2: --only
list="$tmp_root/items-only"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 0)" \
  "test|both|both|capture|test-latest.log|$(fake test 1)" \
  "language|both|both|capture|language-latest.log|$(fake language 0)"
export FIN_CHART_CHECK_ITEMS="$list"
run_check --only language
expect "13 --only runs that item alone" test "$(calls)" = "language "
expect "14 --only exits with the item's result" test "$status" -eq 0
run_check --only test
expect "15 --only of a failing item fails" test "$status" -ne 0
run_check --only nothing-like-this
expect "16 --only with an unknown item exits 2" test "$status" -eq 2
expect "17 --only with an unknown item runs nothing" test -z "$(calls)"
run_check --list
expect "18 --list prints the items without running them" bash -c 'grep -q "^language" <<< "$1" && [ -z "$2" ]' _ "$out" "$(calls)"

# --- K4: --fix reaches the analyzer item only
run_check --fix
expect "19 --fix is passed to the analyze item" contains "$(calls)" "analyze --fix"
expect "20 --fix is not passed to other items" bash -c '! grep -q "^test --fix" <<< "$1"' _ "$(calls)"

# --- K5: the two budgets
list="$tmp_root/items-budget"
items "$list" \
  "integration-script-tests|both|both|capture|integration-script-tests-latest.log|$(fake integration-script-tests 0 10)" \
  "git-hook-tests|both|both|capture|git-hooks-tests-latest.log|$(fake git-hook-tests 0 10)" \
  "check-report-tests|both|both|capture|check-report-tests-latest.log|$(fake check-report-tests 0 30)" \
  "added-checks-time|local|local|stream|added-checks-time-latest.log|builtin added-checks-time"
export FIN_CHART_CHECK_ITEMS="$list"
echo 1000 > "$tmp_root/clock"
export FIN_CHART_CLOCK="cat $tmp_root/clock"
FIN_CHART_ADDED_CHECKS_BUDGET=19 FIN_CHART_CHECK_REPORT_BUDGET=29 run_check
expect "21 added-checks-time fails when the two script tests exceed its budget" contains "$out" "added-checks-time: FAILED -> .dev/logs/added-checks-time-latest.log (20 s of 19 s)"
expect "23 check-report-tests fails over its own budget in a full run" contains "$out" "check-report-tests: FAILED -> .dev/logs/check-report-tests-latest.log (over its budget: 30 s of 29 s)"
FIN_CHART_ADDED_CHECKS_BUDGET=20 FIN_CHART_CHECK_REPORT_BUDGET=30 run_check
expect "22 added-checks-time leaves check-report-tests out of its sum, the budget itself passes" bash -c 'grep -qF "added-checks-time: passed (20 s of 20 s)" <<< "$1" && [ "$2" -eq 0 ]' _ "$out" "$status"
FIN_CHART_CHECK_REPORT_BUDGET=1 run_check --only check-report-tests
expect "24 --only check-report-tests applies no budget (a slower GitHub runner)" test "$status" -eq 0
unset FIN_CHART_CLOCK
rm -f "$tmp_root/clock"

# --- P4: GitHub unreachable for github-settings
list="$tmp_root/items-settings"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 0)" \
  "github-settings|local|local|capture|github-settings-latest.log|$(fake github-settings 3)" \
  "integration-device|local|local|tee|integration-device-latest.log|$(fake integration-device 3)"
export FIN_CHART_CHECK_ITEMS="$list"
run_check
expect "25 github-settings exiting 3 is shown as not verified" contains "$out" "github-settings: not verified"
expect "26 exit 3 of any other item is a failure (missing prerequisites)" contains "$out" "integration-device: FAILED"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 0)" \
  "github-settings|local|local|capture|github-settings-latest.log|$(fake github-settings 3)"
run_check
expect "27 a not verified github-settings does not fail the run" test "$status" -eq 0

# --- check_items.sh
expect "28 check_items.sh --list reads FIN_CHART_CHECK_ITEMS" bash -c 'bash "$1/scripts/check_items.sh" --list | grep -q "^analyze	both	both	analyze-latest.log	capture	"' _ "$root"
items "$list" \
  "a|local|local|capture|a-latest.log|x" \
  "b|ci|ci|capture|b-latest.log|x" \
  "c|both|local|capture|c-latest.log|x" \
  "d|ci-pr-develop|ci|capture|d-latest.log|x"
expect "29 --ci-json lists ci and both items only" test "$(bash "$root/scripts/check_items.sh" --ci-json)" = '["b","c"]'
unset FIN_CHART_CHECK_ITEMS

# --- flutter-version (T007)
pin="$tmp_root/flutter-version"
echo "3.50.0" > "$pin"
fake_flutter="$tmp_root/flutter"
cat > "$fake_flutter" <<'FAKE'
#!/usr/bin/env bash
[ "$*" = "--version --machine" ] || exit 9
printf '{\n  "frameworkVersion": "%s",\n  "channel": "stable"\n}\n' "$FAKE_FLUTTER_VERSION"
FAKE
chmod +x "$fake_flutter"
version_out="$(FIN_CHART_FLUTTER="$fake_flutter" FIN_CHART_FLUTTER_PIN="$pin" FAKE_FLUTTER_VERSION=3.50.0 \
  bash "$root/scripts/check_flutter_version.sh" 2>&1)"
expect "30 the pinned Flutter version passes" test $? -eq 0
version_out="$(FIN_CHART_FLUTTER="$fake_flutter" FIN_CHART_FLUTTER_PIN="$pin" FAKE_FLUTTER_VERSION=3.51.1 \
  bash "$root/scripts/check_flutter_version.sh" 2>&1)"
version_status=$?
expect "31 a different Flutter version fails" test "$version_status" -ne 0
expect "32 the failure names both versions" bash -c 'grep -qF "3.50.0" <<< "$1" && grep -qF "3.51.1" <<< "$1"' _ "$version_out"
expect "33 the real pin file holds one release tag" grep -qxE '[0-9]+\.[0-9]+\.[0-9]+' "$root/dev_config/flutter-version"

# ===== Phase 4 (US2): recording, reporting, verifying =====
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export FIN_CHART_CHECKS_DIR="$tmp_root/checks"

# new_project NAME: a throwaway repository holding copies of the scripts under test, one commit,
# origin https://github.com/o/r.git; prints its path.
new_project() {
  local dir="$tmp_root/$1"
  mkdir -p "$dir/scripts" "$dir/tool"
  cp "$root/scripts/check.sh" "$root/scripts/check_items.sh" "$root/scripts/report_checks.sh" \
    "$root/scripts/verify_pr_checks.sh" "$dir/scripts/"
  cp "$root/tool/verify_checks.dart" "$dir/tool/"
  printf '.dev/\n' > "$dir/.gitignore"
  echo a > "$dir/file.txt"
  git init -q -b work "$dir"
  git -C "$dir" add -A
  git -C "$dir" -c core.hooksPath=/dev/null commit -q -m initial
  git -C "$dir" remote add origin https://github.com/o/r.git
  printf '%s' "$dir"
}
tree_of() { git -C "$1" rev-parse "${2:-HEAD}^{tree}"; }

# --- K3: results recorded by tree
list="$tmp_root/items-record"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|$(fake analyze 0)" \
  "test|both|both|capture|test-latest.log|$(fake test 1)" \
  "github-settings|local|local|capture|github-settings-latest.log|$(fake github-settings 3)" \
  "integration-device|local|local|tee|integration-device-latest.log|$(fake integration-device 0)"
export FIN_CHART_CHECK_ITEMS="$list"
project="$(new_project k3)"
(cd "$project" && bash scripts/check.sh > /dev/null 2>&1)
record="$FIN_CHART_CHECKS_DIR/$(tree_of "$project").tsv"
expect "34 a full run on a clean tree records its results under the tree" test -s "$record"
expect "35 each record line holds item, state, summary and time" bash -c \
  'grep -qE "^analyze	success	[^	]+	[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z$" "$1" && grep -qE "^test	failure	" "$1"' _ "$record"
expect "36 an item not run and a not verified item have no line" bash -c \
  '! grep -qE "^(integration-device|github-settings)	" "$1"' _ "$record"
expect "37 summaries are at most 140 characters" bash -c \
  '! cut -f3 "$1" | grep -qE "^.{141,}$"' _ "$record"
echo b >> "$project/file.txt"
dirty_out="$(cd "$project" && bash scripts/check.sh 2>&1)"
expect "38 a tree with unstaged changes records nothing and says why" bash -c \
  '[ "$(ls "$1" | wc -l)" -eq 1 ] && grep -qF "results not recorded: the working tree differs from the index" <<< "$2"' \
  _ "$FIN_CHART_CHECKS_DIR" "$dirty_out"
git -C "$project" checkout -q -- file.txt
echo new > "$project/untracked.txt"
untracked_out="$(cd "$project" && bash scripts/check.sh 2>&1)"
expect "39 an untracked file also prevents recording" grep -qF "results not recorded" <<< "$untracked_out"
rm "$project/untracked.txt"
(cd "$project" && FIN_CHART_RECORD_TREE=0123456789abcdef0123456789abcdef01234567 bash scripts/check.sh > /dev/null 2>&1)
expect "40 a tree handed over by the hook is used as given" \
  test -s "$FIN_CHART_CHECKS_DIR/0123456789abcdef0123456789abcdef01234567.tsv"
hook_out="$(cd "$project" && FIN_CHART_RECORD_TREE='none:the commit leaves out unstaged changes' bash scripts/check.sh 2>&1)"
expect "41 the hook's reason for not recording is printed" grep -qF "the commit leaves out unstaged changes" <<< "$hook_out"
for n in $(seq 1 205); do
  touch -d "2026-01-01 00:00:$((n % 60))" "$FIN_CHART_CHECKS_DIR/$(printf '%040x' "$n").tsv"
done
echo keep > "$FIN_CHART_CHECKS_DIR/pushes.tsv"
(cd "$project" && bash scripts/check.sh > /dev/null 2>&1)
expect "42 only the 200 newest records are kept, the new one among them" bash -c \
  '[ "$(ls "$1" | grep -cE "^[0-9a-f]{40}\.tsv$")" -eq 200 ] && [ -s "$2" ]' _ "$FIN_CHART_CHECKS_DIR" "$record"
expect "42a pruning leaves the other files of the folder alone" test -s "$FIN_CHART_CHECKS_DIR/pushes.tsv"
rm -f "$FIN_CHART_CHECKS_DIR"/*.tsv

# --- R1–R6: reporting with a fake gh
fake_gh_dir="$tmp_root/gh"
mkdir -p "$fake_gh_dir"
export FAKE_GH_DIR="$fake_gh_dir" FAKE_GH_CALLS="$tmp_root/gh-calls"
cat > "$tmp_root/fake-gh" <<'FAKE'
#!/usr/bin/env bash
# Fake gh: logs every call; `api -X POST ...` succeeds unless FAKE_GH_FAIL; `api <path>` prints
# $FAKE_GH_DIR/<path with / as _>.json or fails; `pr list` prints $FAKE_GH_DIR/pr-list.json.
echo "gh $*" >> "$FAKE_GH_CALLS"
[ -n "${FAKE_GH_FAIL:-}" ] && exit 1
if [ "$1" = api ] && [ "$2" = -X ]; then
  # A body given with --input - is kept as $FAKE_GH_DIR/input-<method>-<path with / as _>.json.
  case " $* " in
    *" --input - "*) cat > "$FAKE_GH_DIR/input-$3-$(printf '%s' "$4" | tr '/' '_').json" ;;
  esac
  echo '{}'
  exit 0
fi
if [ "$1" = api ]; then
  file="$FAKE_GH_DIR/$(printf '%s' "$2" | tr '/' '_').json"
  [ -f "$file" ] && { cat "$file"; exit 0; }
  echo "gh: Not Found (HTTP 404)" >&2
  exit 1
fi
if [ "$1 $2" = "pr list" ]; then
  [ -f "$FAKE_GH_DIR/pr-list.json" ] && { cat "$FAKE_GH_DIR/pr-list.json"; exit 0; }
  exit 1
fi
exit 1
FAKE
chmod +x "$tmp_root/fake-gh"
export FIN_CHART_GH="$tmp_root/fake-gh"
gh_calls() { cat "$FAKE_GH_CALLS" 2> /dev/null; }

project="$(new_project r)"
sha="$(git -C "$project" rev-parse HEAD)"
long_summary="$(printf 'x%.0s' $(seq 1 200))"
printf 'analyze\tsuccess\tpassed in 3s\t2026-12-01T10:00:00Z\ntest\tfailure\t%s\t2026-12-01T10:00:00Z\n' \
  "$long_summary" > "$FIN_CHART_CHECKS_DIR/$(tree_of "$project").tsv"
: > "$FAKE_GH_CALLS"
(cd "$project" && bash scripts/report_checks.sh HEAD > /dev/null 2>&1)
report_status=$?
expect "43 R1: one status per record line, on the commit" bash -c \
  '[ "$(grep -c "^gh api -X POST repos/o/r/statuses/$2 " "$1")" -eq 2 ]' _ "$FAKE_GH_CALLS" "$sha"
expect "44 R1: context local/<item>, the state and the summary are sent" bash -c \
  'grep -qF -- "-f context=local/analyze -f state=success -f description=passed in 3s" "$1"' _ "$FAKE_GH_CALLS"
expect "45 R5: descriptions are cut to 140 characters" bash -c \
  'd="$(grep -oE "context=local/test -f state=failure -f description=x+" "$1" | sed "s/.*description=//")"
   [ "${#d}" -eq 140 ]' _ "$FAKE_GH_CALLS"
expect "46 R5: no target_url leaves the machine" bash -c '! grep -qF target_url "$1"' _ "$FAKE_GH_CALLS"
expect "47 R1: a successful report exits 0" test "$report_status" -eq 0
echo c >> "$project/file.txt"
git -C "$project" -c core.hooksPath=/dev/null commit -qam second
: > "$FAKE_GH_CALLS"
no_record_out="$(cd "$project" && bash scripts/report_checks.sh HEAD 2>&1)"
expect "48 R1: a commit without a record posts nothing and is listed" bash -c \
  '! grep -q "POST" "$1" && grep -qF "no local results" <<< "$2"' _ "$FAKE_GH_CALLS" "$no_record_out"
git -C "$project" reset -q --hard HEAD~1

: > "$FAKE_GH_CALLS"
(cd "$project" && FAKE_GH_FAIL=1 bash scripts/report_checks.sh HEAD > /dev/null 2>&1)
fail_status=$?
expect "49 R4: a gh failure exits 1" test "$fail_status" -eq 1
expect "50 R4: the unsent pairs are listed in report-latest.status" bash -c \
  'grep -qE "^unsent=.*$2:analyze" "$1/report-latest.status" && grep -qE "^exit=1$" "$1/report-latest.status"' \
  _ "$FIN_CHART_LOG_DIR" "$sha"

export FIN_CHART_VERIFY_SCRIPT="$tmp_root/fake-verify.sh"
printf '#!/usr/bin/env bash\necho "verify $*" >> "%s/verify-calls"\n' "$tmp_root" > "$FIN_CHART_VERIFY_SCRIPT"
: > "$FAKE_GH_CALLS"
(cd "$project" && FIN_CHART_REPORT_WAIT=1 FIN_CHART_REPORT_POLL=1 bash scripts/report_checks.sh --after-push "$sha" > /dev/null 2>&1)
wait_status=$?
expect "51 R2: --after-push gives up when the commit never appears on GitHub" bash -c \
  '[ "$1" -eq 1 ] && ! grep -q POST "$2"' _ "$wait_status" "$FAKE_GH_CALLS"
expect "51a R2: a head GitHub never got is not recorded for the verifier (a refused push)" bash -c \
  '! grep -q "^$2	" "$1/pushes.tsv" 2> /dev/null' _ "$FIN_CHART_CHECKS_DIR" "$sha"
echo '{}' > "$fake_gh_dir/repos_o_r_commits_$sha.json"
: > "$FAKE_GH_CALLS"
(cd "$project" && FIN_CHART_REPORT_POLL=1 bash scripts/report_checks.sh --after-push "$sha" > /dev/null 2>&1)
expect "52 R2: --after-push posts once the commit is visible" bash -c \
  'grep -q "^gh api repos/o/r/commits/$2$" "$1" && grep -q "POST repos/o/r/statuses/$2" "$1"' _ "$FAKE_GH_CALLS" "$sha"
expect "53 R2: --after-push records the push time of the head" bash -c \
  'grep -qE "^$2	[0-9]+$" "$1/pushes.tsv"' _ "$FIN_CHART_CHECKS_DIR" "$sha"
expect "54 R2: --after-push starts the verifier afterwards" bash -c \
  'for i in 1 2 3 4 5 6 7 8 9 10; do [ -s "$1/verify-calls" ] && exit 0; sleep 0.2; done; exit 1' _ "$tmp_root"

other="$(git -C "$project" commit-tree "$(tree_of "$project")" -p HEAD -m other)"
echo '{}' > "$fake_gh_dir/repos_o_r_commits_$other.json"
: > "$FIN_CHART_CHECKS_DIR/pushes.tsv"
(cd "$project" && FIN_CHART_REPORT_POLL=1 bash scripts/report_checks.sh --after-push "$sha" > /dev/null 2>&1) &
(cd "$project" && FIN_CHART_REPORT_POLL=1 bash scripts/report_checks.sh --after-push "$other" > /dev/null 2>&1) &
wait
expect "55 R6: two reporters at once keep both push lines" bash -c \
  'grep -q "^$2	" "$1/pushes.tsv" && grep -q "^$3	" "$1/pushes.tsv"' _ "$FIN_CHART_CHECKS_DIR" "$sha" "$other"
expect "56 R6: report-latest.status is a complete file" bash -c \
  'grep -qE "^exit=[0-9]+$" "$1/report-latest.status" && grep -qE "^time=" "$1/report-latest.status"' _ "$FIN_CHART_LOG_DIR"
unset FIN_CHART_VERIFY_SCRIPT

echo d >> "$project/file.txt"
run_dirty="$(cd "$project" && bash scripts/report_checks.sh --run HEAD 2>&1)"
run_dirty_status=$?
expect "57 R3: --run refuses a working tree with changes" bash -c \
  '[ "$1" -eq 2 ] && grep -qF "clean working tree" <<< "$2"' _ "$run_dirty_status" "$run_dirty"
git -C "$project" checkout -q -- file.txt
rm -f "$FIN_CHART_CHECKS_DIR"/*.tsv
: > "$FAKE_GH_CALLS"
rm -f "$marks/calls"
(cd "$project" && FIN_CHART_VERIFY_SCRIPT=/bin/true bash scripts/report_checks.sh --run HEAD > /dev/null 2>&1)
expect "58 R3: --run runs every local item, integration included after a failure" bash -c \
  'grep -q "^integration-device" "$1"' _ "$marks/calls"
expect "59 R3: --run records under the commit's tree and reports" bash -c \
  '[ -s "$1/$2.tsv" ] && grep -q "POST repos/o/r/statuses/$3" "$4"' \
  _ "$FIN_CHART_CHECKS_DIR" "$(tree_of "$project")" "$sha" "$FAKE_GH_CALLS"

# --- V1, V4, V5: the verifier's flow (the judgement itself: test/tool/verify_checks_test.dart)
fake_tool="$tmp_root/fake-verify-tool.sh"
cat > "$fake_tool" <<'FAKE'
#!/usr/bin/env bash
# Fake judgement: "pr" prints FAKE_PR_LINE; "head" prints FAKE_HEAD_STATE for the --sha given.
if [ "$1" = pr ]; then [ -n "${FAKE_PR_LINE:-}" ] && echo "$FAKE_PR_LINE"; exit 0; fi
sha="$(sed -n 's/.*--sha \([^ ]*\).*/\1/p' <<< "$*")"
printf '%s\t%s\t-\t3\t20\tyes\n' "$sha" "${FAKE_HEAD_STATE:-pass}"
FAKE
chmod +x "$fake_tool"
export FIN_CHART_VERIFY_TOOL="bash $fake_tool"
echo '[]' > "$fake_gh_dir/pr-list.json"
printf '%s\t%s\n' "$sha" "$(date +%s)" > "$FIN_CHART_CHECKS_DIR/pushes.tsv"
rm -f "$FIN_CHART_CHECKS_DIR/verified.tsv" "$FIN_CHART_LOG_DIR"/verify-latest.*
(cd "$project" && FAKE_PR_LINE= bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "60 V1: without an open pull request nothing is verified" bash -c \
  'grep -qF "no open pull request" "$1/verify-latest.log" && [ ! -s "$2/verified.tsv" ]' \
  _ "$FIN_CHART_LOG_DIR" "$FIN_CHART_CHECKS_DIR"
echo '{"statuses":[]}' > "$fake_gh_dir/repos_o_r_commits_${sha}_status.json"
echo '{"check_runs":[]}' > "$fake_gh_dir/repos_o_r_commits_${sha}_check-runs.json"
pr_line="$(printf '7\tdevelop\t%s\tCLEAN\tno' "$sha")"
(cd "$project" && FAKE_PR_LINE="$pr_line" bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "61 V1: a finished head is verified once and recorded" bash -c \
  'grep -qE "^$3	pass	" "$1/verified.tsv" && grep -qF "$3" "$2/verify-latest.log" && grep -qE "^exit=0$" "$2/verify-latest.status"' \
  _ "$FIN_CHART_CHECKS_DIR" "$FIN_CHART_LOG_DIR" "$sha"
: > "$FAKE_GH_CALLS"
(cd "$project" && FAKE_PR_LINE="$pr_line" bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "62 V1: a verified head is not fetched again" bash -c '! grep -q "commits/$2/status" "$1"' _ "$FAKE_GH_CALLS" "$sha"
: > "$FIN_CHART_CHECKS_DIR/verified.tsv"
(cd "$project" && FAKE_PR_LINE="$pr_line" FAKE_HEAD_STATE=pending FIN_CHART_VERIFY_WAIT=1 FIN_CHART_VERIFY_POLL=1 \
  bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "63 V1: a head still running is left unverified after the wait" bash -c \
  '! grep -q "^$2	" "$1/verified.tsv" && grep -q "pending" "$3/verify-latest.log"' \
  _ "$FIN_CHART_CHECKS_DIR" "$sha" "$FIN_CHART_LOG_DIR"
(cd "$project" && FAKE_PR_LINE="$pr_line" FAKE_HEAD_STATE=fail bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "64 V4: a failed head makes verify-latest.status say so" bash -c \
  'grep -qE "^exit=1$" "$1/verify-latest.status" && grep -qE "^failed=.*$2" "$1/verify-latest.status"' \
  _ "$FIN_CHART_LOG_DIR" "$sha"
: > "$FIN_CHART_CHECKS_DIR/verified.tsv"
(cd "$project" && FAKE_PR_LINE="$pr_line" FAKE_GH_FAIL=1 bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
gh_fail_status=$?
expect "65 V4: a gh failure is logged and never fails the caller" bash -c \
  '[ "$1" -eq 0 ] && grep -qi "could not" "$2/verify-latest.log"' _ "$gh_fail_status" "$FIN_CHART_LOG_DIR"
rm -f "$FIN_CHART_LOG_DIR"/verify-latest.*
flock "$FIN_CHART_CHECKS_DIR/verify.lock" sleep 1 &
locker=$!
sleep 0.3
(cd "$project" && FAKE_PR_LINE="$pr_line" bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
lock_status=$?
expect "66 V5: a second verifier exits 0 at once without writing" bash -c \
  '[ "$1" -eq 0 ] && [ ! -e "$2/verify-latest.log" ]' _ "$lock_status" "$FIN_CHART_LOG_DIR"
wait "$locker"
unset FIN_CHART_VERIFY_TOOL

# One run through the real Dart judgement (tool/verify_checks.dart), to check the wiring.
pushed_at="$(date -u +%s)"
printf '%s\t%s\n' "$sha" "$pushed_at" > "$FIN_CHART_CHECKS_DIR/pushes.tsv"
: > "$FIN_CHART_CHECKS_DIR/verified.tsv"
printf '[{"number":7,"baseRefName":"develop","headRefOid":"%s","mergeStateStatus":"BLOCKED","isDraft":false}]\n' \
  "$sha" > "$fake_gh_dir/pr-list.json"
printf '{"statuses":[{"context":"local/analyze","state":"success","created_at":"%s"}]}\n' \
  "$(date -u -d "@$((pushed_at + 5))" +%Y-%m-%dT%H:%M:%SZ)" > "$fake_gh_dir/repos_o_r_commits_${sha}_status.json"
printf '{"check_runs":[{"name":"ci/analyze","status":"completed","conclusion":"success","completed_at":"%s"}]}\n' \
  "$(date -u -d "@$((pushed_at + 120))" +%Y-%m-%dT%H:%M:%SZ)" > "$fake_gh_dir/repos_o_r_commits_${sha}_check-runs.json"
echo '{}' > "$fake_gh_dir/repos_o_r_branches_develop_protection.json"
items "$list" "analyze|both|both|capture|analyze-latest.log|x" "test|both|both|capture|test-latest.log|x"
(cd "$project" && bash scripts/verify_pr_checks.sh --branch work > /dev/null 2>&1)
expect "67 V1: the real judgement reports the missing contexts of a protected base" bash -c \
  'grep -qE "^$2	fail	local/test,ci/test	2	5	yes$" "$1/verified.tsv"' _ "$FIN_CHART_CHECKS_DIR" "$sha"
unset FIN_CHART_CHECK_ITEMS

# ===== Phase 5 (US3): the audit before publishing (A1-A3) =====
audit="$root/scripts/publish_audit.sh"
# The planted values are put together at run time, so this file never holds one itself (the
# audit of this repository's history would find it).
planted_token="gh""p_$(printf 'A%.0s' $(seq 1 36))"
planted_key_header="-----BEGIN RSA PRIVATE"" KEY-----"
planted_repo="$tmp_root/planted"
git init -q -b main "$planted_repo"
printf '%s\nMIIEow\n' "$planted_key_header" > "$planted_repo/id_rsa"
printf 'const token = "%s";\n' "$planted_token" > "$planted_repo/config.dart"
printf '%s = "%s"\n' password "hunter2-secret" > "$planted_repo/settings.ini"
printf 'storePassword=x\n' > "$planted_repo/key.properties"
echo ok > "$planted_repo/readme.txt"
git -C "$planted_repo" add -A
GIT_AUTHOR_EMAIL=someone@example.com git -C "$planted_repo" -c core.hooksPath=/dev/null commit -q -m planted
git -C "$planted_repo" rm -q id_rsa config.dart settings.ini key.properties
GIT_AUTHOR_EMAIL=1+someone@users.noreply.github.com GIT_COMMITTER_EMAIL=1+someone@users.noreply.github.com \
  git -C "$planted_repo" -c core.hooksPath=/dev/null commit -q -m "removed again"
audit_out="$(cd "$planted_repo" && bash "$audit" 2>&1)"
audit_status=$?
expect "68 A2: findings make the audit exit 1" test "$audit_status" -eq 1
expect "69 A1: a private key header in history is found, with its path" bash -c \
  'grep -qE "private key.*id_rsa" <<< "$1"' _ "$audit_out"
expect "70 A1: a token is found, showing only its first 4 characters" bash -c \
  'grep -qE "token.*config\.dart.*ghp_" <<< "$1" && ! grep -qF "$2" <<< "$1" && ! grep -qF "ghp_A" <<< "$1"' \
  _ "$audit_out" "$planted_token"
expect "71 A1: a password with a value is found without the value" bash -c \
  'grep -qE "password.*settings\.ini" <<< "$1" && ! grep -qF "hunter2-secret" <<< "$1"' _ "$audit_out"
expect "72 A1: a key.properties file is found" grep -qE "file name.*key\.properties" <<< "$audit_out"
expect "73 A2: an author address that is not noreply is found" grep -qE "address.*example\.com" <<< "$audit_out"
expect "74 A2: noreply addresses are not findings" bash -c '! grep -q "users.noreply.github.com" <<< "$1"' _ "$audit_out"

clean_repo="$tmp_root/clean"
git init -q -b main "$clean_repo"
echo "plain text" > "$clean_repo/a.txt"
git -C "$clean_repo" add -A
GIT_AUTHOR_EMAIL=1+someone@users.noreply.github.com GIT_COMMITTER_EMAIL=1+someone@users.noreply.github.com \
  git -C "$clean_repo" -c core.hooksPath=/dev/null commit -q -m clean
(cd "$clean_repo" && bash "$audit" > /dev/null 2>&1)
expect "75 A2: a clean repository with noreply addresses only exits 0" test $? -eq 0

bare="$tmp_root/served.git"
git clone -q --bare "$clean_repo" "$bare"
pulled="$(cd "$planted_repo" && git rev-parse HEAD~1)"
git -C "$bare" fetch -q "$planted_repo" "$pulled:refs/pull/1/head"
repo_out="$(bash "$audit" --repo "$bare" 2>&1)"
repo_status=$?
expect "76 A3: --repo scans every ref the server has, pull request refs included" bash -c \
  '[ "$1" -eq 1 ] && grep -qE "private key.*id_rsa" <<< "$2"' _ "$repo_status" "$repo_out"
expect "77 A3: --repo works on a copy and leaves the source alone" bash -c \
  '[ "$(git -C "$1" for-each-ref | wc -l)" -eq 2 ]' _ "$bare"

# ===== Phase 5 (US3): branch protection (P1-P3) =====
protect="$root/scripts/github_protection.sh"
project="$(new_project p)"
cp "$root/scripts/github_protection.sh" "$project/scripts/"
list="$tmp_root/items-protect"
items "$list" \
  "analyze|both|both|capture|analyze-latest.log|x" \
  "timing|both|local|capture|timing-latest.log|x" \
  "web|both|local|capture|web-latest.log|x" \
  "session-log|ci-pr-develop|ci|capture|session-log-latest.log|x"
export FIN_CHART_CHECK_ITEMS="$list"
rm -f "$fake_gh_dir"/repos_o_r_branches_*_protection.json "$fake_gh_dir"/input-*
: > "$FAKE_GH_CALLS"
show_out="$(cd "$project" && bash scripts/github_protection.sh 2>&1)"
expect "78 P1: --show plans develop with every required context, ci/session-log included" bash -c \
  'grep -qF "develop: {\"required_status_checks\":{\"strict\":true,\"contexts\":[\"local/analyze\",\"local/timing\",\"local/web\",\"ci/analyze\",\"ci/session-log\"]}" <<< "$1"' \
  _ "$show_out"
expect "79 P1: --show plans main without ci/session-log, not strict" bash -c \
  'grep -qF "main: {\"required_status_checks\":{\"strict\":false,\"contexts\":[\"local/analyze\",\"local/timing\",\"local/web\",\"ci/analyze\"]}" <<< "$1"' \
  _ "$show_out"
expect "80 P2: admins included, pull requests with 0 approvals, no force pushes or deletions" bash -c \
  'grep -qF "\"enforce_admins\":true,\"required_pull_request_reviews\":{\"required_approving_review_count\":0},\"restrictions\":null,\"allow_force_pushes\":false,\"allow_deletions\":false" <<< "$1"' \
  _ "$show_out"
expect "81 P1: --show names the difference (no protection yet)" grep -qF "develop: not protected" <<< "$show_out"
expect "82 P1: --show changes nothing" bash -c '! grep -q " -X " "$1"' _ "$FAKE_GH_CALLS"
(cd "$project" && bash scripts/github_protection.sh --apply > /dev/null 2>&1)
expect "83 P2: --apply PUTs the planned protection of both branches" bash -c \
  'grep -qF "\"strict\":true" "$1/input-PUT-repos_o_r_branches_develop_protection.json" &&
   grep -qF "\"strict\":false" "$1/input-PUT-repos_o_r_branches_main_protection.json"' _ "$fake_gh_dir"
printf 'true ci/analyze,ci/session-log,local/analyze,local/timing,local/web true true false false\n' \
  > "$fake_gh_dir/repos_o_r_branches_develop_protection.json"
printf 'false ci/analyze,local/analyze,local/timing,local/web true true false false\n' \
  > "$fake_gh_dir/repos_o_r_branches_main_protection.json"
(cd "$project" && bash scripts/github_protection.sh --check > /dev/null 2>&1)
expect "84 P3: --check exits 0 when GitHub has the planned protection" test $? -eq 0
printf 'true ci/analyze,local/analyze true true false false\n' > "$fake_gh_dir/repos_o_r_branches_develop_protection.json"
check_out="$(cd "$project" && bash scripts/github_protection.sh --check 2>&1)"
check_status=$?
expect "85 P3: --check exits 1 on a difference and names the missing contexts" bash -c \
  '[ "$1" -eq 1 ] && grep -qF "local/timing" <<< "$2"' _ "$check_status" "$check_out"
(cd "$project" && FAKE_GH_FAIL=1 bash scripts/github_protection.sh --check > /dev/null 2>&1)
expect "86 P3: --check exits 3 when GitHub cannot be reached" test $? -eq 3
unset FIN_CHART_CHECK_ITEMS

echo
echo "[check-report-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
