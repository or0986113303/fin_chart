#!/usr/bin/env bash
# Tests for scripts/emulator.sh (contract in
# specs/005-live-updates/contracts/emulator-script.md).
#
# Every case runs the real script against throwaway SDKs under a temporary directory:
# the fake emulator programs print the devices of FAKE_AVDS for -list-avds, record
# every other call in FAKE_CALLS and mark the device as booted in FAKE_STATE (unless
# FAKE_NO_BOOT is set); the fake adb reports an emulator-5554 device once it is
# booted; the fake ldd prints FAKE_LDD. No real emulator is started and nothing
# outside the temporary directory is touched.
#
# Usage: scripts/test_emulator.sh
set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/emulator.sh"

tmp_root="$(mktemp -d)"
trap 'chmod -R u+rwx "$tmp_root" 2>/dev/null; rm -rf "$tmp_root"' EXIT
passed=0
failed=0

# fake_emulator PATH: write a fake emulator program at PATH.
fake_emulator() {
  mkdir -p "$(dirname "$1")"
  cat > "$1" <<'FAKE'
#!/usr/bin/env bash
if [ "${1:-}" = "-list-avds" ]; then
  for avd in ${FAKE_AVDS:-}; do echo "$avd"; done
  exit 0
fi
echo "started $*" >> "${FAKE_CALLS:-/dev/null}"
if [ -z "${FAKE_NO_BOOT:-}" ] && [ -n "${FAKE_STATE:-}" ]; then
  touch "$FAKE_STATE/booted"
fi
FAKE
  chmod +x "$1"
}

# fake_adb PATH: write a fake adb that reports emulator-5554 once FAKE_STATE/booted exists.
fake_adb() {
  mkdir -p "$(dirname "$1")"
  cat > "$1" <<'FAKE'
#!/usr/bin/env bash
booted=""
[ -n "${FAKE_STATE:-}" ] && [ -e "$FAKE_STATE/booted" ] && booted=1
case "$*" in
  devices)
    echo "List of devices attached"
    [ -n "$booted" ] && printf 'emulator-5554\tdevice\n'
    ;;
  "-s emulator-5554 shell getprop sys.boot_completed")
    [ -n "$booted" ] && echo 1
    ;;
esac
exit 0
FAKE
  chmod +x "$1"
}

# new_sdk NAME KIND: create an SDK directory; KIND is "windows" (emulator/emulator.exe),
# "linux" (emulator/emulator and platform-tools/adb), "linux-no-adb" or "empty".
new_sdk() {
  local dir="$tmp_root/$1"
  mkdir -p "$dir/platform-tools"
  case "$2" in
    windows) fake_emulator "$dir/emulator/emulator.exe" ;;
    linux) fake_emulator "$dir/emulator/emulator"; fake_adb "$dir/platform-tools/adb" ;;
    linux-no-adb) fake_emulator "$dir/emulator/emulator" ;;
  esac
  printf '%s' "$dir"
}

# new_kvm NAME MODE: create a fake KVM device file with MODE (e.g. 600 or 000).
new_kvm() {
  local file="$tmp_root/$1"
  : > "$file"
  chmod "$2" "$file"
  printf '%s' "$file"
}

# new_state NAME: an empty directory for the fake device state.
new_state() {
  mkdir -p "$tmp_root/$1"
  printf '%s' "$tmp_root/$1"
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

win_sdk="$(new_sdk win windows)"
linux_sdk="$(new_sdk linux linux)"
kvm="$(new_kvm kvm-ok 600)"
fake_ldd="$tmp_root/fake-ldd"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "${FAKE_LDD:-}"\n' > "$fake_ldd"
chmod +x "$fake_ldd"
export FAKE_AVDS="Pixel_A Pixel_B" FIN_CHART_LDD="$fake_ldd" FIN_CHART_POLL_SECONDS=0.1

# env_for PLATFORM: the variables of a working setup on PLATFORM.
on() {
  local platform="$1"
  shift
  env FIN_CHART_PLATFORM="$platform" FIN_CHART_LINUX_SDK="$linux_sdk" FIN_CHART_KVM_DEVICE="$kvm" \
    FIN_CHART_WINDOWS_SDK="$win_sdk" "$@"
}

# --- WSL: the Linux emulator by default, the Windows one with --windows
run_case "1 WSL dry run starts the Linux emulator with the first device" 0 \
  "$linux_sdk/emulator/emulator -avd Pixel_A" on wsl bash "$script" --dry-run
run_case "2 WSL adds the WSLg GPU option" 0 "-gpu swiftshader_indirect" \
  on wsl bash "$script" --dry-run
run_case "3 WSL dry run names the platform" 0 "platform: wsl" on wsl bash "$script" --dry-run
run_case "4 a named device is used" 0 "-avd Pixel_B" on wsl bash "$script" --dry-run Pixel_B
run_case "5 an unknown device fails and lists the devices" 1 "Pixel_A Pixel_B" \
  on wsl bash "$script" --dry-run Nope
run_case "6 --list lists the devices" 0 "Pixel_B" on wsl bash "$script" --list
run_case "7 WSL checks KVM access too" 1 "usermod -aG kvm" \
  on wsl env FIN_CHART_KVM_DEVICE="$(new_kvm kvm-denied-wsl 000)" bash "$script" --dry-run
run_case "8 the WSL report mentions --windows" 1 "--windows" \
  on wsl env FIN_CHART_KVM_DEVICE="$tmp_root/no-kvm" bash "$script" --dry-run
run_case "9 --windows starts the Windows emulator" 0 "$win_sdk/emulator/emulator.exe -avd Pixel_A" \
  on wsl bash "$script" --windows --dry-run
out="$(on wsl bash "$script" --windows --dry-run 2>&1)"
check "10 --windows adds no WSLg GPU option" bash -c '! grep -qF -- "-gpu" <<< "$1"' _ "$out"
run_case "11 --windows says flutter in WSL does not see the emulator" 0 "flutter devices" \
  on wsl bash "$script" --windows --dry-run
run_case "12 --windows without devices fails with the Device Manager hint" 1 "Device Manager" \
  on wsl env FAKE_AVDS="" bash "$script" --windows --dry-run
run_case "13 --windows with a missing SDK names the path" 1 "$tmp_root/missing" \
  on wsl env FIN_CHART_WINDOWS_SDK="$tmp_root/missing" bash "$script" --windows --dry-run
run_case "14 --windows cannot be combined with --wait" 2 "--wait" \
  on wsl bash "$script" --windows --wait

# --- Linux
run_case "15 Linux dry run starts the Linux emulator without the WSLg option" 0 \
  "would run: $linux_sdk/emulator/emulator -avd Pixel_A" on linux bash "$script" --dry-run
run_case "16 --windows on Linux exits 2" 2 "--windows" on linux bash "$script" --windows --list
run_case "17 Linux without the emulator package prints the sdkmanager fix" 1 'sdkmanager "emulator"' \
  on linux env FIN_CHART_LINUX_SDK="$(new_sdk linux-empty empty)" bash "$script" --dry-run
run_case "18 Linux without devices prints the avdmanager fix" 1 "avdmanager create avd" \
  on linux env FAKE_AVDS="" bash "$script" --dry-run
run_case "19 Linux without KVM access prints the kvm group fix" 1 "usermod -aG kvm" \
  on linux env FIN_CHART_KVM_DEVICE="$(new_kvm kvm-denied 000)" bash "$script" --dry-run
run_case "20 Linux with a missing KVM device names it" 1 "$tmp_root/no-kvm" \
  on linux env FIN_CHART_KVM_DEVICE="$tmp_root/no-kvm" bash "$script" --dry-run
out="$(on linux env FAKE_AVDS="" FIN_CHART_LINUX_SDK="$(new_sdk linux-none empty)" \
  FIN_CHART_KVM_DEVICE="$tmp_root/no-kvm" bash "$script" --dry-run 2>&1)"
check "21 every missing part is listed at once" \
  bash -c 'grep -qF "sdkmanager \"emulator\"" <<< "$1" && grep -qF "usermod -aG kvm" <<< "$1"' _ "$out"
libs_sdk="$(new_sdk linux-libs linux)"
mkdir -p "$libs_sdk/emulator/qemu/linux-x86_64" "$libs_sdk/emulator/lib64"
: > "$libs_sdk/emulator/qemu/linux-x86_64/qemu-system-x86_64"
: > "$libs_sdk/emulator/lib64/libbundled.so"
run_case "22 a missing system library is reported with its package" 1 "sudo apt install libpulse0" \
  on linux env FIN_CHART_LINUX_SDK="$libs_sdk" \
  FAKE_LDD=$'\tlibpulse.so.0 => not found\n\tlibbundled.so => not found' bash "$script" --dry-run
out="$(on linux env FIN_CHART_LINUX_SDK="$libs_sdk" \
  FAKE_LDD=$'\tlibbundled.so => not found' bash "$script" --dry-run 2>&1)"
check "23 libraries bundled with the emulator are not reported" \
  bash -c 'grep -qF "would run:" <<< "$1"' _ "$out"

# --- Other platforms and arguments
run_case "24 an unsupported platform exits 2" 2 "not supported" \
  env FIN_CHART_PLATFORM=darwin bash "$script" --dry-run
run_case "25 an unknown option exits 2" 2 "Usage" on wsl bash "$script" --bogus
run_case "26 --help prints the usage" 0 "Usage" bash "$script" --help

# --- Real starts, in a temporary project copy so the log stays there
project="$tmp_root/project"
mkdir -p "$project/scripts"
cp "$script" "$project/scripts/"
export FAKE_CALLS="$tmp_root/calls.txt"
state="$(new_state state-start)"
run_case "27 a real start returns and names the log" 0 ".dev/logs/emulator-latest.log" \
  on wsl env FAKE_STATE="$state" FAKE_NO_BOOT=1 bash "$project/scripts/emulator.sh" Pixel_B
for _ in 1 2 3 4 5 6 7 8 9 10; do
  [ -s "$FAKE_CALLS" ] && break
  sleep 0.2
done
check "28 the detached emulator was started with the device" \
  grep -qF "started -avd Pixel_B -gpu swiftshader_indirect" "$FAKE_CALLS"
check "29 the emulator log is in the project's .dev/logs" \
  test -f "$project/.dev/logs/emulator-latest.log"

# --- --wait (VS Code preLaunchTask)
: > "$FAKE_CALLS"
state="$(new_state state-wait)"
run_case "30 --wait starts the emulator and returns once it has booted" 0 "ready: emulator-5554" \
  on wsl env FAKE_STATE="$state" bash "$project/scripts/emulator.sh" --wait
check "31 --wait started the first device" grep -qF "started -avd Pixel_A" "$FAKE_CALLS"
: > "$FAKE_CALLS"
run_case "32 --wait with a booted emulator starts nothing" 0 "already running: emulator-5554" \
  on wsl env FAKE_STATE="$state" bash "$project/scripts/emulator.sh" --wait
check "33 no second emulator was started" test ! -s "$FAKE_CALLS"
run_case "34 --wait times out when the device never boots" 1 "did not boot" \
  on wsl env FAKE_STATE="$(new_state state-timeout)" FAKE_NO_BOOT=1 FIN_CHART_BOOT_TIMEOUT=1 \
  bash "$project/scripts/emulator.sh" --wait
run_case "35 --wait without adb prints the platform-tools fix" 1 'sdkmanager "platform-tools"' \
  on wsl env FIN_CHART_LINUX_SDK="$(new_sdk linux-no-adb linux-no-adb)" \
  bash "$project/scripts/emulator.sh" --wait

echo
echo "[emulator-tests] $passed passed, $failed failed"
[ "$failed" -eq 0 ]
