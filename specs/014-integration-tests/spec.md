# Feature Specification: Automated Integration Tests

**Feature Branch**: `014-integration-tests`

**Created**: 2026-11-27

**Status**: Draft

**Input**: User description: "integration test infrastructure: run Flutter integration_test automatically on the Android
emulator through a project script, and cover the parts verified only by hand so far (the notification plugin wrapper,
the real Binance and Coin Metrics data sources), as required by Constitution 2.0.0 Principle II"

Decisions taken with the owner before writing (2026-11-27): the integration tests run automatically before every merge
into `develop` and into `main` (not on every commit); they talk to the real market and on-chain services; they run both
on the Android emulator and in a headless browser for the web build.

## Background

Constitution 2.0.0 (Principle II, amended on 2026-11-27) requires every requirement to be verified by an automated test
and code that the regular test run cannot reach to be kept in thin wrappers covered by automated integration tests. Its
transition clause names what is verified only by hand today:

- the system notification wrapper (Android notification channel and permission, the browser's notifications), checked
  through the quickstart steps of 009;
- the real data sources: candles, prices and day opens over the market service's REST interface, live candles and
  prices over its WebSocket streams, and the on-chain catalog and history of 012, checked by using the app;
- the app as a whole on a device and in a browser (it starts, shows the watchlist, opens a chart).

Until this feature exists, a feature may not add a wrapper; the paused feature 013 does not need one.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - One command runs every integration test on the Android emulator (Priority: P1)

The owner (or an automated step) runs one project command. It starts the Android emulator when none is running, waits
for it, runs every integration test on it, and ends with pass or fail, a short summary per test, and the full output
in the project's log folder. Missing parts of the setup (SDK pieces, emulator image, permissions) are named with the
fix, as the emulator script does today; nothing is installed without the owner.

**Why this priority**: every other story runs through this command; without it nothing is automated.

**Independent Test**: with no emulator running, run the command: the emulator starts, the tests run, the result and
the log appear; run it again with the emulator running: it is reused; run it on a machine without the system image: it
fails at once naming what is missing.

**Acceptance Scenarios**:

1. **Given** no emulator is running, **When** the command runs, **Then** it starts one, waits until it has booted, runs
   the tests and reports the result.
2. **Given** an emulator is running, **When** the command runs, **Then** it uses that emulator.
3. **Given** a test fails, **Then** the command exits with failure and the summary names the failing test; the full
   output is kept in the log folder.
4. **Given** a required part of the setup is missing, **Then** the command fails before running anything and names the
   missing part and how to add it.
5. **Given** the command's own logic (finding the emulator, the setup checks, the summary), **Then** it is covered by
   tests that use fake tools, like the existing emulator and device script tests, and those run in the full check.

---

### User Story 2 - Merges run the integration tests and stop on failure (Priority: P1)

When the owner merges a branch into `develop`, or `develop` into `main`, the integration tests run automatically after
the existing full check; a failure cancels the merge with the summary, so nothing unverified reaches `develop` or
`main`.

**Why this priority**: the constitution requires the run before merging; without the hook it depends on remembering.

**Independent Test**: merge a throwaway branch whose integration test fails into a throwaway `develop`: the merge is
cancelled with the failing test named; fix it and merge again: the merge goes through.

**Acceptance Scenarios**:

1. **Given** a merge into `develop` or `main`, **When** the full check passes, **Then** the integration tests run and
   the merge completes only if they pass.
2. **Given** the integration tests fail or cannot run (no emulator, no browser, no network), **Then** the merge is
   cancelled with the reason.
3. **Given** a normal commit, **Then** the integration tests do not run (the full check stays as today).

---

### User Story 3 - The parts verified by hand are covered (Priority: P2)

The integration tests cover everything the transition clause lists: on the device, a notification shown through the
app's notification wrapper is reported by the system as shown on the alerts channel, and the permission state is read
and requested through it; the real market service answers candles, prices and day opens that the app's parsers accept,
and its live streams deliver a candle and a price update; the real on-chain service answers the catalog with BTC and a
BTC history the app turns into Z-Scores; the app starts against the real services, shows the watchlist with prices and
opens a chart with candles.

**Why this priority**: this is what the new rule asks for; it depends on User Stories 1 and 2 to run.

**Independent Test**: break one wrapper on purpose (for example the notification channel id) and run the command: the
matching test fails; restore it: all pass.

**Acceptance Scenarios**:

1. **Given** notification permission granted on the device, **When** the test shows a notification through the
   wrapper, **Then** the system lists it as an active notification on the alerts channel with the given title.
2. **Given** the real market service, **Then** candles for BTCUSDT on 1d, all prices and day opens for a few symbols
   are fetched and parsed, and a live candle and a live price arrive within one minute.
3. **Given** the real on-chain service, **Then** the catalog contains BTC and BTC's history yields Z-Scores for recent
   days.
4. **Given** the app started against the real services, **Then** the watchlist shows a price for BTCUSDT and its chart
   shows candles.
5. **Given** a wrapper or a parser breaks, **Then** the run fails naming the test.

---

### User Story 4 - The same checks in a browser (Priority: P3)

The command also runs the integration tests for the web build in a headless browser: the browser notification path of
the wrapper and the app's start against the real services; device-only tests are skipped there by design and say so.

**Why this priority**: the web build is a target platform; without this its notification path stays unverified under
the new rule. It adds the browser setup, so it comes after the device run works.

**Independent Test**: run the command with the browser available: the web tests run and pass; without it: the command
fails naming the missing browser parts.

**Acceptance Scenarios**:

1. **Given** the browser setup is present, **When** the command runs, **Then** the web integration tests run after the
   device tests and both results are reported.
2. **Given** the browser setup is missing, **Then** the command fails naming what is missing (never a silent pass).
3. **Given** a test that only applies to one platform, **Then** it is reported as not applicable on the other, never as
   passed.

### Edge Cases

- No network: the tests that need the real services fail with a reason that says the network or the service could not
  be reached, distinct from a wrong answer.
- A real service is slow or rate-limits: requests use the app's own timeouts; a run stays within its time limit and
  fails with the reason rather than hanging.
- The emulator fails to boot within its limit: the command fails with the emulator log, it does not run tests on a
  half-booted device.
- An emulator started by the command is left running for the next run (booting is the slow part); one already running
  is never stopped.
- The notification permission on the device must be granted for the notification test; the command grants it to the
  test app itself, and a test that cannot get it fails rather than skipping.
- Market values change between runs: tests check shape and plausibility (non-empty, positive prices, ascending times),
  never exact numbers.
- The integration tests are excluded from the regular test run, which stays fast and offline.
- The emulator is also the owner's debugging device: the integration tests never read or change the app data the owner
  has there (watchlist, drawings, settings).
- Two runs at the same time (a merge while a run is going): the second waits for the first, then runs, or fails with
  the reason after a time limit; they never share the emulator at once.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: One project command MUST run every integration test on the Android emulator, starting and waiting for the
  emulator when none runs, and reuse a running one.
- **FR-002**: The command MUST end with an exit status, a summary per test and the full output in the project's log
  folder, like the existing checks.
- **FR-003**: The command MUST check its prerequisites first and fail naming every missing part and its fix; it MUST
  NOT install anything itself.
- **FR-004**: The command's own logic MUST be covered by tests with fake tools that run in the full check.
- **FR-005**: Every merge into `develop` and into `main` MUST run the integration tests after the full check and be
  cancelled when they fail or cannot run; normal commits MUST NOT run them.
- **FR-006**: The integration tests MUST cover the notification wrapper on the device (permission state, request,
  a shown notification listed by the system on the alerts channel).
- **FR-007**: The integration tests MUST cover the real market service (candles, prices, day opens, live candle and
  price streams) and the real on-chain service (catalog, history to Z-Scores) through the app's own repositories.
- **FR-008**: The integration tests MUST start the app against the real services and reach a watchlist with prices and
  a chart with candles.
- **FR-009**: The command MUST also run the web integration tests in a headless browser (the browser notification path
  and the app's start), report them separately, and fail when the browser setup is missing.
- **FR-010**: A test MUST fail, never pass, when it cannot do its work (no network, no permission, no device, no
  browser); a test that does not apply to a platform is reported as not applicable.
- **FR-011**: Tests against real services MUST check shape and plausibility, not exact values, and stay within a
  stated time limit.
- **FR-012**: The documents that call parts "verified by hand" (code comments, the transition clause's list) MUST
  point to the integration test that now covers them; the constitution's transition clause is closed by this feature.
- **FR-013**: Every acceptance scenario and success criterion of this feature MUST itself be verified automatically
  (Constitution II): the command's logic by fake-tool tests, the merge hook by a throwaway-repository test, the
  coverage by the integration tests themselves.

### Key Entities *(include if feature involves data)*

- **Integration test run**: the device part and the web part, each with its tests, their results (passed, failed with a
  reason, not applicable) and the log.
- **Wrapper**: a piece of the app that only a real device, browser or network can exercise, each with the integration
  test that covers it (listed in the plan, as the constitution requires).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A full run (device and web) completes in under 10 minutes on the development machine with the emulator
  already booted, and in under 15 minutes from a cold emulator.
- **SC-002**: 100 % of the parts the transition clause lists have at least one integration test; no part of the app is
  documented as verified only by hand afterwards.
- **SC-003**: Breaking any one covered wrapper or parser on purpose makes the run fail in 100 % of the tried cases
  (one deliberate break per covered part).
- **SC-004**: A merge into `develop` or `main` never completes with a failing or not-run integration test.
- **SC-005**: The checks this feature adds to the regular full check (the tests of the command and of the merge hook)
  finish within 20 seconds together on the development machine, so the regular check stays as fast as before within
  that margin; the integration tests themselves stay out of it.

## Assumptions

- The Android emulator image, the SDK and the emulator script from earlier work are the device; no physical phone is
  needed (the device script stays for manual debugging).
- The integration test support comes with the Flutter SDK, so no third-party package is needed for the device run; the
  browser run needs a Chrome browser and its matching driver on the development machine, which the owner installs when
  the command names them.
- The real services used are the ones the app already uses, public and without keys; their rate limits are far above
  what one run needs.
- Running before merges (not commits) is enough: merges are where work reaches `develop` and `main`.
- The merge hook uses the existing pattern (it already runs the full check before a merge commit); fast-forward merges
  are already turned off for `develop` and `main`.
- Quickstart walk-throughs stay as optional supplements; they are no longer the verification of anything.
