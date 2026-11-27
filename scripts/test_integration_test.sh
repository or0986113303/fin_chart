#!/usr/bin/env bash
# Tests for scripts/integration_test.sh (contract in
# specs/014-integration-tests/contracts/integration-run.md), device run.
#
# Every case runs the real script, copied into a throwaway project, against fake
# tools: the fake flutter prints FAKE_FLUTTER_OUTPUT (a file), sleeps
# FAKE_FLUTTER_SLEEP seconds, may install or uninstall the fake app or change its
# data, and exits FAKE_FLUTTER_EXIT; the fake adb serves the fake app state in
# FAKE_STATE (installed marker, prefs file, granted marker); the fake emulator
# script answers --dry-run and --wait. Every fake appends its command line to
# FAKE_CALLS. No device, emulator or network is used.
#
# Usage: scripts/test_integration_test.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

fakes="$tmp_root/fakes"
mkdir -p "$fakes"

cat > "$fakes/flutter" <<'FAKE'
#!/usr/bin/env bash
echo "flutter $*" | tee -a "$FAKE_ALL_CALLS" >> "$FAKE_CALLS"
[ -n "${FAKE_FLUTTER_INSTALLS:-}" ] && touch "$FAKE_STATE/installed"
sleep "${FAKE_FLUTTER_SLEEP:-0}"
[ -n "${FAKE_FLUTTER_OUTPUT:-}" ] && cat "$FAKE_FLUTTER_OUTPUT"
[ -n "${FAKE_FLUTTER_UNINSTALLS:-}" ] && rm -f "$FAKE_STATE/installed"
[ -n "${FAKE_FLUTTER_OFFLINE:-}" ] && touch "$FAKE_STATE/offline"
[ -n "${FAKE_FLUTTER_LEAVES_TEST_KEY:-}" ] &&
  sed -i 's|</map>|    <string name="itest.setup.BTCUSDT">left</string>\n</map>|' "$FAKE_STATE/prefs.xml"
[ -n "${FAKE_FLUTTER_CHANGES_PREFS:-}" ] &&
  sed -i 's/name="flutter.watchlist">[^<]*/name="flutter.watchlist">changed/' "$FAKE_STATE/prefs.xml"
exit "${FAKE_FLUTTER_EXIT:-0}"
FAKE

cat > "$fakes/adb" <<'FAKE'
#!/usr/bin/env bash
echo "adb $*" | tee -a "$FAKE_ALL_CALLS" >> "$FAKE_CALLS"
if [ -e "$FAKE_STATE/offline" ]; then
  echo "error: device offline" >&2
  exit 1
fi
case "$*" in
  *"get-state") echo "device" ;;
  *"shell pm list packages com.example.fin_chart")
    [ -e "$FAKE_STATE/installed" ] && echo "package:com.example.fin_chart"
    ;;
  *"shell pm grant com.example.fin_chart android.permission.POST_NOTIFICATIONS")
    [ -e "$FAKE_STATE/installed" ] && touch "$FAKE_STATE/granted"
    ;;
  *"exec-out run-as com.example.fin_chart cat shared_prefs/FlutterSharedPreferences.xml")
    if [ -e "$FAKE_STATE/installed" ] && [ -e "$FAKE_STATE/prefs.xml" ]; then
      cat "$FAKE_STATE/prefs.xml"
    else
      echo "run-as: unknown package: com.example.fin_chart"
      exit 1
    fi
    ;;
esac
exit 0
FAKE

cat > "$fakes/emulator.sh" <<'FAKE'
#!/usr/bin/env bash
echo "emulator.sh $*" | tee -a "$FAKE_ALL_CALLS" >> "$FAKE_CALLS"
case "${1:-}" in
  --dry-run)
    if [ -n "${FAKE_EMU_MISSING:-}" ]; then
      echo "[emulator] missing: $FAKE_EMU_MISSING"
      exit 1
    fi
    echo "[emulator] would run: emulator -avd Pixel"
    ;;
  --wait)
    if [ -n "${FAKE_EMU_NO_BOOT:-}" ]; then
      echo "[emulator] the emulator did not boot within 1s; see .dev/logs/emulator-latest.log" >&2
      exit 1
    fi
    if [ -n "${FAKE_EMU_RUNNING:-}" ]; then
      echo "[emulator] already running: emulator-5554"
    else
      echo "[emulator] started in the background; output: .dev/logs/emulator-latest.log"
      echo "[emulator] ready: emulator-5554"
    fi
    ;;
esac
exit 0
FAKE
chmod +x "$fakes/flutter" "$fakes/adb" "$fakes/emulator.sh"

# Test outputs of the fake flutter.
pass_output="$tmp_root/pass.txt"
cat > "$pass_output" <<'OUT'
00:00 +0: loading /project/integration_test/device_test.dart
[n/a] device notifier-web: only on web
00:00 +0: app starts and shows the watchlist
00:01 +1: market candles
00:02 +2: (tearDownAll)
00:02 +2: All tests passed!
OUT
fail_output="$tmp_root/fail.txt"
cat > "$fail_output" <<'OUT'
00:00 +0: loading /project/integration_test/device_test.dart
[n/a] device notifier-web: only on web
00:00 +0: notifier-device (setUpAll)
00:00 +0: app starts and shows the watchlist
00:01 +1: market candles
00:01 +1 -1: market candles [E]
  Bad state: network: unreachable host
  integration_test/src/market_groups.dart 10:7  main.<fn>.<fn>

00:02 +1 -1: onchain catalog
══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══════════
The following TestFailure was thrown running a test:
Expected: contains 'btc'
  Actual: []
00:02 +1 -2: onchain catalog [E]
  Test failed. See exception logs above.
00:03 +1 -2: app the app shows a price
00:04 +1 -3: app the app shows a price - did not complete [E]
00:04 +1 -4: (tearDownAll) - did not complete [E]
00:05 +1 -4: Some tests failed.
OUT

prefs='<?xml version="1.0"?>
<map>
    <string name="flutter.watchlist">BTCUSDT</string>
    <string name="flutter.shownList">all</string>
</map>'

# new_project NAME: a throwaway project with the script, its environment file and the manifest.
new_project() {
  local dir="$tmp_root/$1"
  mkdir -p "$dir/scripts" "$dir/integration_test/src"
  cp "$here/integration_test.sh" "$dir/scripts/"
  cp "$root/integration_test/src/manifest.dart" "$dir/integration_test/src/"
  printf '%s' "$dir"
}

# new_state NAME [installed]: fake app state; "installed" also writes the owner's prefs.
new_state() {
  local dir="$tmp_root/state-$1"
  mkdir -p "$dir"
  if [ "${2:-}" = installed ]; then
    touch "$dir/installed"
    printf '%s\n' "$prefs" > "$dir/prefs.xml"
  fi
  printf '%s' "$dir"
}

# $run_in PROJECT STATE ARGS...: run the project's script with the fakes. A program, not a
# function, so `env VAR=... "$run_in" ...` can set the fakes' variables per case.
run_in="$fakes/run_in"
cat > "$run_in" <<FAKE
#!/usr/bin/env bash
project="\$1" state="\$2"
shift 2
exec env FIN_CHART_FLUTTER="$fakes/flutter" FIN_CHART_ADB="$fakes/adb" \\
  FIN_CHART_EMULATOR_SCRIPT="$fakes/emulator.sh" FAKE_STATE="\$state" \\
  FIN_CHART_GRANT_POLL_SECONDS=0.05 \\
  bash "\$project/scripts/integration_test.sh" "\$@"
FAKE
chmod +x "$run_in"

# run_case NAME EXPECTED_EXIT TEXT COMMAND...: run COMMAND, assert its exit code and,
# when TEXT is not empty, that its output contains TEXT.
run_case() {
  local name="$1" expected="$2" needle="$3" out status
  shift 3
  out="$("$@" 2>&1)"
  status=$?
  if [ "$status" -eq "$expected" ] && { [ -z "$needle" ] || grep -qF -- "$needle" <<< "$out"; }; then
    echo "PASS $name"
    passed=$((passed + 1))
  else
    echo "FAIL $name: exit $status, expected $expected${needle:+ with output containing '$needle'}"
    printf '%s\n' "$out" | head -n 30 | sed 's/^/    /'
    failed=$((failed + 1))
  fi
}

# check NAME COMMAND...: assert that COMMAND succeeds.
check() {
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

export FAKE_CALLS="$tmp_root/calls.txt" FAKE_ALL_CALLS="$tmp_root/all-calls.txt"
: > "$FAKE_CALLS"
: > "$FAKE_ALL_CALLS"
project="$(new_project project)"

# --- Arguments
run_case "1 an unknown option exits 2" 2 "Usage" "$run_in" "$project" "$(new_state a)" --bogus
run_case "2 --help prints the usage" 0 "Usage" "$run_in" "$project" "$(new_state b)" --help
run_case "3 --device-only and --web-only together exit 2" 2 "only one" \
  "$run_in" "$project" "$(new_state c)" --device-only --web-only
run_case "4 --list prints every group with its platforms" 0 "market device,web" \
  "$run_in" "$project" "$(new_state d)" --list
run_case "5 --list prints what a group covers" 0 "notifier-device device PluginAlertNotifier (Android)" \
  "$run_in" "$project" "$(new_state e)" --list

# --- Prerequisites
run_case "6 --check passes with every device part present" 0 "device prerequisites: ok" \
  "$run_in" "$project" "$(new_state f)" --check --device-only
out="$(env FIN_CHART_FLUTTER="$tmp_root/no-flutter" FIN_CHART_ADB="$tmp_root/no-adb" \
  FIN_CHART_EMULATOR_SCRIPT="$fakes/emulator.sh" FAKE_EMU_MISSING="system image" \
  FAKE_STATE="$(new_state g)" bash "$project/scripts/integration_test.sh" --check --device-only 2>&1)"
status=$?
check "7 every missing device part is listed at once with exit 3" bash -c \
  '[ "$1" -eq 3 ] && grep -qF "flutter" <<< "$2" && grep -qF "bootstrap.sh" <<< "$2" &&
   grep -qF "adb" <<< "$2" && grep -qF "missing: system image" <<< "$2"' _ "$status" "$out"
run_case "8 a run with missing parts stops before running anything" 3 "" \
  env FIN_CHART_FLUTTER="$tmp_root/no-flutter" FIN_CHART_ADB="$fakes/adb" \
  FIN_CHART_EMULATOR_SCRIPT="$fakes/emulator.sh" FAKE_STATE="$(new_state h)" \
  bash "$project/scripts/integration_test.sh" --device-only
check "9 nothing was run after the failed prerequisites" bash -c '! grep -q "^flutter test" "$1"' _ "$FAKE_CALLS"

# --- A passing run
: > "$FAKE_CALLS"
state="$(new_state pass installed)"
run_case "10 a passing run exits 0 with a summary per test" 0 "[pass] device app starts and shows the watchlist" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" "$run_in" "$project" "$state" --device-only
check "11 the summary has the second test" grep -qF "[pass] device market candles" \
  "$project/.dev/logs/integration-latest.log"
check "12 the n/a line is in the summary" grep -qF "[n/a] device notifier-web: only on web" \
  "$project/.dev/logs/integration-latest.log"
check "13 setUpAll / tearDownAll and the totals are not tests" bash -c \
  '! grep -qE "\[pass\] device (\(tearDownAll\)|All tests)" "$1"' _ "$project/.dev/logs/integration-latest.log"
check "14 flutter test ran the device entry with --no-uninstall" grep -qE \
  "^flutter test integration_test/device_test.dart -d emulator-5554 .*--no-uninstall" "$FAKE_CALLS"
check "15 the emulator script was asked to wait" grep -qF "emulator.sh --wait" "$FAKE_CALLS"
check "16 notifications were granted to the installed app" test -e "$state/granted"
check "17 the status file holds 0" grep -qx "0" "$project/.dev/logs/integration-latest.status"
check "18 a timestamped log copy is kept" bash -c 'ls "$1"/.dev/logs/integration-2*.log > /dev/null' _ "$project"
copies_project="$(new_project copies)"
for _ in 1 2; do
  env FAKE_FLUTTER_OUTPUT="$pass_output" "$run_in" "$copies_project" "$(new_state copies installed)" \
    --device-only > /dev/null 2>&1
done
check "18a two runs within one second keep two log copies" bash -c \
  '[ "$(ls "$1"/.dev/logs/integration-2*.log | wc -l)" -eq 2 ]' _ "$copies_project"

# --- The grant waits for the install
state="$(new_state late)"
run_case "19 an app installed by the run is granted" 0 "" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_INSTALLS=1 FAKE_FLUTTER_SLEEP=0.5 \
  "$run_in" "$project" "$state" --device-only
check "20 the grant reached the app installed during the run" test -e "$state/granted"

# --- A failing run
run_case "21 a failing run exits 1" 1 "[FAIL] device market candles: Bad state: network: unreachable host" \
  env FAKE_FLUTTER_OUTPUT="$fail_output" FAKE_FLUTTER_EXIT=1 \
  "$run_in" "$project" "$(new_state fail installed)" --device-only
check "22 a widget failure takes its reason from the exception above" grep -qF \
  "[FAIL] device onchain catalog: Expected: contains 'btc'" "$project/.dev/logs/integration-latest.log"
check "23 the passing test of the failing run is listed" grep -qF \
  "[pass] device app starts and shows the watchlist" "$project/.dev/logs/integration-latest.log"
check "23a group setUpAll / tearDownAll are not listed as tests" bash -c \
  '! grep -qF "(setUpAll)" <(grep "^\[pass\]" "$1")' _ "$project/.dev/logs/integration-latest.log"
# The log also holds the raw test output, so only its summary lines are compared.
check "23b a test that did not complete is one failure under its own name" bash -c \
  'summary="$(grep -E "^\[(pass|FAIL)\]" "$1")"
   grep -qx "\[FAIL\] device app the app shows a price: did not complete; see .dev/logs/integration-latest.log" <<< "$summary" &&
   ! grep -qF "[pass] device app the app shows a price" <<< "$summary" &&
   ! grep -qF "price - did not complete" <<< "$summary"' \
  _ "$project/.dev/logs/integration-latest.log"
check "23c a group tearDownAll that did not complete is reported" grep -qF \
  "[FAIL] device (tearDownAll): did not complete" "$project/.dev/logs/integration-latest.log"
run_case "24 a failed build without test lines is a failure" 1 "[FAIL] device build" \
  env FAKE_FLUTTER_EXIT=1 "$run_in" "$project" "$(new_state build installed)" --device-only

# --- Emulator
: > "$FAKE_CALLS"
run_case "25 a running emulator is reused" 0 "already running: emulator-5554" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_EMU_RUNNING=1 \
  "$run_in" "$project" "$(new_state reuse installed)" --device-only
run_case "26 an emulator that does not boot exits 4" 4 "did not boot" \
  env FAKE_EMU_NO_BOOT=1 "$run_in" "$project" "$(new_state noboot installed)" --device-only

# --- Owner-data guard (research D12)
run_case "27 unchanged owner data passes the guard" 0 "owner data: unchanged" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" "$run_in" "$project" "$(new_state guard-ok installed)" --device-only
run_case "28 changed owner data exits 7 with the restore command" 7 "integration-owner-prefs.xml" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_CHANGES_PREFS=1 \
  "$run_in" "$project" "$(new_state guard-changed installed)" --device-only
run_case "29 an uninstalled app exits 7" 7 "no longer installed" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_UNINSTALLS=1 \
  "$run_in" "$project" "$(new_state guard-gone installed)" --device-only
run_case "29a test keys left in the owner's file exit 7" 7 "itest.setup.BTCUSDT" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_LEAVES_TEST_KEY=1 \
  "$run_in" "$project" "$(new_state guard-left installed)" --device-only
run_case "30 no app before the run: nothing to guard" 0 "nothing to guard" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" "$run_in" "$project" "$(new_state guard-none)" --device-only
out="$(env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_OFFLINE=1 FIN_CHART_DEVICE_WAIT=1 \
  "$run_in" "$project" "$(new_state guard-offline installed)" --device-only 2>&1)"
status=$?
check "30a a device offline after the run exits 7 saying so, not that the app was removed" bash -c \
  '[ "$1" -eq 7 ] && grep -qF "device is offline" <<< "$2" && ! grep -qF "no longer installed" <<< "$2"' \
  _ "$status" "$out"

# --- Time budget (SC-001)
run_case "31 a run over its budget exits 6 although every test passed" 6 "[FAIL] budget:" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_SLEEP=2 FAKE_EMU_RUNNING=1 FIN_CHART_RUN_BUDGET=1 \
  "$run_in" "$project" "$(new_state slow installed)" --device-only
run_case "32 a run after a boot uses the cold budget" 0 "" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_FLUTTER_SLEEP=2 FIN_CHART_RUN_BUDGET=1 \
  FIN_CHART_COLD_BUDGET=60 "$run_in" "$project" "$(new_state cold installed)" --device-only

# --- One run at a time (research D13)
mkdir -p "$project/.dev"
exec 8> "$project/.dev/integration.lock"
flock 8
run_case "33 a held lock makes a second run fail with exit 5" 5 "another integration run" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FIN_CHART_LOCK_TIMEOUT=1 \
  "$run_in" "$project" "$(new_state locked installed)" --device-only
flock -u 8
exec 8>&-

# --- Nothing is installed (FR-003)
check "34 no fake was asked to install anything in any case" bash -c \
  '[ -s "$1" ] && ! grep -qwE "apt|apt-get|sudo|sdkmanager|avdmanager|curl|wget|pip" "$1"' _ "$FAKE_ALL_CALLS"

echo
echo "[integration-script-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
