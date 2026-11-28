#!/usr/bin/env bash
# Starts an Android emulator for this project that the project's Flutter can debug on:
# the Linux emulator of the Linux / WSL Android SDK (under WSL shown through WSLg).
# Under WSL, --windows starts the Windows SDK's emulator.exe instead, for viewing only
# (WSL's adb cannot reach it). --wait makes an emulator ready for VS Code (F5).
# It installs nothing; missing parts are reported with the command that fixes them.
# Contract: specs/005-live-updates/contracts/emulator-script.md
#
# Usage: scripts/emulator.sh [--list | --dry-run | --wait] [--windows] [AVD]
#
# Overrides (mainly for scripts/test_emulator.sh):
#   FIN_CHART_PLATFORM       wsl | linux | anything else (skips the detection)
#   FIN_CHART_LINUX_SDK      Linux SDK (default: ANDROID_HOME, ANDROID_SDK_ROOT, ~/Android/Sdk)
#   FIN_CHART_WINDOWS_SDK    Windows SDK as a Linux path (--windows)
#   FIN_CHART_KVM_DEVICE     KVM device to check (default: /dev/kvm)
#   FIN_CHART_LDD            ldd used for the system library check (default: ldd)
#   FIN_CHART_EMULATOR_ARGS  extra emulator options (default under WSL: -gpu host)
#   FIN_CHART_BOOT_TIMEOUT   seconds --wait waits for the boot (default: 300)
#   FIN_CHART_POLL_SECONDS   seconds between --wait polls (default: 2)
set -uo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  cat <<'USAGE'
Usage: scripts/emulator.sh [AVD]             start AVD (default: the first one) in the background
       scripts/emulator.sh --wait [AVD]      start it unless an emulator runs, wait until it has booted
       scripts/emulator.sh --list            list the AVDs
       scripts/emulator.sh --dry-run [AVD]   print the start command instead of running it
       scripts/emulator.sh --windows [...]   WSL only: the Windows emulator (viewing only, no --wait)
       scripts/emulator.sh --help
WSL and Linux use the Linux emulator of the Linux SDK, which flutter in this shell can debug on.
USAGE
}

mode=start
windows=""
avd=""
for arg in "$@"; do
  case "$arg" in
    --list) mode=list ;;
    --dry-run) mode=dry-run ;;
    --wait) mode=wait ;;
    --windows) windows=1 ;;
    -h | --help) usage; exit 0 ;;
    -*) echo "[emulator] Unknown option: $arg" >&2; usage >&2; exit 2 ;;
    *)
      if [ -n "$avd" ]; then
        echo "[emulator] Only one AVD can be given." >&2; usage >&2; exit 2
      fi
      avd="$arg"
      ;;
  esac
done

# detect_platform: wsl, linux, or the lower-case kernel name of anything else.
detect_platform() {
  if [ -n "${FIN_CHART_PLATFORM:-}" ]; then
    printf '%s' "$FIN_CHART_PLATFORM"
    return
  fi
  local kernel
  kernel="$(uname -s)"
  if [ "$kernel" = "Linux" ]; then
    if [ -n "${WSL_DISTRO_NAME:-}" ] ||
      grep -qi microsoft /proc/sys/kernel/osrelease 2>/dev/null; then
      printf 'wsl'
    else
      printf 'linux'
    fi
    return
  fi
  printf '%s' "$kernel" | tr '[:upper:]' '[:lower:]'
}

# windows_env NAME: the value of a Windows environment variable, empty when unset.
# PowerShell with UTF-8 output, because cmd.exe prints non-ASCII user names in the
# ANSI code page, which WSL cannot decode.
windows_env() {
  (cd /mnt/c 2>/dev/null
    powershell.exe -NoProfile -NonInteractive -Command \
      "[Console]::OutputEncoding = [Text.Encoding]::UTF8; [Environment]::GetEnvironmentVariable('$1')" \
      2>/dev/null) | tr -d '\r'
}

# windows_sdk_candidates: Linux paths of possible Windows SDKs, one per line.
windows_sdk_candidates() {
  if [ -n "${FIN_CHART_WINDOWS_SDK:-}" ]; then
    printf '%s\n' "$FIN_CHART_WINDOWS_SDK"
    return
  fi
  local name value
  for name in ANDROID_HOME ANDROID_SDK_ROOT; do
    value="$(windows_env "$name")"
    [ -n "$value" ] && wslpath -u "$value" 2>/dev/null
  done
  value="$(windows_env LOCALAPPDATA)"
  [ -n "$value" ] && wslpath -u "$value\\Android\\Sdk" 2>/dev/null
}

# linux_sdk_candidates: possible Linux SDKs, one per line.
linux_sdk_candidates() {
  if [ -n "${FIN_CHART_LINUX_SDK:-}" ]; then
    printf '%s\n' "$FIN_CHART_LINUX_SDK"
    return
  fi
  [ -n "${ANDROID_HOME:-}" ] && printf '%s\n' "$ANDROID_HOME"
  [ -n "${ANDROID_SDK_ROOT:-}" ] && printf '%s\n' "$ANDROID_SDK_ROOT"
  printf '%s\n' "$HOME/Android/Sdk"
}

# package_for LIB: the Debian / Ubuntu package that provides a system library.
package_for() {
  case "$1" in
    libpulse.so.0) echo libpulse0 ;;
    libxkbfile.so.1) echo libxkbfile1 ;;
    libnss3.so) echo libnss3 ;;
    libasound.so.2) echo libasound2t64 ;;
    libxcb-cursor.so.0) echo libxcb-cursor0 ;;
    *) echo "the package providing $1" ;;
  esac
}

platform="$(detect_platform)"
case "$platform" in
  wsl | linux) ;;
  *)
    echo "[emulator] Platform '$platform' is not supported: run this script in WSL or on Linux." >&2
    exit 2
    ;;
esac
if [ -n "$windows" ] && [ "$platform" != "wsl" ]; then
  echo "[emulator] --windows is only available under WSL." >&2
  exit 2
fi
if [ -n "$windows" ] && [ "$mode" = "wait" ]; then
  echo "[emulator] --windows cannot be combined with --wait: flutter in WSL cannot reach the Windows emulator." >&2
  exit 2
fi

if [ -n "$windows" ]; then
  mapfile -t candidates < <(windows_sdk_candidates)
  sdk_variable=FIN_CHART_WINDOWS_SDK
  emulator_name="emulator.exe"
  emulator_fix="install the Android Emulator in Android Studio (SDK Manager > SDK Tools)"
  avd_fix="create a device in Android Studio (Device Manager)"
  default_args=""
else
  mapfile -t candidates < <(linux_sdk_candidates)
  sdk_variable=FIN_CHART_LINUX_SDK
  emulator_name="emulator"
  emulator_fix='sdkmanager "emulator"'
  avd_fix='sdkmanager "system-images;android-36;google_apis;x86_64" && avdmanager create avd -n Pixel_API_36 -k "system-images;android-36;google_apis;x86_64" -d pixel_7'
  # WSLg offers no GPU the emulator can use directly; render in software.
  default_args=""
  # -gpu host (WSLg's llvmpipe): swiftshader_indirect crashed the API 36 emulator while
  # drawing charts (014 research.md D14).
  [ "$platform" = "wsl" ] && default_args="-gpu host"
fi
extra_args="${FIN_CHART_EMULATOR_ARGS-$default_args}"

problems=()
sdk=""
for candidate in "${candidates[@]}"; do
  if [ -n "$candidate" ] && [ -d "$candidate" ]; then
    sdk="$candidate"
    break
  fi
done
if [ -z "$sdk" ]; then
  problems+=("no Android SDK found (tried: ${candidates[*]:-none}); install the SDK or set $sdk_variable")
fi

emulator=""
avds=()
if [ -n "$sdk" ]; then
  emulator="$sdk/emulator/$emulator_name"
  if [ ! -x "$emulator" ]; then
    problems+=("emulator not found: $emulator; fix: $emulator_fix")
    emulator=""
  else
    # Device names only: drop carriage returns and any log lines of the emulator.
    mapfile -t avds < <("$emulator" -list-avds 2>/dev/null | tr -d '\r' |
      grep -E '^[A-Za-z0-9._-]+$')
    if [ "${#avds[@]}" -eq 0 ]; then
      problems+=("no emulator device (AVD) found; fix: $avd_fix")
    fi
  fi
fi

if [ -z "$windows" ]; then
  kvm="${FIN_CHART_KVM_DEVICE:-/dev/kvm}"
  kvm_fix='sudo usermod -aG kvm "$USER", then log in again'
  [ "$platform" = "wsl" ] && kvm_fix="$kvm_fix (WSL: run 'wsl --shutdown' in Windows, then reopen)"
  if [ ! -e "$kvm" ]; then
    problems+=("KVM device $kvm is missing (hardware acceleration); enable virtualization, then: $kvm_fix")
  elif [ ! -r "$kvm" ] || [ ! -w "$kvm" ]; then
    problems+=("KVM device $kvm is not readable and writable by $(id -un); fix: $kvm_fix")
  fi

  # System libraries the emulator needs but does not bundle (e.g. libpulse.so.0).
  qemu="$sdk/emulator/qemu/linux-x86_64/qemu-system-x86_64"
  if [ -n "$sdk" ] && [ -e "$qemu" ]; then
    missing_libs=()
    while read -r lib; do
      [ -z "$lib" ] && continue
      if [ -z "$(find "$sdk/emulator" -name "$lib" -print -quit 2>/dev/null)" ]; then
        missing_libs+=("$lib")
      fi
    done < <("${FIN_CHART_LDD:-ldd}" "$qemu" 2>/dev/null | awk '/=> not found/ {print $1}')
    if [ "${#missing_libs[@]}" -gt 0 ]; then
      packages=()
      for lib in "${missing_libs[@]}"; do packages+=("$(package_for "$lib")"); done
      problems+=("system libraries missing for the emulator: ${missing_libs[*]}; fix: sudo apt install ${packages[*]}")
    fi
  fi
fi

if [ "$mode" = "wait" ]; then
  adb="$sdk/platform-tools/adb"
  if [ -n "$sdk" ] && [ ! -x "$adb" ]; then
    problems+=("adb not found: $adb; fix: sdkmanager \"platform-tools\"")
  fi
fi

if [ "${#problems[@]}" -gt 0 ]; then
  echo "[emulator] platform: $platform; cannot start an emulator:" >&2
  for problem in "${problems[@]}"; do
    echo "  - $problem" >&2
  done
  if [ "$platform" = "wsl" ] && [ -z "$windows" ]; then
    echo "  (scripts/emulator.sh --windows starts the Windows emulator for viewing; flutter in WSL cannot debug on it)" >&2
  fi
  exit 1
fi

if [ "$mode" = "list" ]; then
  printf '%s\n' "${avds[@]}"
  exit 0
fi

if [ -z "$avd" ]; then
  avd="${avds[0]}"
elif ! printf '%s\n' "${avds[@]}" | grep -qxF -- "$avd"; then
  echo "[emulator] Unknown AVD '$avd'; available: ${avds[*]}" >&2
  exit 1
fi

# booted_emulator: the id of an emulator adb lists as booted, empty when none.
booted_emulator() {
  local id
  for id in $("$adb" devices 2>/dev/null | awk '$1 ~ /^emulator-[0-9]+$/ && $2 == "device" {print $1}'); do
    if [ "$("$adb" -s "$id" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ]; then
      printf '%s' "$id"
      return
    fi
  done
}

if [ "$mode" = "wait" ]; then
  running="$(booted_emulator)"
  if [ -n "$running" ]; then
    echo "[emulator] already running: $running"
    exit 0
  fi
fi

# shellcheck disable=SC2206 # extra options are word-split on purpose
command=("$emulator" -avd "$avd" $extra_args)
echo "[emulator] platform: $platform"
echo "[emulator] emulator: $emulator"
echo "[emulator] avd: $avd"
if [ -n "$windows" ]; then
  echo "[emulator] note: this is the Windows emulator; flutter devices in WSL does not list it (no adb link)."
fi

if [ "$mode" = "dry-run" ]; then
  echo "[emulator] would run: ${command[*]}"
  exit 0
fi

log_dir="$project_dir/.dev/logs"
mkdir -p "$log_dir"
log="$log_dir/emulator-latest.log"
# Detached, so the script returns and the emulator survives this shell.
setsid nohup "${command[@]}" > "$log" 2>&1 < /dev/null &
echo "[emulator] started in the background; output: .dev/logs/emulator-latest.log"

if [ "$mode" = "wait" ]; then
  timeout="${FIN_CHART_BOOT_TIMEOUT:-300}"
  poll="${FIN_CHART_POLL_SECONDS:-2}"
  echo "[emulator] waiting up to ${timeout}s for the boot..."
  start=$SECONDS
  while [ $((SECONDS - start)) -lt "$timeout" ]; do
    ready="$(booted_emulator)"
    if [ -n "$ready" ]; then
      echo "[emulator] ready: $ready"
      exit 0
    fi
    sleep "$poll"
  done
  echo "[emulator] the emulator did not boot within ${timeout}s; see .dev/logs/emulator-latest.log" >&2
  exit 1
fi
