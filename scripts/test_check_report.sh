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

# fake ITEM EXIT [SECONDS]: a command that records ITEM and its arguments, waits and exits EXIT.
fake() {
  local file="$tmp_root/fake-$1.sh"
  cat > "$file" <<FAKE
#!/usr/bin/env bash
echo "$1 \$*" >> "$marks/calls"
sleep ${3:-0}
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
  "integration-script-tests|both|both|capture|integration-script-tests-latest.log|$(fake integration-script-tests 0 1)" \
  "git-hook-tests|both|both|capture|git-hooks-tests-latest.log|$(fake git-hook-tests 0 1)" \
  "check-report-tests|both|both|capture|check-report-tests-latest.log|$(fake check-report-tests 0 2)" \
  "added-checks-time|local|local|stream|added-checks-time-latest.log|builtin added-checks-time"
export FIN_CHART_CHECK_ITEMS="$list"
FIN_CHART_ADDED_CHECKS_BUDGET=1 FIN_CHART_CHECK_REPORT_BUDGET=1 run_check
expect "21 added-checks-time fails when the two script tests exceed its budget" contains "$out" "added-checks-time: FAILED"
expect "23 check-report-tests fails over its own budget in a full run" contains "$out" "check-report-tests: FAILED"
FIN_CHART_ADDED_CHECKS_BUDGET=3 FIN_CHART_CHECK_REPORT_BUDGET=20 run_check
expect "22 added-checks-time leaves check-report-tests out of its sum" bash -c 'grep -q "added-checks-time: passed" <<< "$1" && [ "$2" -eq 0 ]' _ "$out" "$status"
FIN_CHART_CHECK_REPORT_BUDGET=1 run_check --only check-report-tests
expect "24 --only check-report-tests applies no budget (a slower GitHub runner)" test "$status" -eq 0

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

echo
echo "[check-report-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
