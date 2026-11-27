---

description: "Task list for 014-integration-tests"
---

# Tasks: Automated Integration Tests

**Input**: Design documents from `/specs/014-integration-tests/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/integration-run.md, quickstart.md

**Tests**: REQUIRED (Constitution 2.0.0, Principle II). Every phase that adds or changes logic starts with its test
tasks; every requirement is verified by an automated test (no manual-only task). The template's older sentence about
"a task stating how it is verified instead" no longer applies and is removed from the template in T040.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/`, `test/`, `integration_test/`, `test_driver/` at repository root; shell in `scripts/`
  and `dev_config/git/hooks/` (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit or Write per
  Dart file per message, definitions before their use
- Shell scripts follow `scripts/emulator.sh`: every external tool through an overridable `FIN_CHART_*` variable

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.
- A spike result that contradicts research.md D4, D6 or D11 stops the work and goes to the owner.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: SDK dev dependencies and the web driver

- [X] T001 Add `integration_test: {sdk: flutter}` and `flutter_driver: {sdk: flutter}` to `dev_dependencies` in
  pubspec.yaml (research.md D1, Constitution IV: SDK packages) and run `flutter pub get` through `scripts/_env.sh`
- [X] T001a Owner step, prerequisite only (not a verification): install Google Chrome and the matching chromedriver
  and write the localhost notification policy; the exact commands are in research.md D6 and are printed by
  `scripts/integration_test.sh --check` from T009 on. Needed before any merge into `develop` or `main` once T014 is
  done
- [X] T002 [P] Create test_driver/integration_test.dart with `integrationDriver()` (contracts/integration-run.md "Test
  entries")
- [X] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass (the lock file report lists the two SDK
  packages)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The manifest, the device entry with a smoke test, and the spike that confirms D4 and D11

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T004a Unit test in test/tool/integration_manifest_test.dart (imports `integration_test/src/manifest.dart`):
  `IntegrationGroup.name` unique and kebab-case, `IntegrationGroup.platforms` non-empty (data-model.md
  `IntegrationGroup.name`, `IntegrationGroup.platforms`); the set of `covers` values equals the wrapper list of
  data-model.md "Wrapper", read from that file (data-model.md `IntegrationGroup.covers`, SC-002). Written before T004
  and run to fail first; the "by hand" expectations of SC-002 come in T036a
- [X] T004 Create integration_test/src/manifest.dart: `TestPlatform`, `IntegrationGroup` (data-model.md
  `IntegrationGroup.name`, `IntegrationGroup.platforms`, `IntegrationGroup.covers`), the const `integrationGroups` with
  the five groups, and `printNotApplicable(TestPlatform)` printing the `[n/a]` lines (data-model.md "Group result")
- [X] T005 Create integration_test/device_test.dart: `IntegrationTestWidgetsFlutterBinding.ensureInitialized()`, the
  `[n/a]` lines, and the group `app` (manifest name) containing only a smoke test for now (pumps `FinChartApp` with
  `FakeRepository` from test/support and finds the watchlist title), so the run has a test before US3; T020 replaces
  its contents (research.md D2)
- [X] T006 Spike (research.md D4, D11): start the emulator with `scripts/emulator.sh --wait`, run
  `flutter test integration_test/device_test.dart -d <id>` twice (cold build, warm build) and time both; during the
  first run poll `adb shell pm list packages com.example.fin_chart` and `pm grant` `POST_NOTIFICATIONS`, then check
  `adb shell dumpsys package com.example.fin_chart` shows the permission granted and that a second run keeps it;
  record the numbers and the result in research.md D4 / D11 ("Spike result" paragraphs); stop for the owner if either
  contradicts the decision
- [X] T007 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - One command runs every integration test on the Android emulator (Priority: P1) 🎯 MVP

**Goal**: `scripts/integration_test.sh` with the device run, prerequisites, lock, summary and logs, tested with fakes

**Independent Test**: spec.md US1: no emulator → started and tests run; running emulator reused; missing system image
→ exit 3 naming it; a failing test → exit 1 naming it

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T008 [US1] scripts/test_integration_test.sh (style of scripts/test_emulator.sh: throwaway directories, fake
  `flutter`, `adb`, emulator script recording their calls): usage errors (exit 2); `--list` prints the manifest lines;
  `--check` with each device part missing names it with its fix (exit 3, all at once); emulator script `--wait` called
  once, a running emulator reused; `pm grant` issued once the fake `pm list packages` reports the package; fake
  `flutter test` output with passing and failing tests → `[pass]` / `[FAIL] <test>: <reason>` summary and exit 0 / 1;
  boot timeout from the fake emulator script → exit 4; a held `.dev/integration.lock` → waits, then exit 5 with
  `FIN_CHART_LOCK_TIMEOUT=1`; `.dev/logs/integration-latest.log` and `integration-latest.status` written; a fake
  `flutter test` slower than `FIN_CHART_RUN_BUDGET` (and `FIN_CHART_COLD_BUDGET` after a boot) → exit 6 with the
  `[FAIL] budget:` line even when every test passed, within budget → exit 0 (SC-001); every fake records its command
  line and across all cases no recorded command is `apt`, `apt-get`, `sudo`, `sdkmanager`, `avdmanager`, `curl`,
  `wget` or `pip` (FR-003); the fake `flutter test` is always called with `--no-uninstall`; the owner-data guard: fake
  `run-as cat` output saved before the run, identical after → exit 0, changed `flutter.` entries or a fake
  `pm list packages` without the app after the run → exit 7 with the restore command, app not installed before → the
  guard reports "nothing to guard" (contracts/integration-run.md, research.md D3, D4, D11, D12, D13)

### Implementation for User Story 1

- [X] T009 [US1] Create scripts/integration_test.sh with options, prerequisites (device parts), `flock` on
  `.dev/integration.lock`, `scripts/emulator.sh --wait`, the `pm grant` poller in the background, `flutter test
  integration_test/device_test.dart -d <emulator id> --no-uninstall --reporter expanded`, the owner-data guard
  (research.md D12), summary parsing, the time budget
  (research.md D11), logs and exit codes (contracts/integration-run.md; data-model.md "Group result" for the summary
  lines)
- [X] T010 [US1] Run `scripts/test_integration_test.sh` from scripts/check.sh with its log
  `.dev/logs/integration-script-tests-latest.log` and a result line, like the emulator script tests; `check.sh`
  measures the time of the new script test suites together and reports `FAILED -> budget` above 20 s (SC-005)
- [X] T011 [US1] Run `scripts/integration_test.sh --device-only` on the emulator: the smoke test passes, exit 0; record
  the time in research.md D11
- [X] T012 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass (the 20 s budget of T010 is part of it)

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Merges run the integration tests and stop on failure (Priority: P1)

**Goal**: the pre-commit hook runs the integration script after the full check on merges into `develop` / `main`

**Independent Test**: spec.md US2 in throwaway repositories with fake check and integration scripts

### Tests for User Story 2

- [X] T013 [US2] scripts/test_git_hooks.sh: throwaway repositories with `core.hooksPath` at the repository's
  `dev_config/git/hooks`, `FIN_CHART_CHECK_SCRIPT` and `FIN_CHART_INTEGRATION_SCRIPT` pointing at recording fakes;
  cases: merge into `develop` with a passing fake → merged, both scripts ran in order; failing integration fake →
  merge cancelled, summary shown; failing check fake → integration never ran; merge into `main` → integration ran;
  merge into another branch → no integration run; normal commit on `develop` → no integration run; conflict resolved
  then `git commit` on `develop` → integration ran; the session log rule still cancels a merge into `develop` without
  a note (contracts/integration-run.md "Merge hook", research.md D9)

### Implementation for User Story 2

- [X] T014 [US2] In dev_config/git/hooks/pre-commit: `FIN_CHART_CHECK_SCRIPT` (default `scripts/check.sh`) and, for a
  merge on `develop` or `main`, `FIN_CHART_INTEGRATION_SCRIPT` (default `scripts/integration_test.sh`) after it;
  cancellation message with `.dev/logs/integration-latest.log`; no skip variable (Constitution III)
- [X] T015 [US2] Run `scripts/test_git_hooks.sh` from scripts/check.sh with its log
  `.dev/logs/git-hooks-tests-latest.log` and a result line; its time counts in the 20 s budget of T010 (SC-005)
- [X] T016 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - The parts verified by hand are covered (Priority: P2)

**Goal**: the device groups `notifier-device`, `market`, `onchain`, `app` with negative controls and data isolation

**Independent Test**: spec.md US3: all groups pass on the emulator; each negative control proves its assertion fails
on a broken input

### Tests for User Story 3

- [X] T017 [P] [US3] Unit test in test/data/alert_notifier_plugin_test.dart: `PluginAlertNotifier()` uses
  `PluginAlertNotifier.defaultChannelId` = `price_alerts` and `PluginAlertNotifier(channelId: 'x')` keeps `x`
  (data-model.md `PluginAlertNotifier.channelId`)
- [X] T018 [P] [US3] integration_test/src/market_groups.dart (research.md D7): candles, prices, day opens with an
  unknown symbol, live candle and live price within 60 s through `BinanceRepository`; negative control with a field
  removed from a real klines body; `network:` failure messages, with a negative control that points a
  `BinanceRepository` at an unreachable local address and asserts the classified failure starts with `network:`
  (FR-010, every run, no host offline step); live-stream negative control: `watchCandles()` on a pair that does not
  exist (`NOSUCHPAIR`, `1m`) delivers no `LiveUpdate` within 15 s and the live helper used by the real live tests
  reports it as "no update" (SC-003); 2-minute timeouts
- [X] T019 [P] [US3] integration_test/src/onchain_groups.dart (research.md D7): catalog with `btc` and `eth`, BTC history
  ≥ 5 000 ascending days, `mvrvZScore()` of the last 30 days within −5…15; negative control on a real history body
- [X] T020 [P] [US3] integration_test/src/app_groups.dart (research.md D8, D12): `SharedPreferences.setPrefix('itest.')`
  first; a default-prefix key written by the platform channel before the group is still there afterwards; the app
  against the real services reaches a BTCUSDT price, a chart with candles and a ready MVRV pane, with bounded pump
  loops; `platformAlertNotifier()` returns a `PluginAlertNotifier` (never `UnsupportedAlertNotifier`), covering the
  conditional-import selectors of data-model.md "Wrapper" (SC-003)
- [X] T021 [US3] integration_test/src/notifier_groups.dart, device variant (research.md D4, D5): waits for `granted`,
  `requestPermission()` → `granted`, `cancelAll()` first, a notification with a unique title listed by
  `getActiveNotifications()` on `defaultChannelId`, a title never shown absent, a notifier with another channel id
  listed on that channel, `cancelAll()` last

### Implementation for User Story 3

- [X] T022 [US3] `channelId` constructor parameter and `defaultChannelId` in lib/data/alert_notifier_plugin.dart
  (data-model.md `PluginAlertNotifier.channelId`); the doc comment names the groups `notifier-device` /
  `notifier-web` instead of "verified by hand"
- [X] T023 [US3] integration_test/device_test.dart runs `notifier-device`, `market`, `onchain`, `app`; the summary of
  `scripts/integration_test.sh --device-only` lists every test
- [X] T024 [US3] Run `scripts/integration_test.sh --device-only`: all pass, including the negative controls (broken
  bodies fail the parsers, the unreachable address gives `network:`); record the summary and time in
  format-comparison.md
- [X] T025 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All device coverage in place

---

## Phase 6: User Story 4 - The same checks in a browser (Priority: P3)

**Goal**: the web run in headless Chrome with the browser notification path

**Independent Test**: spec.md US4: web tests run after the device tests; a missing browser part → exit 3 naming it;
device-only groups reported `[n/a]`

- [X] T027 [US4] Spike (research.md D6): one throwaway web test showing a notification through `PluginAlertNotifier` in
  headless Chrome with the policy, read back with `getNotifications()`; record the result in research.md D6; if the
  policy is ignored headless, try the headed fallback under WSLg and stop for the owner if neither works

### Tests for User Story 4

- [ ] T028 [US4] Extend scripts/test_integration_test.sh: web prerequisites (Chrome, chromedriver major version match,
  policy file) each named when missing; chromedriver started on a free port and stopped also when `flutter drive`
  fails; `--web-only` / `--device-only` report only their platform; web `[pass]` / `[FAIL]` lines parsed from fake
  `flutter drive` output
- [X] T029 [P] [US4] Not needed (T027 spike, research.md D6): the plugin's own `getActiveNotifications()` reads the
  service worker's notifications, so no `dart:js_interop` bindings were written
- [ ] T029a [US4] Extend scripts/test_integration_test.sh for scripts/integration_chrome.sh (drops
  `--disable-notifications`, passes every other argument to the real Chrome) and for `--chrome-binary` pointing at it
  in the web run; the summary lines of the web run come from the driver's report data (research.md D6 spike result)
- [X] T030 [US4] integration_test/src/notifier_groups.dart, web variant: permission `granted` from the policy, a
  notification with a unique title listed by `getNotifications()`, a title never shown absent

### Implementation for User Story 4

- [X] T031 [US4] integration_test/web_test.dart runs `notifier-web`, `market`, `onchain`, `app` and prints the `[n/a]`
  line of `notifier-device`
- [ ] T032 [US4] Web part of scripts/integration_test.sh: prerequisites, chromedriver with `trap`, `flutter drive
  --driver=test_driver/integration_test.dart --target=integration_test/web_test.dart -d web-server
  --browser-name=chrome --headless --chrome-binary=scripts/integration_chrome.sh`, summary (contracts/integration-run.md);
  create scripts/integration_chrome.sh. Blocked until the web day-opens bug fix (research.md D6) is merged: the web
  `market` test fails until then
- [ ] T033 [US4] Run `scripts/integration_test.sh` (both platforms) with the emulator booted and from a cold emulator;
  the script enforces SC-001 itself (exit 6 over budget, T008); the measured seconds go into format-comparison.md as a
  record, not as the verification
- [ ] T034 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories work independently

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T035 `/speckit-constitution` with the owner's approval: replace the Development Workflow transition clause with
  the permanent rule (integration tests through `scripts/integration_test.sh` before every merge into `develop` and
  `main`), research.md D10
- [ ] T036a Extend test/tool/integration_manifest_test.dart: no file under `lib/` and no `specs/*/quickstart.md`
  contains "verified by hand" or "checked by hand" (SC-002, FR-012); run it to fail first (T022 already fixed the
  notifier comment; the quickstarts still have the phrase)
- [ ] T036 Point the "verified by hand" steps of specs/009-chart-drawings-alerts/quickstart.md,
  specs/011-fibonacci-text-drawings/quickstart.md and specs/012-mvrv-zscore/quickstart.md to the covering groups
  (FR-012)
- [ ] T037 Update `specs/architecture.md` as listed in plan.md Design Delta: Design Principles row, component diagram
  "development checks" (integration script, entries, hook step, script tests), Decision Log
- [ ] T038 [P] Add the 014 row to the index in specs/README.md
- [ ] T039 Update `CLAUDE.md`: command table rows (`scripts/integration_test.sh` and its options, the two script tests),
  logs, tree entries for `integration_test/`, `test_driver/`, the new scripts, the hook step in "Git Branches", the
  notifier comment
- [ ] T040 Update .specify/templates/overrides/plan-template.md (gate II: wrappers and their integration tests) and
  tasks-template.md (drop "a task stating how it is verified instead"; integration tests in the phase rules)
- [ ] T041 Dual design documents: update format-comparison.md (actual scope, measurements, `/speckit-analyze`
  findings, Verdict) and the Decision Log of legacy-design.md
- [ ] T042 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including that 013 is paused at its
  spec and that the reply-language hooks let Japanese through (any Han ideograph passes; a message drifted into
  Japanese during Phase 3): a bug-fix spec right after 014, owner's decision of 2026-11-27
- [ ] T043 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass; then `scripts/integration_test.sh` once
  more (the merge hook will run it again)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup; T006 needs the emulator - BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Foundational (the device entry with the smoke test)
- **US2 (Phase 4)**: Depends on US1 (the hook calls the script); its tests use fakes, so they could be written earlier
- **US3 (Phase 5)**: Depends on US1 (run through the script); independent of US2
- **US4 (Phase 6)**: Depends on US1 and on the owner step T001a; reuses the shared groups of US3
- **Owner step T001a**: must be done before the first merge after T014; without it every merge stops at the web
  prerequisites (by design, FR-009)
- **Documentation and Handoff (Phase 7)**: Depends on all user stories

### Within Each User Story

- Tests MUST be written and FAIL before implementation (for the integration groups: they are the tests; the code they
  cover exists, so each is first run against a deliberately broken input, the negative controls)
- Shell tests before shell changes; manifest before entries; entries before script runs
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- T002 with T001's pub get done
- T017–T020 (different files) in US3
- T029 with T028 in US4
- T038 in Phase 7 (T036 follows T036a)

---

## Parallel Example: User Story 3

```text
T018 integration_test/src/market_groups.dart
T019 integration_test/src/onchain_groups.dart
T020 integration_test/src/app_groups.dart
T017 test/data/alert_notifier_plugin_test.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1: Setup
2. Phase 2: Foundational, including the device spike (D4, D11)
3. Phase 3: User Story 1 (the script with the smoke test)
4. **STOP and VALIDATE**: report the spike numbers and the first run to the owner

### Incremental Delivery

1. Setup + Foundational → the device entry runs on the emulator
2. US1 → one command → report
3. US2 → merges guarded → report
4. US3 → the hand-verified device parts covered → report
5. US4 (after the owner installs Chrome) → web covered → report
6. Phase 7 closes the constitution's transition clause

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- T001a is the only owner step; it installs tools and verifies nothing (Constitution II)
- Task IDs are kept stable after `/speckit-analyze` round 1: T001a, T004a and T036a were added, T026 moved to T001a
