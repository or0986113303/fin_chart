#!/usr/bin/env bash
# Tests for scripts/android_device.sh (contract in
# specs/005-live-updates/contracts/android-device-script.md).
#
# Every case runs the real script from a throwaway project copy (so the remembered
# wireless address is written there) against a fake SDK: the fake adb lists the
# devices of FAKE_DEVICES ("id|state" words, "_" for spaces in the state) plus the
# addresses connected so far, and records connect / pair calls in FAKE_CALLS; the
# fake usbipd records its arguments. Nothing outside the temporary directory is touched.
#
# Usage: scripts/test_android_device.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

tmp_root="$(mktemp -d)"
trap 'rm -rf "$tmp_root"' EXIT
passed=0
failed=0

project="$tmp_root/project"
mkdir -p "$project/scripts"
cp "$here/android_device.sh" "$project/scripts/" 2>/dev/null
script="$project/scripts/android_device.sh"

sdk="$tmp_root/sdk"
mkdir -p "$sdk/platform-tools"
cat > "$sdk/platform-tools/adb" <<'FAKE'
#!/usr/bin/env bash
connected="${FAKE_STATE:?}/connected"
case "${1:-}" in
  devices)
    echo "List of devices attached"
    for entry in ${FAKE_DEVICES:-}; do
      printf '%s\t%s\n' "${entry%%|*}" "$(tr '_' ' ' <<< "${entry#*|}")"
    done
    [ -f "$connected" ] && while read -r address; do printf '%s\tdevice\n' "$address"; done < "$connected"
    ;;
  connect)
    echo "connect $2" >> "${FAKE_CALLS:?}"
    if [ -n "${FAKE_CONNECT_OK:-}" ]; then
      echo "$2" >> "$connected"
      echo "connected to $2"
    else
      echo "failed to connect to $2"
    fi
    ;;
  pair)
    echo "pair $*" >> "${FAKE_CALLS:?}"
    echo "Successfully paired to $2"
    ;;
esac
exit 0
FAKE
chmod +x "$sdk/platform-tools/adb"

usbipd="$tmp_root/usbipd.exe"
cat > "$usbipd" <<'FAKE'
#!/usr/bin/env bash
echo "usbipd $*" >> "${FAKE_CALLS:?}"
[ "${1:-}" = "list" ] && printf 'BUSID  VID:PID    DEVICE\n2-3    18d1:4ee7  Pixel 7\n'
exit "${FAKE_USBIPD_EXIT:-0}"
FAKE
chmod +x "$usbipd"

export FIN_CHART_LINUX_SDK="$sdk" FAKE_CALLS="$tmp_root/calls.txt"

# fresh: reset the fake device state and the calls; prints the state directory.
fresh() {
  local state="$tmp_root/state-$RANDOM$RANDOM"
  mkdir -p "$state"
  : > "$FAKE_CALLS"
  rm -f "$project/.dev/android-device-address"
  printf '%s' "$state"
}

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
    printf '%s\n' "$out" | head -n 20 | sed 's/^/    /'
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

phone="R5CT1234|device"
two="R5CT1234|device emulator-5554|device"

# --- --list
state="$(fresh)"
out="$(FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --list 2>&1)"
check "1 --list shows the phone" grep -qF "R5CT1234" <<< "$out"
check "2 --list hides the emulator" bash -c '! grep -qF "emulator-5554" <<< "$1"' _ "$out"

# --- --check with the VS Code selection
state="$(fresh)"
run_case "3 a selected ready phone passes" 0 "ready: R5CT1234" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check R5CT1234
run_case "4 a selected emulator fails and points to the emulator configuration" 1 \
  "Android emulator (debug)" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check emulator-5554
run_case "5 a selected web server fails and lists the phone" 1 "R5CT1234" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check web-server
run_case "6 the failure says to select the phone in the status bar" 1 "status bar" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check web-server
run_case "7 an empty selection fails" 1 "status bar" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check ""
run_case "8 an unauthorized phone names the prompt on the phone" 1 "allow USB debugging" \
  env FAKE_STATE="$state" FAKE_DEVICES="R5CT1234|unauthorized" bash "$script" --check R5CT1234
run_case "9 a phone without permissions names the udev fix" 1 "android-sdk-platform-tools-common" \
  env FAKE_STATE="$state" FAKE_DEVICES="R5CT1234|no_permissions_(user_in_plugdev_group)" \
  bash "$script" --check R5CT1234
run_case "10 without a selection one ready phone passes" 0 "ready: R5CT1234" \
  env FAKE_STATE="$state" FAKE_DEVICES="$two" bash "$script" --check
run_case "11 without a selection two phones fail" 1 "status bar" \
  env FAKE_STATE="$state" FAKE_DEVICES="$phone A1B2|device" bash "$script" --check

# --- no device: instructions, remembered address
state="$(fresh)"
run_case "12 no device prints the wireless instructions" 1 "android_device.sh pair" \
  env FAKE_STATE="$state" FAKE_DEVICES="" bash "$script" --check web-server
run_case "13 no device prints the USB instructions" 1 "android_device.sh usb" \
  env FAKE_STATE="$state" FAKE_DEVICES="" bash "$script" --check web-server
state="$(fresh)"
run_case "14 connect remembers the address" 0 "connected to 192.168.1.20:41234" \
  env FAKE_STATE="$state" FAKE_CONNECT_OK=1 bash "$script" connect 192.168.1.20:41234
check "15 the address is stored in .dev" \
  grep -qxF "192.168.1.20:41234" "$project/.dev/android-device-address"
rm -f "$state/connected"
: > "$FAKE_CALLS"
run_case "16 --check reconnects the remembered address" 0 "ready: 192.168.1.20:41234" \
  env FAKE_STATE="$state" FAKE_CONNECT_OK=1 FAKE_DEVICES="" \
  bash "$script" --check 192.168.1.20:41234
check "17 the reconnect called adb connect" grep -qxF "connect 192.168.1.20:41234" "$FAKE_CALLS"
state="$(fresh)"
run_case "18 a failed connect exits 1" 1 "failed to connect" \
  env FAKE_STATE="$state" bash "$script" connect 192.168.1.20:41234
check "19 a failed connect is not remembered" test ! -f "$project/.dev/android-device-address"
run_case "20 pair passes host and code to adb" 0 "Successfully paired" \
  env FAKE_STATE="$state" bash "$script" pair 192.168.1.20:37000 123456
check "21 the pair call had the code" grep -qxF "pair pair 192.168.1.20:37000 123456" "$FAKE_CALLS"

# --- usb
state="$(fresh)"
run_case "22 usb without usbipd prints the winget command" 1 "winget install --exact dorssel.usbipd-win" \
  env FAKE_STATE="$state" FIN_CHART_PLATFORM=wsl FIN_CHART_USBIPD="$tmp_root/none.exe" \
  bash "$script" usb
run_case "23 usb lists the devices and the bind hint" 0 "usbipd bind --busid" \
  env FAKE_STATE="$state" FIN_CHART_PLATFORM=wsl FIN_CHART_USBIPD="$usbipd" bash "$script" usb
run_case "24 usb BUSID attaches the device to WSL" 0 "" \
  env FAKE_STATE="$state" FIN_CHART_PLATFORM=wsl FIN_CHART_USBIPD="$usbipd" bash "$script" usb 2-3
check "25 the attach call used --wsl and the bus id" \
  grep -qxF "usbipd attach --wsl --busid 2-3" "$FAKE_CALLS"
run_case "26 a failed attach prints the bind hint" 1 "usbipd bind --busid 2-3" \
  env FAKE_STATE="$state" FIN_CHART_PLATFORM=wsl FIN_CHART_USBIPD="$usbipd" FAKE_USBIPD_EXIT=1 \
  bash "$script" usb 2-3
run_case "27 usb outside WSL is not needed" 0 "directly" \
  env FAKE_STATE="$state" FIN_CHART_PLATFORM=linux bash "$script" usb

# --- arguments
run_case "28 an unknown command exits 2" 2 "Usage" env FAKE_STATE="$state" bash "$script" bogus
run_case "29 connect without an address exits 2" 2 "Usage" env FAKE_STATE="$state" bash "$script" connect
run_case "30 --help prints the usage" 0 "Usage" bash "$script" --help

echo
echo "[android-device-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
