#!/usr/bin/env bash
# Runs the integration tests (contract: specs/014-integration-tests/contracts/integration-run.md).
#
# Device run: makes the Android emulator ready (scripts/emulator.sh --wait), saves the
# owner's app data, grants the notification permission once the app is installed,
# runs integration_test/device_test.dart with --no-uninstall, checks that the owner's
# data is unchanged, and prints one summary line per test. Nothing is installed: missing
# parts are named with their fix.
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

if [ "$platform" = web ]; then
  echo "[integration] The web run is added by 014 tasks T028-T032; use --device-only for now." >&2
  exit 2
fi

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

if ! check_device; then
  echo "[integration] device prerequisites: missing parts above; nothing was run." >&2
  exit 3
fi
if [ "$mode" = check ]; then
  echo "[integration] device prerequisites: ok"
  exit 0
fi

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

# --- One run at a time (research D13)
exec 9> "$lock_file"
if ! flock -w "${FIN_CHART_LOCK_TIMEOUT:-1200}" 9; then
  say "[integration] another integration run held .dev/integration.lock for more than ${FIN_CHART_LOCK_TIMEOUT:-1200}s"
  finish 5
fi
start=$SECONDS

# --- Emulator
if ! emulator_out="$(bash "$emulator_script" --wait 2>&1)"; then
  say "$emulator_out"
  say "[FAIL] device emulator: the emulator did not boot; see .dev/logs/emulator-latest.log"
  finish 4
fi
say "$emulator_out"
device="$(grep -oE '(ready|already running): [^ ]+' <<< "$emulator_out" | tail -n 1 | awk '{print $NF}')"
budget="${FIN_CHART_RUN_BUDGET:-600}"
if grep -qF "started in the background" <<< "$emulator_out"; then
  budget="${FIN_CHART_COLD_BUDGET:-900}"
fi

# installed: whether the app is installed on the device.
installed() { "$adb_bin" -s "$device" shell pm list packages "$package" 2>/dev/null | grep -qF "package:$package"; }
# owner_entries: the owner's entries (default prefix) of the app's preferences.
owner_entries() {
  "$adb_bin" -s "$device" exec-out run-as "$package" cat "$prefs_path" 2>/dev/null | grep 'name="flutter\.'
}

# --- Owner-data guard, before (research D12)
guard=0
if installed; then
  guard=1
  "$adb_bin" -s "$device" exec-out run-as "$package" cat "$prefs_path" > "$owner_copy" 2>/dev/null
  owner_before="$(grep 'name="flutter\.' "$owner_copy")"
  say "[integration] owner data: saved to .dev/integration-owner-prefs.xml"
else
  say "[integration] owner data: the app is not installed before the run, nothing to guard"
fi

# --- Grant the notification permission as soon as the app is installed (research D4)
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
) &
poller=$!

# --- Device run (never without --no-uninstall: the default uninstall deletes the owner's data)
run_out="$project/.dev/integration-device-output.txt"
(cd "$project" && "$flutter_bin" test integration_test/device_test.dart -d "$device" --no-uninstall \
  --reporter expanded) > "$run_out" 2>&1
flutter_status=$?
touch "$run_done"
wait "$poller" 2> /dev/null
cat "$run_out" >> "$log"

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

say "[integration] summary:"
summary="$(summarize device "$run_out")"
[ -n "$summary" ] && say "$summary"
result=0
if grep -q '^\[FAIL\]' <<< "$summary"; then
  result=1
elif ! grep -q '^\[pass\]' <<< "$summary"; then
  say "[FAIL] device build: flutter test exited $flutter_status without running tests; see .dev/logs/integration-latest.log"
  result=1
elif [ "$flutter_status" -ne 0 ]; then
  say "[FAIL] device run: flutter test exited $flutter_status; see .dev/logs/integration-latest.log"
  result=1
fi

# --- Owner-data guard, after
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

say "[n/a] web run: added by 014 tasks T028-T032"

# --- Time budget (SC-001)
elapsed=$((SECONDS - start))
say "[integration] time: ${elapsed} s of ${budget} s"
if [ "$elapsed" -gt "$budget" ]; then
  say "[FAIL] budget: ${elapsed} s > ${budget} s"
  [ "$result" -eq 0 ] && result=6
fi

finish "$result"
