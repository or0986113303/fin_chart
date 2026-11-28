# Contract: Android Emulator Script (US5)

**Feature**: [../spec.md](../spec.md) User Story 5 | **Tests**: `scripts/test_emulator.sh`

A development tool, not part of the app: `scripts/emulator.sh` starts an Android emulator for this
project from a WSL or Linux shell, and with `--wait` prepares it for debugging from VS Code (F5).

Revised on 2026-11-23 (owner decision B): F5 in VS Code under WSL launched the web app because WSL's
`adb` cannot reach the Windows emulator (it listens on Windows' `127.0.0.1` only and WSL uses NAT
networking). Under WSL the script therefore starts the **Linux** emulator of the WSL Android SDK, shown
through WSLg, which WSL's `adb` and `flutter` see directly; the Windows emulator stays available with
`--windows` for viewing only. The script still installs nothing.

## Usage

```text
scripts/emulator.sh [AVD]             start AVD (default: the first AVD listed) in the background
scripts/emulator.sh --wait [AVD]      start it unless an emulator is already running, then wait until
                                      WSL's / Linux's adb sees it booted (VS Code preLaunchTask)
scripts/emulator.sh --list            list the AVDs
scripts/emulator.sh --dry-run [AVD]   print the start command instead of running it
scripts/emulator.sh --windows [...]   WSL only: use the Windows SDK's emulator.exe (not debuggable
                                      from WSL; cannot be combined with --wait)
scripts/emulator.sh --help
```

## Platform detection

| Condition (checked in this order) | Platform |
| --- | --- |
| `FIN_CHART_PLATFORM` is set (`wsl`, `linux`, anything else) | that value |
| `uname -s` is `Linux` and `WSL_DISTRO_NAME` is set or `/proc/sys/kernel/osrelease` contains `microsoft` (any case) | `wsl` |
| `uname -s` is `Linux` | `linux` |
| anything else (macOS, Git Bash, ...) | unsupported: message, exit 2 |

| Platform | Emulator used |
| --- | --- |
| `linux`, `wsl` | Linux SDK `emulator/emulator`, adb `platform-tools/adb` |
| `wsl` with `--windows` | Windows SDK `emulator/emulator.exe` |
| `linux` with `--windows` | error, exit 2 |

Linux SDK: `FIN_CHART_LINUX_SDK`, then `ANDROID_HOME`, `ANDROID_SDK_ROOT`, then `~/Android/Sdk`.
Hardware acceleration device: `FIN_CHART_KVM_DEVICE` (tests), default `/dev/kvm`.

Windows SDK (`--windows`), first match wins: `FIN_CHART_WINDOWS_SDK` (a Linux path), then the Windows
environment variables `ANDROID_HOME`, `ANDROID_SDK_ROOT`, then `%LOCALAPPDATA%\Android\Sdk`, read
through `powershell.exe` with UTF-8 output (user names with non-ASCII characters) and converted with
`wslpath -u`.

## Checks before starting (exit 1 when any fails; every failing item is listed at once)

| Missing | Message names | Fix printed |
| --- | --- | --- |
| no SDK directory found | the paths tried | install the SDK or set the variable |
| emulator binary | its path | `sdkmanager "emulator"` (Linux SDK) / Android Studio SDK Manager (`--windows`) |
| no AVD (`-list-avds` prints none) | — | `sdkmanager "system-images;android-36;google_apis;x86_64"` and `avdmanager create avd -n Pixel_API_36 -k "system-images;android-36;google_apis;x86_64" -d pixel_7` / Android Studio Device Manager (`--windows`) |
| the requested AVD is not listed | the AVD and the available ones | — |
| Linux SDK: KVM device missing or not readable and writable | the device path | `sudo usermod -aG kvm "$USER"`, then log in again (WSL: `wsl --shutdown` from Windows) |
| `--wait`: adb binary | its path | `sdkmanager "platform-tools"` |

Under `wsl`, when the Linux emulator cannot start, the report adds that `--windows` starts the Windows
emulator for viewing only.

## Starting

- The emulator runs detached (`setsid nohup`), so the script returns and the emulator survives the
  shell; its output goes to `.dev/logs/emulator-latest.log`. Extra emulator options: `FIN_CHART_EMULATOR_ARGS`
  (word-split), default under `wsl` without `--windows`: `-gpu host` (WSLg; changed from `-gpu swiftshader_indirect`
  by 014 research.md D14, whose render thread crashed the API 36 emulator while drawing charts).
- The script prints the platform, the emulator path, the AVD and the log path; with `--windows` it adds
  that `flutter devices` in WSL does not list that emulator.

## Waiting (`--wait`)

- When `adb devices` already lists an `emulator-NNNN` device in state `device` whose
  `getprop sys.boot_completed` is `1`, nothing is started: the script prints its id and exits 0.
- Otherwise it starts the AVD as above and polls every `FIN_CHART_POLL_SECONDS` (default 2) until an
  `emulator-NNNN` device is listed with `sys.boot_completed` `1`, then prints its id and exits 0.
- After `FIN_CHART_BOOT_TIMEOUT` seconds (default 300) it exits 1 naming the log.

## VS Code

- Task "Android: start the emulator and wait" runs `bash scripts/emulator.sh --wait`.
- Launch configuration "fin_chart: Android emulator (debug)" uses `"deviceId": "emulator"` (Flutter
  matches device ids by prefix, so `emulator-5554` qualifies, the web server never does) with that task
  as `preLaunchTask`.

Exit codes: 0 started / ready / listed / printed, 1 a check failed or the boot timed out, 2 unsupported
platform or bad arguments.
