# Feature Specification: README Says WSL Cannot Use an Android Emulator (documentation fix)

**Feature Branch**: `019-fix-readme-emulator`

**Created**: 2026-11-30

**Status**: Implemented

**Input**: User description: "fix the wrong statement in README.md, 'WSL cannot use the Windows Android emulator directly;
wireless debugging on a real device is recommended:', the emulator can be used now" (given in Traditional Chinese).
Scope widened by the owner on 2026-11-30 (clarification Q1): the whole README is brought up to date with `develop`,
not only that sentence.

## Clarifications

### Session 2026-11-30

- Q: README has more outdated statements than the emulator sentence (the removed launch configuration
  "fin_chart: Android", Binance as the only market, the indicator list without MVRV Z, "live streaming is not
  implemented yet", an incomplete script list); how wide is this fix? → A: update the whole README (FR-004–FR-007).

## Background

`README.md` is the first document a developer reads on a new machine. Section 3, "Running on an Android device", was
written with the project skeleton, when only a real phone could be used from WSL. Since then the project gained:

- `scripts/emulator.sh`, which starts the Linux Android SDK's emulator inside WSL (shown through WSLg), waits for the
  boot (`--wait`), lists AVDs (`--list`) and reports missing parts with their fixes (`--dry-run`), installing nothing;
- the VS Code launch configuration "fin_chart: Android emulator (debug)", which starts the emulator through the
  pre-launch task "Android: start the emulator and wait" and debugs on it;
- a separate configuration "fin_chart: Android device (debug; the phone selected in the status bar)" with
  `scripts/android_device.sh` (list, check, wireless pair / connect, USB through usbipd);
- integration tests that run on the emulator (`scripts/integration_test.sh`, 014).

CLAUDE.md already describes this correctly; README still says the emulator cannot be used and names a launch
configuration ("fin_chart: Android") that no longer exists. Other parts of README describe the app as it was before
005–018.

## Reproduction

1. Open `README.md`, section 3.
2. Expected: how to debug on the Android emulator inside WSL and on a real phone, with the launch configurations that
   exist. Actual: "WSL cannot use the Windows Android emulator directly; wireless debugging on a real device is
   recommended", followed by manual `adb pair` steps and "press F5 with 'fin_chart: Android'", which is not in the
   launch list.
3. Section 2's table row "Run on Android" names the same missing configuration; section 1 lists only Binance spot and
   section 5 says live streaming is not implemented.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A developer debugs on the Android emulator by following README (Priority: P1)

A developer with the project set up in WSL reads README section 3 and learns that the emulator works inside WSL: how to
check and fix the one-time emulator setup, how to start it, and which launch configuration debugs the app on it.

**Why this priority**: it is the reported bug; the wrong sentence steers developers away from the faster path that
the project supports and tests on.

**Independent Test**: following only README section 3 on a machine prepared by `bootstrap.sh`, a developer reaches a
running debug session of the app on the emulator, or gets the list of missing parts with their fixes.

**Acceptance Scenarios**:

1. **Given** README section 3, **When** a developer reads it, **Then** it states that the Android emulator can be used
   from WSL (the Linux SDK's emulator, shown through WSLg) and no longer says it cannot.
2. **Given** a machine without the emulator parts, **When** the developer follows README, **Then** README points to
   `scripts/emulator.sh --dry-run` for the missing parts and their fixes, and states that the script installs nothing.
3. **Given** a prepared machine, **When** the developer follows README, **Then** it names the launch configuration
   "fin_chart: Android emulator (debug)" (or `scripts/emulator.sh` followed by `flutter run`) to debug on the emulator.
4. **Given** README section 3, **When** compared with CLAUDE.md, **Then** it explains why the Windows emulator is
   for viewing only under WSL (it is not reachable by WSL's `adb`), consistently with CLAUDE.md.

### User Story 2 - A developer debugs on a real phone by following README (Priority: P2)

Real-phone debugging stays documented as the second option, with the project's script and launch configuration
instead of bare `adb` commands.

**Why this priority**: the phone path still works but names a launch configuration that no longer exists.

**Independent Test**: README names `scripts/android_device.sh` (pair / connect / usb / `--check`) and the launch
configuration "fin_chart: Android device (debug; the phone selected in the status bar)", both of which exist.

**Acceptance Scenarios**:

1. **Given** README section 3, **When** a developer wants to use a phone, **Then** it describes wireless pairing and
   connecting through `scripts/android_device.sh` (USB through usbipd as an alternative) and the device launch
   configuration with its pre-launch check.
2. **Given** README sections 2 and 3, **When** every launch configuration and task name they mention is looked up in
   the VS Code settings of `dev_config/vscode/`, **Then** each one exists.

### User Story 3 - README describes the app and tools of today's develop (Priority: P3)

The rest of README matches `develop`: the feature summary, the known limitations, the layout and the script list.

**Why this priority**: the same kind of stale text, found while reproducing the bug; it misleads but does not block
any workflow.

**Independent Test**: every factual claim of README sections 1, 4 and 5 is checked against CLAUDE.md and the
repository; none contradicts them.

**Acceptance Scenarios**:

1. **Given** the feature summary, **When** read, **Then** it lists the markets (Binance spot, Bybit spot and perpetual,
   Hyperliquid spot and perpetual, Coinbase spot), live prices and candles, the indicators including MVRV Z, drawings
   with alerts, groups and sorting, and the two languages, at summary level.
2. **Given** the known limitations, **When** read, **Then** they no longer say that live streaming is not implemented.
3. **Given** the layout section, **When** read, **Then** the script list includes the emulator, device, integration and
   report scripts and `integration_test/` / `tool/` appear.

### Edge Cases

- A Windows-only setup (no WSLg): README notes that WSLg is needed to see the Linux emulator window, and that the
  Windows emulator can be opened for viewing only (`scripts/emulator.sh --windows`), not for debugging from WSL.
- A machine without `/dev/kvm` access or without the emulator package: README sends the developer to
  `scripts/emulator.sh --dry-run`, it does not repeat every fix (they may change; the script is the source).
- Text duplicated from CLAUDE.md: README stays a short getting-started guide and points to CLAUDE.md for details
  instead of copying whole paragraphs.
- The language check: README is a repository file, so it stays English (no CJK).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: README MUST NOT state that the Android emulator cannot be used from WSL; it MUST state that the Linux
  SDK's emulator runs inside WSL through WSLg and can be used for debugging.
- **FR-002**: README MUST describe the emulator path: the one-time check (`scripts/emulator.sh --dry-run`), starting
  it (`scripts/emulator.sh`, `--wait`, `--list`) and debugging with "fin_chart: Android emulator (debug)".
- **FR-003**: README MUST keep a real-phone path using `scripts/android_device.sh` and "fin_chart: Android device
  (debug; the phone selected in the status bar)", and explain that the Windows emulator is for viewing only under WSL.
- **FR-004**: Every launch configuration, task, script and option README names MUST exist on the branch.
- **FR-005**: README's feature summary MUST match the features merged into `develop` up to 018 (markets, live data,
  indicators including MVRV Z, drawings and alerts, watchlist groups and sorting, languages, coin icons).
- **FR-006**: README's known limitations MUST NOT contradict the implemented features (live streaming exists).
- **FR-007**: README's layout section MUST list the script families and top-level folders that exist
  (`integration_test/`, `tool/`, the emulator, device, integration and report scripts).
- **FR-008**: README MUST remain English and pass `scripts/check.sh` (language check included); no app code, script
  or setting changes are part of this fix (a README test under `test/tool/` is added, see Assumptions).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: README contains no statement that the emulator cannot be used from WSL (0 occurrences).
- **SC-002**: 100 % of the launch configuration, task and script names and script options in README exist in the
  repository (checked by an automated test, so a later rename fails the check).
- **SC-003**: A developer on a prepared machine reaches a debug session on the emulator by following README section 3
  alone, without consulting CLAUDE.md (automated part: the steps and names of contract rules R2, R3; the owner's
  review of the prose supplements it).
- **SC-004**: No claim in README contradicts CLAUDE.md's description of `develop` (automated part: contract rules
  R4–R9; the owner's review of the remaining prose supplements it).
- **SC-005**: `scripts/check.sh` passes on the branch.

## Assumptions

- CLAUDE.md and `specs/architecture.md` describe `develop` correctly and are the reference for README; they are not
  changed by this fix unless a contradiction is found.
- README stays a short getting-started guide; details stay in CLAUDE.md.
- The first-time setup section (bootstrap, copying the project into WSL) describes what `bootstrap.sh` does; it is
  reviewed against the script. The owner currently works on the `/mnt/e` copy (CLAUDE.md, item 6 of the workflow);
  whether README should mention that is decided in the plan, without changing `bootstrap.sh`.
- The mechanical parts are verified by an automated test that reads README (Constitution II, decided in the plan,
  research D2): the emulator sentence and the "not implemented" limitation are gone, every launch configuration,
  task, script and script option README names exists, the summary names every market source and MVRV, and the layout
  names every script family and top-level folder. Whether the prose is clear (SC-003) is judged by the owner's review,
  which only supplements the test.
