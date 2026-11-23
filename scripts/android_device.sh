#!/usr/bin/env bash
# Prepares and checks a physical Android device for debugging from this shell (WSL or
# Linux): lists the devices adb sees, checks the device selected in VS Code before an
# F5 launch, pairs / connects a phone for wireless debugging, and attaches a USB device
# to WSL through usbipd. It installs nothing; blocking states are reported with fixes.
# Contract: specs/005-live-updates/contracts/android-device-script.md
#
# Usage: scripts/android_device.sh --list | --check [SELECTED_ID]
#                                  | pair HOST:PORT [CODE] | connect HOST:PORT | usb [BUSID]
#
# Overrides (mainly for scripts/test_android_device.sh):
#   FIN_CHART_LINUX_SDK  SDK with platform-tools/adb (default: ANDROID_HOME, ANDROID_SDK_ROOT, ~/Android/Sdk)
#   FIN_CHART_PLATFORM   wsl | linux (skips the detection, for `usb`)
#   FIN_CHART_USBIPD     usbipd executable (default: usbipd.exe on the PATH or in Program Files)
set -uo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
address_file="$project_dir/.dev/android-device-address"

usage() {
  cat <<'USAGE'
Usage: scripts/android_device.sh --list                 physical devices adb sees
       scripts/android_device.sh --check [SELECTED_ID]  is the selected device a ready phone? (VS Code F5)
       scripts/android_device.sh pair HOST:PORT [CODE]  wireless debugging: pair (Android 11+)
       scripts/android_device.sh connect HOST:PORT      wireless debugging: connect, remember the address
       scripts/android_device.sh usb [BUSID]            WSL: list USB devices, or attach BUSID (usbipd)
       scripts/android_device.sh --help
USAGE
}

bad_usage() {
  echo "[device] $1" >&2
  usage >&2
  exit 2
}

[ $# -ge 1 ] || bad_usage "A command is required."
command="$1"
shift
case "$command" in
  -h | --help) usage; exit 0 ;;
  --list | --check | pair | connect | usb) ;;
  *) bad_usage "Unknown command: $command" ;;
esac
case "$command" in
  pair | connect) [ $# -ge 1 ] && [ -n "$1" ] || bad_usage "$command needs HOST:PORT." ;;
esac

# is_wsl: whether this shell runs under WSL.
is_wsl() {
  case "${FIN_CHART_PLATFORM:-}" in
    wsl) return 0 ;;
    "") ;;
    *) return 1 ;;
  esac
  [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null
}

# --- usb: no adb needed
if [ "$command" = "usb" ]; then
  if ! is_wsl; then
    echo "[device] Not under WSL: Linux's adb uses USB devices directly; plug the phone in and allow USB debugging."
    exit 0
  fi
  usbipd="${FIN_CHART_USBIPD:-}"
  if [ -z "$usbipd" ]; then
    usbipd="$(command -v usbipd.exe 2>/dev/null || true)"
    [ -z "$usbipd" ] && usbipd="/mnt/c/Program Files/usbipd-win/usbipd.exe"
  fi
  bind_hint="once per device, in an administrator PowerShell: usbipd bind --busid"
  if [ ! -x "$usbipd" ]; then
    echo "[device] usbipd-win is not installed. In Windows run: winget install --exact dorssel.usbipd-win" >&2
    echo "[device] then reopen this shell and run: scripts/android_device.sh usb" >&2
    exit 1
  fi
  if [ $# -eq 0 ]; then
    "$usbipd" list
    echo "[device] Attach a device with: scripts/android_device.sh usb BUSID"
    echo "[device] (bind it first, $bind_hint BUSID)"
    exit 0
  fi
  if "$usbipd" attach --wsl --busid "$1"; then
    echo "[device] Attached $1 to WSL; check with: scripts/android_device.sh --list"
    exit 0
  fi
  echo "[device] Attaching $1 failed; bind it first, $bind_hint $1" >&2
  exit 1
fi

# --- adb
sdk=""
for candidate in "${FIN_CHART_LINUX_SDK:-}" "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" "$HOME/Android/Sdk"; do
  if [ -n "$candidate" ] && [ -d "$candidate" ]; then
    sdk="$candidate"
    break
  fi
done
adb="$sdk/platform-tools/adb"
if [ -z "$sdk" ] || [ ! -x "$adb" ]; then
  echo "[device] adb not found (${adb}); fix: sdkmanager \"platform-tools\"" >&2
  exit 1
fi

# physical_devices: "id<TAB>state" of every device that is not an emulator.
physical_devices() {
  "$adb" devices 2>/dev/null | tr -d '\r' |
    awk -F'\t' 'NR > 1 && NF >= 2 && $1 !~ /^emulator-/ {print $1 "\t" $2}'
}

# ready_devices: ids of the physical devices in state "device".
ready_devices() {
  physical_devices | awk -F'\t' '$2 == "device" {print $1}'
}

# state_fix STATE: what to do about a device in STATE.
state_fix() {
  case "$1" in
    unauthorized) echo "unlock the phone and allow USB debugging when it asks (also for wireless debugging)" ;;
    "no permissions"*) echo "sudo apt install android-sdk-platform-tools-common (udev rules for USB access), then reattach the device" ;;
    offline) echo "reconnect the device (unplug and plug in, or connect again)" ;;
    *) echo "reconnect the device" ;;
  esac
}

# how_to_connect: printed when no phone is connected.
how_to_connect() {
  cat >&2 <<'HOW'
[device] No phone is connected to this shell's adb. Connect one:
  Wireless (Android 11+, phone and PC on the same network):
    on the phone: Developer options > Wireless debugging > Pair device with pairing code
    scripts/android_device.sh pair IP:PAIRING_PORT CODE
    scripts/android_device.sh connect IP:PORT      (the port shown under Wireless debugging)
  USB:
    WSL: scripts/android_device.sh usb             (needs usbipd-win in Windows; attaches the phone to WSL)
    Linux: plug the phone in and allow USB debugging
HOW
}

# reconnect_remembered: when no phone is ready, connect the remembered wireless address once.
reconnect_remembered() {
  if [ -z "$(ready_devices)" ] && [ -s "$address_file" ]; then
    local address
    address="$(head -n 1 "$address_file")"
    echo "[device] Reconnecting $address ..."
    "$adb" connect "$address" > /dev/null 2>&1
  fi
}

case "$command" in
  --list)
    physical_devices
    exit 0
    ;;
  pair)
    if [ $# -ge 2 ]; then
      out="$("$adb" pair "$1" "$2" 2>&1)"
      echo "$out"
      grep -q "Successfully paired" <<< "$out"
      exit $?
    fi
    # Without a code adb asks for it interactively.
    "$adb" pair "$1"
    exit $?
    ;;
  connect)
    out="$("$adb" connect "$1" 2>&1)"
    echo "$out"
    if grep -q "connected to" <<< "$out" && ! grep -qiE "failed|cannot|unable" <<< "$out"; then
      mkdir -p "$(dirname "$address_file")"
      printf '%s\n' "$1" > "$address_file"
      exit 0
    fi
    exit 1
    ;;
esac

# --- --check
reconnect_remembered
if [ $# -eq 0 ]; then
  mapfile -t ready < <(ready_devices)
  if [ "${#ready[@]}" -eq 1 ]; then
    echo "[device] ready: ${ready[0]}"
    exit 0
  fi
  if [ "${#ready[@]}" -eq 0 ]; then
    how_to_connect
    exit 1
  fi
  echo "[device] Several phones are connected (${ready[*]}); select one in the VS Code status bar." >&2
  exit 1
fi

selected="$1"
if [[ "$selected" == emulator-* ]]; then
  echo "[device] The selected device is the emulator ($selected): use the launch configuration" >&2
  echo "         \"fin_chart: Android emulator (debug)\", or select the phone in the VS Code status bar." >&2
  exit 1
fi
state="$(physical_devices | awk -F'\t' -v id="$selected" '$1 == id {print $2; exit}')"
if [ "$state" = "device" ]; then
  echo "[device] ready: $selected"
  exit 0
fi
if [ -n "$state" ]; then
  echo "[device] $selected is $state; fix: $(state_fix "$state")" >&2
  exit 1
fi

echo "[device] The device selected in VS Code ('${selected:-none}') is not a connected Android phone." >&2
mapfile -t ready < <(ready_devices)
if [ "${#ready[@]}" -gt 0 ]; then
  echo "[device] Select one of these in the VS Code status bar (bottom right), then press F5 again: ${ready[*]}" >&2
else
  how_to_connect
  echo "[device] Then select the phone in the VS Code status bar (bottom right) and press F5 again." >&2
fi
exit 1
