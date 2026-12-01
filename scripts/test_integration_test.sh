#!/usr/bin/env bash
# Tests for scripts/integration_test.sh (contract in
# specs/014-integration-tests/contracts/integration-run.md), device and web runs, and
# for scripts/integration_chrome.sh.
#
# Every case runs the real script, copied into a throwaway project, against fake
# tools: the fake flutter prints FAKE_FLUTTER_OUTPUT (a file), sleeps
# FAKE_FLUTTER_SLEEP seconds, may install or uninstall the fake app or change its
# data, and exits FAKE_FLUTTER_EXIT; the fake adb serves the fake app state in
# FAKE_STATE (installed marker, prefs file, granted marker); the fake emulator
# script answers --dry-run and --wait. For the web run the fake flutter answers
# `drive` (FAKE_DRIVE_OUTPUT, FAKE_DRIVE_EXIT, FAKE_DRIVE_SLEEP) and starts "Chrome"
# through the --chrome-binary it is given; the fake chrome and chromedriver print
# versions (FAKE_CHROME_MAJOR, FAKE_DRIVER_MAJOR) and the fake chromedriver stays up
# until it is stopped (FAKE_DRIVER_NO_START: never says it started). Every fake
# appends its command line to FAKE_CALLS. No device, emulator, browser or network is used.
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
if [ "${1:-}" = drive ]; then
  # The web run: note whether the fake chromedriver is up, start "Chrome" through the
  # --chrome-binary the script passed (as chromedriver would), print the driver output.
  if [ -s "$FAKE_STATE/chromedriver.pid" ] && kill -0 "$(cat "$FAKE_STATE/chromedriver.pid")" 2>/dev/null; then
    echo "chromedriver alive during drive" >> "$FAKE_CALLS"
  fi
  for arg in "$@"; do
    case "$arg" in
      --chrome-binary=*)
        "${arg#--chrome-binary=}" --disable-notifications --headless "--window-name=a b" about:blank
        ;;
    esac
  done
  sleep "${FAKE_DRIVE_SLEEP:-0}"
  [ -n "${FAKE_DRIVE_OUTPUT:-}" ] && cat "$FAKE_DRIVE_OUTPUT"
  exit "${FAKE_DRIVE_EXIT:-0}"
fi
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
    if [ -n "${FAKE_EMU_SPAWNS:-}" ]; then
      # Like the real emulator: a process that outlives the script and keeps the open files
      # it was given (its output goes to a log, as scripts/emulator.sh does).
      sleep 30 > /dev/null 2>&1 &
      echo "$!" > "$FAKE_STATE/emulator-child.pid"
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
cat > "$fakes/chrome" <<'FAKE'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then
  echo "Google Chrome ${FAKE_CHROME_MAJOR:-158}.0.8127.88 "
  exit 0
fi
# One line per argument, so arguments with spaces stay recognisable.
{ echo "chrome started"; printf 'chrome arg: %s\n' "$@"; } | tee -a "$FAKE_ALL_CALLS" >> "$FAKE_CALLS"
exit 0
FAKE

cat > "$fakes/chromedriver" <<'FAKE'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then
  echo "ChromeDriver ${FAKE_DRIVER_MAJOR:-158}.0.8127.88 (0cefb18236a2-refs/branch-heads/8127_36@{#32})"
  exit 0
fi
echo "chromedriver $*" | tee -a "$FAKE_ALL_CALLS" >> "$FAKE_CALLS"
echo "$$" > "$FAKE_STATE/chromedriver.pid"
if [ -z "${FAKE_DRIVER_NO_START:-}" ]; then
  echo "ChromeDriver was started successfully on port ${1#--port=}."
fi
exec sleep 300
FAKE
chmod +x "$fakes/flutter" "$fakes/adb" "$fakes/emulator.sh" "$fakes/chrome" "$fakes/chromedriver"

# A policy directory with the notification policy, and one without it.
policy_dir="$tmp_root/policy"
mkdir -p "$policy_dir" "$tmp_root/no-policy"
echo '{"NotificationsAllowedForUrls": ["http://localhost:*"]}' > "$policy_dir/fin_chart_tests.json"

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

# Driver outputs of the fake `flutter drive` (summary lines from the report data, research D6).
web_pass_output="$tmp_root/web-pass.txt"
cat > "$web_pass_output" <<'OUT'
Launching integration_test/web_test.dart on Web Server in debug mode...
[pass] web market candles
[pass] web notifier-web permission is granted
[n/a] web notifier-device: only on device
All tests passed.
OUT
web_fail_output="$tmp_root/web-fail.txt"
cat > "$web_fail_output" <<'OUT'
Launching integration_test/web_test.dart on Web Server in debug mode...
[pass] web market candles
[FAIL] web market day opens skip an unknown symbol: Expected: {'BTCUSDT', 'ETHUSDT'}
[n/a] web notifier-device: only on device
Failure Details:
Failure in method: market day opens skip an unknown symbol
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
  cp "$here/integration_test.sh" "$here/integration_chrome.sh" "$dir/scripts/"
  chmod +x "$dir/scripts/integration_chrome.sh"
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
  FIN_CHART_CHROME="\${FIN_CHART_CHROME:-$fakes/chrome}" \\
  FIN_CHART_CHROMEDRIVER="\${FIN_CHART_CHROMEDRIVER:-$fakes/chromedriver}" \\
  FIN_CHART_CHROME_POLICY_DIR="\${FIN_CHART_CHROME_POLICY_DIR:-$policy_dir}" \\
  FIN_CHART_DRIVER_WAIT="\${FIN_CHART_DRIVER_WAIT:-5}" \\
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
# An emulator started by one run keeps running; it must not keep the lock (found by T033).
state="$(new_state spawn installed)"
env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_EMU_SPAWNS=1 \
  "$run_in" "$project" "$state" --device-only > /dev/null 2>&1
run_case "33a a process left running by the emulator start does not hold the lock" 0 "" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_EMU_RUNNING=1 FIN_CHART_LOCK_TIMEOUT=1 \
  "$run_in" "$project" "$(new_state after-spawn installed)" --device-only
check "33b the emulator's child really outlived the first run" bash -c \
  'pid="$(cat "$1/emulator-child.pid" 2>/dev/null)"; [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null' _ "$state"
kill "$(cat "$state/emulator-child.pid" 2>/dev/null)" 2>/dev/null

# --- Web prerequisites (T028)
run_case "35 --check --web-only passes with every web part present" 0 "web prerequisites: ok" \
  "$run_in" "$project" "$(new_state w1)" --check --web-only
out="$(env FIN_CHART_CHROME="$tmp_root/no-chrome" FIN_CHART_CHROMEDRIVER="$tmp_root/no-chromedriver" \
  FIN_CHART_CHROME_POLICY_DIR="$tmp_root/no-policy" "$run_in" "$project" "$(new_state w2)" --check --web-only 2>&1)"
status=$?
check "36 every missing web part is named at once with its fix and exit 3" bash -c \
  '[ "$1" -eq 3 ] && grep -qF "missing: Chrome" <<< "$2" && grep -qF "google-chrome-stable" <<< "$2" &&
   grep -qF "missing: chromedriver" <<< "$2" && grep -qF "chrome-for-testing" <<< "$2" &&
   grep -qF "missing: notification policy" <<< "$2" && grep -qF "sudo tee" <<< "$2" &&
   ! grep -qF "emulator" <<< "$2"' _ "$status" "$out"
run_case "37 a chromedriver of another major version is named with exit 3" 3 "major version 157" \
  env FAKE_DRIVER_MAJOR=157 "$run_in" "$project" "$(new_state w3)" --check --web-only
out="$(env FIN_CHART_CHROME="$tmp_root/no-chrome" FAKE_EMU_MISSING="system image" \
  "$run_in" "$project" "$(new_state w4)" --check 2>&1)"
status=$?
check "38 --check without a platform names missing device and web parts together" bash -c \
  '[ "$1" -eq 3 ] && grep -qF "missing: system image" <<< "$2" && grep -qF "missing: Chrome" <<< "$2"' \
  _ "$status" "$out"
run_case "38a --check --device-only does not ask for the web parts" 0 "device prerequisites: ok" \
  env FIN_CHART_CHROME="$tmp_root/no-chrome" "$run_in" "$project" "$(new_state w5)" --check --device-only

# --- A web run (T028, T029a)
: > "$FAKE_CALLS"
state="$(new_state web-pass)"
run_case "39 a passing web run exits 0 with the driver's summary lines" 0 "[pass] web market candles" \
  env FAKE_DRIVE_OUTPUT="$web_pass_output" "$run_in" "$project" "$state" --web-only
check "40 the web summary keeps the n/a line" grep -qxF "[n/a] web notifier-device: only on device" \
  "$project/.dev/logs/integration-latest.log"
check "41 --web-only runs neither the emulator nor flutter test" bash -c \
  '! grep -qE "^(emulator.sh --wait|flutter test)" "$1"' _ "$FAKE_CALLS"
check "42 flutter drive runs the web entry headless through the Chrome wrapper" grep -qE \
  "^flutter drive --driver=test_driver/integration_test.dart --target=integration_test/web_test.dart -d web-server --browser-name=chrome --headless --chrome-binary=$project/scripts/integration_chrome.sh --driver-port=[0-9]+$" \
  "$FAKE_CALLS"
check "43 chromedriver listens on the port given to flutter drive" bash -c \
  'port="$(grep -oE "^chromedriver --port=[0-9]+" "$1" | cut -d= -f2)"
   [ -n "$port" ] && grep -qE -- "--driver-port=$port$" "$1"' _ "$FAKE_CALLS"
check "44 chromedriver was running while flutter drive ran" grep -qF "chromedriver alive during drive" "$FAKE_CALLS"
check "45 chromedriver is stopped after the run" bash -c \
  'pid="$(cat "$1/chromedriver.pid" 2>/dev/null)"; [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null' _ "$state"
check "46 Chrome started through the wrapper without --disable-notifications" bash -c \
  'grep -qF "chrome started" "$1" && ! grep -qF "chrome arg: --disable-notifications" "$1"' _ "$FAKE_CALLS"
check "47 the wrapper passes every other argument unchanged" bash -c \
  'grep -qxF "chrome arg: --headless" "$1" && grep -qxF "chrome arg: --window-name=a b" "$1" &&
   grep -qxF "chrome arg: about:blank" "$1"' _ "$FAKE_CALLS"

state="$(new_state web-fail)"
run_case "48 a failing web run exits 1 with the failing test and its reason" 1 \
  "[FAIL] web market day opens skip an unknown symbol: Expected: {'BTCUSDT', 'ETHUSDT'}" \
  env FAKE_DRIVE_OUTPUT="$web_fail_output" FAKE_DRIVE_EXIT=1 "$run_in" "$project" "$state" --web-only
check "49 chromedriver is stopped also when flutter drive fails" bash -c \
  'pid="$(cat "$1/chromedriver.pid" 2>/dev/null)"; [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null' _ "$state"
run_case "50 flutter drive failing without summary lines is a web build failure" 1 "[FAIL] web build" \
  env FAKE_DRIVE_EXIT=1 "$run_in" "$project" "$(new_state web-build)" --web-only
run_case "51 a passing summary with a failing flutter drive is still a failure" 1 "[FAIL] web run" \
  env FAKE_DRIVE_OUTPUT="$web_pass_output" FAKE_DRIVE_EXIT=1 "$run_in" "$project" "$(new_state web-exit)" --web-only

# --- A service refusing the runner's region (020 research D7)
web_region_output="$tmp_root/web-region.txt"
cat > "$web_region_output" <<'OUT'
[pass] web market candles of BTCUSDT on all five intervals
[FAIL] web bybit spot catalog and prices within 5 s: MarketDataException: status 403: The Amazon CloudFront distribution is configured to block access from your country.
[FAIL] web coinbase spot candles: MarketDataException: status 451: Unavailable For Legal Reasons
[FAIL] web hyperliquid perpetual candles: MarketDataException: status 500: internal error
OUT
region_out="$(env FAKE_DRIVE_OUTPUT="$web_region_output" FAKE_DRIVE_EXIT=1 "$run_in" "$project" \
  "$(new_state web-region)" --web-only 2>&1)"
check "65 a web failure with HTTP 403 or 451 is marked as a regional refusal" bash -c \
  'grep -qF "[FAIL] web bybit spot catalog and prices within 5 s: regional refusal (HTTP 403): MarketDataException: status 403" <<< "$1" &&
   grep -qF "[FAIL] web coinbase spot candles: regional refusal (HTTP 451): " <<< "$1"' _ "$region_out"
check "66 other failures are not marked" bash -c \
  'grep -qF "[FAIL] web hyperliquid perpetual candles: MarketDataException: status 500" <<< "$1" &&
   ! grep -qF "hyperliquid perpetual candles: regional refusal" <<< "$1"' _ "$region_out"
: > "$FAKE_CALLS"
state="$(new_state web-nodriver)"
run_case "52 a chromedriver that never starts is a failure naming it" 1 "[FAIL] web chromedriver" \
  env FAKE_DRIVER_NO_START=1 FIN_CHART_DRIVER_WAIT=1 FAKE_DRIVE_OUTPUT="$web_pass_output" \
  "$run_in" "$project" "$state" --web-only
check "53 flutter drive is not run without a chromedriver, which is stopped" bash -c \
  '! grep -q "^flutter drive" "$1" && pid="$(cat "$2/chromedriver.pid" 2>/dev/null)" && [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null' \
  _ "$FAKE_CALLS" "$state"
run_case "54 a web run over its budget exits 6" 6 "[FAIL] budget:" \
  env FAKE_DRIVE_OUTPUT="$web_pass_output" FAKE_DRIVE_SLEEP=2 FIN_CHART_RUN_BUDGET=1 \
  "$run_in" "$project" "$(new_state web-slow)" --web-only

# --- Both platforms, and each platform alone
: > "$FAKE_CALLS"
run_case "55 a run without options runs the device run, then the web run" 0 "[pass] web market candles" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" FAKE_DRIVE_OUTPUT="$web_pass_output" \
  "$run_in" "$project" "$(new_state both installed)"
check "56 the device run comes before the web run" bash -c \
  'grep -nE "^flutter (test|drive)" "$1" | cut -d" " -f2 | tr "\n" " " | grep -qx "test drive "' _ "$FAKE_CALLS"
check "57 the full run lists device and web results" bash -c \
  'grep -qF "[pass] device market candles" "$1" && grep -qF "[pass] web market candles" "$1"' \
  _ "$project/.dev/logs/integration-latest.log"
: > "$FAKE_CALLS"
run_case "58 --device-only says the web run was not run and never starts it" 0 "web run: not run (--device-only)" \
  env FAKE_FLUTTER_OUTPUT="$pass_output" "$run_in" "$project" "$(new_state donly installed)" --device-only
check "59 --device-only reports no web result and starts no chromedriver" bash -c \
  '! grep -qE "^(flutter drive|chromedriver)" "$1" && ! grep -qE "^\[(pass|FAIL)\] web" "$2"' \
  _ "$FAKE_CALLS" "$project/.dev/logs/integration-latest.log"
run_case "60 --web-only says the device run was not run" 0 "device run: not run (--web-only)" \
  env FAKE_DRIVE_OUTPUT="$web_pass_output" "$run_in" "$project" "$(new_state wonly)" --web-only
run_case "61 a failing device run does not hide a passing web run" 1 "[pass] web market candles" \
  env FAKE_FLUTTER_OUTPUT="$fail_output" FAKE_FLUTTER_EXIT=1 FAKE_DRIVE_OUTPUT="$web_pass_output" \
  "$run_in" "$project" "$(new_state both-fail installed)"

# --- The Chrome wrapper on its own (T029a)
wrapper_calls="$tmp_root/wrapper-calls.txt"
: > "$wrapper_calls"
check "62 the wrapper runs FIN_CHART_CHROME without --disable-notifications" bash -c \
  'env FIN_CHART_CHROME="$1" FAKE_CALLS="$2" FAKE_ALL_CALLS=/dev/null \
     bash "$3" --disable-notifications --a "--b c" &&
   ! grep -qF -- "--disable-notifications" "$2" && grep -qxF "chrome arg: --a" "$2" && grep -qxF "chrome arg: --b c" "$2"' \
  _ "$fakes/chrome" "$wrapper_calls" "$here/integration_chrome.sh"
path_dir="$tmp_root/path-chrome"
mkdir -p "$path_dir"
cp "$fakes/chrome" "$path_dir/google-chrome"
: > "$wrapper_calls"
check "63 without FIN_CHART_CHROME the wrapper runs google-chrome from PATH" bash -c \
  'env -u FIN_CHART_CHROME PATH="$1:$PATH" FAKE_CALLS="$2" FAKE_ALL_CALLS=/dev/null bash "$3" --x &&
   grep -qxF "chrome arg: --x" "$2"' _ "$path_dir" "$wrapper_calls" "$here/integration_chrome.sh"
check "64 the wrapper is executable in git (chromedriver runs it directly)" bash -c \
  'cd "$1" && git ls-files -s scripts/integration_chrome.sh | grep -q "^100755"' _ "$root"

# --- Nothing is installed (FR-003)
check "34 no fake was asked to install anything in any case" bash -c \
  '[ -s "$1" ] && ! grep -qwE "apt|apt-get|sudo|sdkmanager|avdmanager|curl|wget|pip" "$1"' _ "$FAKE_ALL_CALLS"

echo
echo "[integration-script-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
