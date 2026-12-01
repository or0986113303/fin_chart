#!/usr/bin/env bash
# Runs the integration tests (contract: specs/014-integration-tests/contracts/integration-run.md).
#
# Device run: makes the Android emulator ready (scripts/emulator.sh --wait), saves the
# owner's app data, grants the notification permission once the app is installed,
# runs integration_test/device_test.dart with --no-uninstall, checks that the owner's
# data is unchanged, and prints one summary line per test.
# Web run: starts chromedriver on a free port (always stopped again), runs
# integration_test/web_test.dart with flutter drive in headless Chrome through
# scripts/integration_chrome.sh, and prints the summary lines the driver reports.
# Nothing is installed: missing parts are named with their fix.
#
# Usage: scripts/integration_test.sh [--device-only | --web-only] [--check] [--list] [-h | --help]
#
# Exit codes: 0 passed, 1 a test failed, 2 usage, 3 prerequisites missing, 4 the emulator
# did not boot, 5 another run held the lock too long, 6 over the time budget, 7 the
# owner's app data changed or the app was uninstalled.
#
# Environment (defaults in brackets):
#   FIN_CHART_FLUTTER, FIN_CHART_ADB      the tools [flutter, adb from scripts/_env.sh]
#   FIN_CHART_EMULATOR_SCRIPT             [scripts/emulator.sh]
#   FIN_CHART_CHROME                      Chrome [google-chrome]
#   FIN_CHART_CHROMEDRIVER                chromedriver [chromedriver]
#   FIN_CHART_CHROME_POLICY_DIR           [/etc/opt/chrome/policies/managed]
#   FIN_CHART_DRIVER_WAIT                 seconds for chromedriver to start [30]
#   FIN_CHART_LOCK_TIMEOUT                seconds to wait for another run [1200]
#   FIN_CHART_RUN_BUDGET                  seconds for a run with a running emulator [600]
#   FIN_CHART_COLD_BUDGET                 seconds for a run that booted the emulator [900]
#   FIN_CHART_GRANT_POLL_SECONDS          seconds between install polls [0.5]
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
project="$(cd "$here/.." && pwd)"
if [ -f "$here/_env.sh" ]; then
  # shellcheck source=/dev/null
  source "$here/_env.sh"
fi

flutter_bin="${FIN_CHART_FLUTTER:-flutter}"
adb_bin="${FIN_CHART_ADB:-adb}"
emulator_script="${FIN_CHART_EMULATOR_SCRIPT:-$here/emulator.sh}"
chrome_bin="${FIN_CHART_CHROME:-google-chrome}"
driver_bin="${FIN_CHART_CHROMEDRIVER:-chromedriver}"
policy_dir="${FIN_CHART_CHROME_POLICY_DIR:-/etc/opt/chrome/policies/managed}"
policy_file="$policy_dir/fin_chart_tests.json"
chrome_wrapper="$here/integration_chrome.sh"
package=com.example.fin_chart
prefs_path=shared_prefs/FlutterSharedPreferences.xml
log_dir="$project/.dev/logs"
lock_file="$project/.dev/integration.lock"
owner_copy="$project/.dev/integration-owner-prefs.xml"
manifest="$project/integration_test/src/manifest.dart"

usage() {
  cat <<'EOF'
Usage: scripts/integration_test.sh [--device-only | --web-only] [--check] [--list] [-h | --help]
  (no option)     prerequisites, emulator, device run, web run, summary
  --device-only   only the device run       --web-only   only the web run
  --check         prerequisites only        --list       the test groups
EOF
}

mode=run
platform=all
for arg in "$@"; do
  case "$arg" in
    --device-only | --web-only)
      if [ "$platform" != all ]; then
        echo "[integration] Give only one of --device-only and --web-only." >&2
        usage >&2
        exit 2
      fi
      platform="${arg#--}"
      platform="${platform%-only}"
      ;;
    --check) mode=check ;;
    --list) mode=list ;;
    -h | --help) usage; exit 0 ;;
    *) echo "[integration] Unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

# --list: "<group> <platforms> <covers>" for every group of the manifest.
if [ "$mode" = list ]; then
  awk '
    /IntegrationGroup\(/ && !/this\./ { entry = 1; field = 0; next }
    entry && NF {
      field++
      line = $0
      sub(/^[ \t]+/, "", line); sub(/,[ \t]*$/, "", line)
      if (field == 1) { gsub(/\047/, "", line); name = line }
      if (field == 2) { gsub(/[{} ]|TestPlatform\./, "", line); platforms = line }
      if (field == 3) {
        gsub(/^\[|\]$/, "", line); gsub(/\047/, "", line)
        print name " " platforms " " line
        entry = 0
      }
    }
  ' "$manifest"
  exit 0
fi

# runs PLATFORM: whether this invocation covers PLATFORM (device or web).
runs() { [ "$platform" = all ] || [ "$platform" = "$1" ]; }

# have TOOL: whether TOOL is an executable path or a command on PATH.
have() { [ -x "$1" ] || command -v "$1" > /dev/null 2>&1; }

# check_device: prints every missing device part with its fix; fails when one is missing.
check_device() {
  local missing=0 emulator_out
  if ! have "$flutter_bin"; then
    echo "[integration] missing: flutter ($flutter_bin); run bootstrap.sh or set FIN_CHART_FLUTTER"
    missing=1
  fi
  if ! have "$adb_bin"; then
    echo "[integration] missing: adb ($adb_bin); install the Android platform-tools as scripts/emulator.sh --dry-run prints, or set FIN_CHART_ADB"
    missing=1
  fi
  if ! emulator_out="$(bash "$emulator_script" --dry-run 2>&1)"; then
    echo "[integration] the emulator is not ready; scripts/emulator.sh reports:"
    printf '%s\n' "$emulator_out" | sed 's/^/  /'
    missing=1
  fi
  [ "$missing" -eq 0 ]
}

# major TOOL: the major version TOOL --version prints (Chrome and chromedriver alike).
major() { "$1" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1 | cut -d. -f1; }

# check_web: prints every missing web part with its fix (research D6); fails when one is missing.
check_web() {
  local missing=0 chrome_major driver_major
  if ! have "$chrome_bin"; then
    echo "[integration] missing: Chrome ($chrome_bin); install it with: wget https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb && sudo apt install ./google-chrome-stable_current_amd64.deb, or set FIN_CHART_CHROME"
    missing=1
  fi
  if ! have "$driver_bin"; then
    echo "[integration] missing: chromedriver ($driver_bin); download the linux64 chromedriver of your Chrome version from https://googlechromelabs.github.io/chrome-for-testing/ into ~/.local/bin, or set FIN_CHART_CHROMEDRIVER"
    missing=1
  fi
  if [ "$missing" -eq 0 ]; then
    chrome_major="$(major "$chrome_bin")"
    driver_major="$(major "$driver_bin")"
    if [ -z "$chrome_major" ] || [ "$chrome_major" != "$driver_major" ]; then
      echo "[integration] missing: chromedriver for Chrome major version ${chrome_major:-?} ($driver_bin is major version ${driver_major:-?}); download the matching build from https://googlechromelabs.github.io/chrome-for-testing/"
      missing=1
    fi
  fi
  if ! grep -qF 'NotificationsAllowedForUrls' "$policy_file" 2>/dev/null ||
    ! grep -qF 'http://localhost:*' "$policy_file" 2>/dev/null; then
    echo "[integration] missing: notification policy $policy_file (allows notifications for localhost only); create it with:"
    echo "  sudo mkdir -p $policy_dir && echo '{\"NotificationsAllowedForUrls\": [\"http://localhost:*\"]}' | sudo tee $policy_file"
    missing=1
  fi
  [ "$missing" -eq 0 ]
}

ready=1
if runs device; then
  if check_device; then
    [ "$mode" = check ] && echo "[integration] device prerequisites: ok"
  else
    ready=0
  fi
fi
if runs web; then
  if check_web; then
    [ "$mode" = check ] && echo "[integration] web prerequisites: ok"
  else
    ready=0
  fi
fi
if [ "$ready" -eq 0 ]; then
  echo "[integration] prerequisites: missing parts above; nothing was run." >&2
  exit 3
fi
[ "$mode" = check ] && exit 0

mkdir -p "$log_dir"
log="$log_dir/integration-latest.log"
: > "$log"
# say TEXT...: a line for both the terminal and the log.
say() { printf '%s\n' "$*" | tee -a "$log"; }
# finish CODE: writes the status file and a timestamped copy of the log, then exits.
finish() {
  echo "$1" > "$log_dir/integration-latest.status"
  # Nanoseconds too: two runs within one second keep two copies.
  cp "$log" "$log_dir/integration-$(date +%Y%m%d-%H%M%S-%N).log"
  say "[integration] log: .dev/logs/integration-latest.log (exit $1)"
  exit "$1"
}

# chromedriver of the web run; stopped on every way out (contract "Side effects").
driver_pid=""
stop_driver() {
  if [ -n "$driver_pid" ]; then
    kill "$driver_pid" 2> /dev/null
    wait "$driver_pid" 2> /dev/null
    driver_pid=""
  fi
}
trap stop_driver EXIT

# --- One run at a time (research D13)
exec 9> "$lock_file"
if ! flock -w "${FIN_CHART_LOCK_TIMEOUT:-1200}" 9; then
  say "[integration] another integration run held .dev/integration.lock for more than ${FIN_CHART_LOCK_TIMEOUT:-1200}s"
  finish 5
fi
start=$SECONDS
budget="${FIN_CHART_RUN_BUDGET:-600}"
result=0

# mark_regional: marks summary lines whose failure is HTTP 403 or 451 as a refusal by the
# service for the machine's region (GitHub runners are in another region than the owner,
# 020 research D7), so it is not read as a code failure. Reads and prints summary lines.
mark_regional() {
  sed -E 's/^(\[FAIL\] [a-z]+ [^:]+: )(.*status (403|451)\b)/\1regional refusal (HTTP \3): \2/'
}

# summarize PLATFORM FILE: "[pass] / [FAIL] PLATFORM <test>[: <reason>]" per test of FILE (the
# expanded reporter's output), then its "[n/a]" lines. A failure's reason is the first message
# line after its "[E]" line, or else the first expectation or error line before it.
summarize() {
  awk -v platform="$1" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function settle() {
      if (pending == "") return
      reason[pending] = after != "" ? after : (before != "" ? before : "see .dev/logs/integration-latest.log")
      pending = ""; after = ""
    }
    /^[0-9]+:[0-9]+ \+[0-9]+( -[0-9]+)?: / {
      settle()
      line = $0
      sub(/^[0-9]+:[0-9]+ \+[0-9]+( -[0-9]+)?: /, "", line)
      if (line ~ / \[E\]$/) {
        name = substr(line, 1, length(line) - 4)
        # A test cut short (for example the device went away) is reported under its own name.
        if (name ~ / - did not complete$/) {
          name = substr(name, 1, length(name) - length(" - did not complete"))
          reason[name] = "did not complete; see .dev/logs/integration-latest.log"
          failed[name] = 1
          if (!(name in seen)) { seen[name] = 1; order[++n] = name }
          next
        }
        failed[name] = 1; pending = name
        if (!(name in seen)) { seen[name] = 1; order[++n] = name }
        next
      }
      before = ""
      # Set-up and tear-down of a group are listed only when they fail.
      if (line ~ /^loading / || line ~ /\((setUpAll|tearDownAll)\)$/ ||
          line == "All tests passed!" || line == "Some tests failed.") next
      if (!(line in seen)) { seen[line] = 1; order[++n] = line }
      next
    }
    /^\[n\/a\] / { na[++m] = $0; next }
    {
      t = trim($0)
      if (pending != "") {
        if (after == "" && t != "" && t != "Test failed. See exception logs above.") after = t
      } else if (before == "" && t ~ /(Expected:|network:|Exception|Error|Bad state)/) {
        before = t
      }
    }
    END {
      settle()
      for (i = 1; i <= n; i++) {
        if (order[i] in failed) print "[FAIL] " platform " " order[i] ": " reason[order[i]]
        else print "[pass] " platform " " order[i]
      }
      for (j = 1; j <= m; j++) print na[j]
    }
  ' "$2"
}

# --- Device run
device_run() {
  local emulator_out device run_out flutter_status summary guard owner_before restore left run_done poller
  # 9>&-: an emulator it starts keeps running and must not inherit the lock (found by T033).
  if ! emulator_out="$(bash "$emulator_script" --wait 2>&1 9>&-)"; then
    say "$emulator_out"
    say "[FAIL] device emulator: the emulator did not boot; see .dev/logs/emulator-latest.log"
    finish 4
  fi
  say "$emulator_out"
  device="$(grep -oE '(ready|already running): [^ ]+' <<< "$emulator_out" | tail -n 1 | awk '{print $NF}')"
  if grep -qF "started in the background" <<< "$emulator_out"; then
    budget="${FIN_CHART_COLD_BUDGET:-900}"
  fi

  # installed: whether the app is installed on the device.
  installed() { "$adb_bin" -s "$device" shell pm list packages "$package" 2>/dev/null | grep -qF "package:$package"; }
  # owner_entries: the owner's entries (default prefix) of the app's preferences.
  owner_entries() {
    "$adb_bin" -s "$device" exec-out run-as "$package" cat "$prefs_path" 2>/dev/null | grep 'name="flutter\.'
  }

  # Owner-data guard, before (research D12)
  guard=0
  if installed; then
    guard=1
    "$adb_bin" -s "$device" exec-out run-as "$package" cat "$prefs_path" > "$owner_copy" 2>/dev/null
    owner_before="$(grep 'name="flutter\.' "$owner_copy")"
    say "[integration] owner data: saved to .dev/integration-owner-prefs.xml"
  else
    say "[integration] owner data: the app is not installed before the run, nothing to guard"
  fi

  # Grant the notification permission as soon as the app is installed (research D4)
  run_done="$project/.dev/integration-run.done"
  rm -f "$run_done"
  (
    while [ ! -e "$run_done" ]; do
      if installed; then
        "$adb_bin" -s "$device" shell pm grant "$package" android.permission.POST_NOTIFICATIONS > /dev/null 2>&1
        exit 0
      fi
      sleep "${FIN_CHART_GRANT_POLL_SECONDS:-0.5}"
    done
  ) 9>&- &
  poller=$!

  # Never without --no-uninstall: the default uninstall deletes the owner's data
  run_out="$project/.dev/integration-device-output.txt"
  (cd "$project" && "$flutter_bin" test integration_test/device_test.dart -d "$device" --no-uninstall \
    --reporter expanded) > "$run_out" 2>&1
  flutter_status=$?
  touch "$run_done"
  wait "$poller" 2> /dev/null
  cat "$run_out" >> "$log"

  say "[integration] device summary:"
  summary="$(summarize device "$run_out" | mark_regional)"
  [ -n "$summary" ] && say "$summary"
  if grep -q '^\[FAIL\]' <<< "$summary"; then
    result=1
  elif ! grep -q '^\[pass\]' <<< "$summary"; then
    say "[FAIL] device build: flutter test exited $flutter_status without running tests; see .dev/logs/integration-latest.log"
    result=1
  elif [ "$flutter_status" -ne 0 ]; then
    say "[FAIL] device run: flutter test exited $flutter_status; see .dev/logs/integration-latest.log"
    result=1
  fi

  # Owner-data guard, after
  restore="$adb_bin -s $device exec-in run-as $package sh -c 'cat > $prefs_path' < .dev/integration-owner-prefs.xml"
  # online: waits up to FIN_CHART_DEVICE_WAIT seconds [60] for the device to answer (an emulator can
  # drop off adb for a moment, for example while it restarts); fails when it never does.
  online() {
    local end=$((SECONDS + ${FIN_CHART_DEVICE_WAIT:-60}))
    while [ "$("$adb_bin" -s "$device" get-state 2>/dev/null)" != device ]; do
      [ "$SECONDS" -ge "$end" ] && return 1
      sleep 1
    done
  }
  if [ "$guard" -eq 1 ]; then
    if ! online; then
      say "[FAIL] owner data: could not be checked, the device is offline; when it is back, compare with"
      say "  $adb_bin -s $device exec-out run-as $package cat $prefs_path | diff - .dev/integration-owner-prefs.xml"
      result=7
    elif ! installed; then
      say "[FAIL] owner data: the app is no longer installed; reinstall it (F5 or flutter install), then restore with:"
      say "  $restore"
      result=7
    elif [ "$(owner_entries)" != "$owner_before" ]; then
      say "[FAIL] owner data: the owner's entries changed; restore with:"
      say "  $restore"
      result=7
    elif left="$("$adb_bin" -s "$device" exec-out run-as "$package" cat "$prefs_path" 2>/dev/null |
      grep -o 'name="itest\.[^"]*"')"; then
      # The tests clear their own keys (prefix itest.); leftovers would pile up in the owner's file.
      say "[FAIL] owner data: test keys were left in the owner's preferences: ${left//$'\n'/ }; restore with:"
      say "  $restore"
      result=7
    else
      say "[integration] owner data: unchanged"
    fi
  fi
}

# free_port: the first local port from 4444 on that nothing listens on.
free_port() {
  local port
  for port in $(seq 4444 4543); do
    if ! (exec 3<> "/dev/tcp/127.0.0.1/$port") 2> /dev/null; then
      echo "$port"
      return 0
    fi
  done
  return 1
}

# --- Web run (research D6)
web_run() {
  local port driver_log drive_out drive_status summary end web_result=0
  if ! port="$(free_port)"; then
    say "[FAIL] web chromedriver: no free port between 4444 and 4543"
    [ "$result" -eq 0 ] && result=1
    return
  fi
  driver_log="$log_dir/integration-chromedriver.log"
  # chromedriver runs the wrapper in place of Chrome; the wrapper runs this Chrome.
  # 9>&-: Chrome processes it starts must not keep the lock if one outlives the run.
  FIN_CHART_CHROME="$(command -v "$chrome_bin")" "$driver_bin" --port="$port" > "$driver_log" 2>&1 9>&- &
  driver_pid=$!
  end=$((SECONDS + ${FIN_CHART_DRIVER_WAIT:-30}))
  until grep -qF "started successfully" "$driver_log" 2> /dev/null; do
    if [ "$SECONDS" -ge "$end" ] || ! kill -0 "$driver_pid" 2> /dev/null; then
      say "[FAIL] web chromedriver: did not start within ${FIN_CHART_DRIVER_WAIT:-30} s; see .dev/logs/integration-chromedriver.log"
      stop_driver
      [ "$result" -eq 0 ] && result=1
      return
    fi
    sleep 0.2
  done

  drive_out="$project/.dev/integration-web-output.txt"
  (cd "$project" && "$flutter_bin" drive --driver=test_driver/integration_test.dart \
    --target=integration_test/web_test.dart -d web-server --browser-name=chrome --headless \
    --chrome-binary="$chrome_wrapper" --driver-port="$port") > "$drive_out" 2>&1
  drive_status=$?
  stop_driver
  cat "$drive_out" >> "$log"

  # The driver prints the entry's summary lines (integration_test/src/report.dart).
  say "[integration] web summary:"
  summary="$(grep -E '^\[(pass|FAIL)\] web |^\[n/a\] ' "$drive_out" | mark_regional)"
  [ -n "$summary" ] && say "$summary"
  if grep -q '^\[FAIL\]' <<< "$summary"; then
    web_result=1
  elif ! grep -q '^\[pass\]' <<< "$summary"; then
    say "[FAIL] web build: flutter drive exited $drive_status without results; see .dev/logs/integration-latest.log"
    web_result=1
  elif [ "$drive_status" -ne 0 ]; then
    say "[FAIL] web run: flutter drive exited $drive_status; see .dev/logs/integration-latest.log"
    web_result=1
  fi
  [ "$result" -eq 0 ] && result="$web_result"
}

if runs device; then
  device_run
else
  say "[integration] device run: not run (--web-only)"
fi
if runs web; then
  web_run
else
  say "[integration] web run: not run (--device-only)"
fi

# --- Time budget (SC-001)
elapsed=$((SECONDS - start))
say "[integration] time: ${elapsed} s of ${budget} s"
if [ "$elapsed" -gt "$budget" ]; then
  say "[FAIL] budget: ${elapsed} s > ${budget} s"
  [ "$result" -eq 0 ] && result=6
fi

finish "$result"
