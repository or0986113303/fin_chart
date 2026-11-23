# Contract: Android Device Script (US5, physical devices)

**Feature**: [../spec.md](../spec.md) User Story 5 | **Tests**: `scripts/test_android_device.sh`

Added on 2026-11-23 (owner request): F5 debugging in VS Code must work on the emulator and on a physical
Android device. The emulator has a fixed device id prefix (`emulator-`), a physical device does not
(USB serial, `IP:PORT` or an mDNS name), so there are two launch configurations. This script prepares
and checks the physical device; `scripts/emulator.sh` does the same for the emulator.

## Usage

```text
scripts/android_device.sh --list                 physical devices WSL's / Linux's adb sees (id, state)
scripts/android_device.sh --check [SELECTED_ID]  VS Code preLaunchTask: exit 0 when SELECTED_ID (the device
                                                 selected in VS Code) is a ready physical device; without an
                                                 id, when exactly one ready physical device is connected
scripts/android_device.sh pair HOST:PORT [CODE]  wireless debugging: pair (Android 11+; code from the phone)
scripts/android_device.sh connect HOST:PORT      wireless debugging: connect and remember the address
scripts/android_device.sh usb [BUSID]            WSL: list USB devices (usbipd), or attach BUSID to WSL
scripts/android_device.sh --help
```

adb: `FIN_CHART_LINUX_SDK`, `ANDROID_HOME`, `ANDROID_SDK_ROOT`, `~/Android/Sdk` (first existing),
then `platform-tools/adb`. Remembered wireless address: `.dev/android-device-address`.
`usbipd`: `FIN_CHART_USBIPD` (tests), default `usbipd.exe` on the PATH or
`/mnt/c/Program Files/usbipd-win/usbipd.exe`.

## Physical devices

`adb devices` lines whose id does not start with `emulator-`. States: `device` (ready),
`unauthorized` (accept the debugging prompt on the phone), `no permissions` (USB access in Linux:
`sudo apt install android-sdk-platform-tools-common` for the udev rules, then reattach), `offline`.

## `--check`

| Situation | Result |
| --- | --- |
| no physical device and a remembered address | `adb connect` to it once, then check again |
| SELECTED_ID is a physical device in state `device` | prints `ready: <id>`, exit 0 |
| SELECTED_ID is a physical device in another state | names the state and its fix, exit 1 |
| SELECTED_ID starts with `emulator-` | says to use "Android emulator (debug)" or select the phone, exit 1 |
| SELECTED_ID is empty, `web-server`, `chrome` or unknown | lists the ready physical devices and says to select one in the VS Code status bar; with no device, prints how to connect (wireless and USB), exit 1 |
| no SELECTED_ID and exactly one ready physical device | prints `ready: <id>`, exit 0 |

## `usb`

- Not under WSL: says USB devices are used directly by Linux's adb, exit 0.
- `usbipd` missing: prints `winget install --exact dorssel.usbipd-win` (in Windows), exit 1.
- Without BUSID: prints `usbipd list` and that a device is bound once with
  `usbipd bind --busid BUSID` in an administrator PowerShell.
- With BUSID: runs `usbipd attach --wsl --busid BUSID`; on failure prints the bind hint, exit 1.

Exit codes: 0 ready / done, 1 not ready or a step failed, 2 bad arguments.

## VS Code

- Task "Android: check the selected device" runs
  `bash scripts/android_device.sh --check ${command:flutter.getSelectedDeviceId}`.
- Launch configuration "fin_chart: Android device (debug)" uses
  `"deviceId": "${command:flutter.getSelectedDeviceId}"` with that task as `preLaunchTask`, so it debugs on
  the device selected in the status bar and never starts on the web server or the emulator unnoticed.
- `dart.flutterSelectDeviceWhenConnected: true` in the workspace settings selects a phone as soon as it
  connects.
