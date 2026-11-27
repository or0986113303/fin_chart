# Research: Automated Integration Tests

Facts measured on the development machine on 2026-11-27 (before planning):

- Flutter 3.50.0 (stable, 2026-11-09); application id `com.example.fin_chart`.
- `scripts/emulator.sh --dry-run`: platform `wsl`, emulator `~/Android/Sdk/emulator/emulator`, AVD `Pixel_API_36`
  (API 36, so `POST_NOTIFICATIONS` is a runtime permission), started with `-gpu swiftshader_indirect` under WSLg.
- No Chrome, Chromium or chromedriver installed in WSL.
- `flutter_local_notifications` 23 (direct dependency since 009); `PluginAlertNotifier` is the only wrapper whose code
  `flutter test` never runs (`lib/data/alert_notifier_plugin.dart`: "verified by hand (quickstart steps 8–9)").
- `pre-merge-commit` execs `pre-commit`, which runs `check_session_log.sh` for merges and then `scripts/check.sh`;
  the git hooks have no tests of their own yet.

Items marked **(spike)** are confirmed by the first implementation task on the real emulator and browser before any
other task depends on them; a spike result that contradicts a decision goes back to the owner before work continues.

## Decision 1: `integration_test` and `flutter_driver` from the Flutter SDK

**Decision**: add `integration_test: {sdk: flutter}` and `flutter_driver: {sdk: flutter}` as dev dependencies. The
device run uses `flutter test <entry> -d <emulator>`; the web run uses `flutter drive` with the standard
`test_driver/integration_test.dart` (`integrationDriver()`), because `flutter test` cannot target a browser.

**Rationale**: both ship with the SDK and are maintained by the Flutter team (Constitution IV: no third-party package);
they run the app's real `main` code paths with `WidgetTester`, so the existing widget-test skills and helpers apply.

**Alternatives considered**: Patrol (taps system dialogs and the notification shade, but a third-party package and
native test runner); raw `adb` + UiAutomator scripts (no Dart, no `WidgetTester`, brittle); a separate desktop harness
(not a target platform).

## Decision 2: One entry file per platform, groups shared

**Decision**: `integration_test/device_test.dart` (Android) and `integration_test/web_test.dart` (web) each call the
shared groups in `integration_test/src/` that apply to their platform: `notifier_groups.dart` (device and web
variants), `market_groups.dart`, `onchain_groups.dart`, `app_groups.dart`. Each entry prints one line per group of the
other platform: `[n/a] <group>: <reason>` (FR-010), and the manifest of groups and platforms is a const list in
`integration_test/src/manifest.dart`, so the summary can tell "not applicable" from "missing".

**Rationale**: every entry file costs one build and one install (about a minute each); one entry per platform keeps a
run to two builds (SC-001). A const manifest makes "not applicable" explicit instead of silent.

**Alternatives considered**: one file per topic (four builds per platform); tags with `--exclude-tags` (works for
`flutter test` but not for `flutter drive`).

## Decision 3: `scripts/integration_test.sh`, shaped like the emulator script

**Decision**: a bash script with `--device-only`, `--web-only`, `--check` (prerequisites only) and `--list` (the
manifest); steps: prerequisites (all reported at once, exit 3) → `scripts/emulator.sh --wait` (reuses a running
emulator, leaves a started one running) → device run → chromedriver on a free port → web run → chromedriver stopped →
summary. Output: `.dev/logs/integration-latest.log` (full), `integration-latest.status` (exit code) and the summary on
stdout (`[pass]`, `[FAIL] <test>: <reason>`, `[n/a]`). Exit codes: 0 passed, 1 a test failed, 2 usage, 3 prerequisites
missing, 4 the emulator did not boot. Every external tool is found through an overridable variable
(`FIN_CHART_FLUTTER`, `FIN_CHART_ADB`, `FIN_CHART_CHROME`, `FIN_CHART_CHROMEDRIVER`, `FIN_CHART_EMULATOR_SCRIPT`), so
`scripts/test_integration_test.sh` drives it with fakes like `test_emulator.sh` does; that test runs in
`scripts/check.sh` (FR-004) with its log `integration-script-tests-latest.log`.

**Rationale**: the owner already knows the emulator and device scripts (names the fix, installs nothing, fake-tool
tests); the same shape keeps it testable without a device.

**Alternatives considered**: a Dart program under `tool/` (testable in Dart, but process control of the emulator,
adb and chromedriver is simpler in bash and matches the other scripts); running it from VS Code tasks only (not
automatic).

## Decision 4: Notification permission on the emulator granted by the script **(spike)**

**Decision**: while `flutter test` installs and starts the test app, the script polls
`adb shell pm list packages com.example.fin_chart` and runs `adb shell pm grant com.example.fin_chart
android.permission.POST_NOTIFICATIONS` as soon as the package exists; the notification group first waits (at most
30 s) until `permission()` reports `granted`, then checks `requestPermission()` returns `granted` without a dialog.

**Rationale**: `integration_test` cannot tap the system permission dialog. Granting does not kill the app (revoking
does), and `flutter test` reinstalls with `-r`, which keeps runtime permissions, so later runs start granted. The
states "not asked" and "denied" stay covered by the fake notifier in widget tests; the device test proves the wrapper
reads the real state and that a request on a granted app needs no dialog.

**Alternatives considered**: `flutter drive --use-application-binary` with a prebuilt APK granted before the run
(two extra build steps); revoking to test "denied" (kills the test process); a third-party tester that taps dialogs
(D1).

**Spike result (T006, 2026-11-27)**: the poller granted after its first poll (the owner's app was installed); the
assumption that `flutter test` keeps the install was wrong: it uninstalls afterwards by default (see D12). Second run
with `--no-uninstall`: the grant given before the install survived the reinstall (`granted=true` afterwards), the app
stayed installed and the owner's `flutter.` entries were unchanged. Confirmed.

Side effects the owner accepts by running the integration tests (documented in `CLAUDE.md` by T039): after a run the
installed app on the emulator is the test build (the next F5 reinstalls the app build, keeping the data), and the
notification permission stays granted. After the spike the emulator was put back to its state before (app build
reinstalled, permission revoked as it was).

## Decision 5: Shown notifications read back from the system

**Decision**: the device group shows a notification through `PluginAlertNotifier(plugin: p)` and reads
`p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!.getActiveNotifications()`: one
entry with `channelId == PluginAlertNotifier.channelId` and the test's unique title; it starts and ends with
`cancelAll()`, so a notification left by a failed run never counts.
Negative control (SC-003): a title never shown is not listed, and a notifier given a different channel id
(constructor parameter added for the test) is reported on that other channel, proving the check sees the channel.

**Rationale**: the system's list of active notifications is the closest automatic observation of "the owner sees a
notification" without screenshots; the negative controls show the assertion can fail.

**Alternatives considered**: screenshots of the shade (needs UI automation); trusting `show()` to return (proves
nothing about the channel).

## Decision 6: Browser notifications in headless Chrome **(spike)**

**Decision**: Chrome and its matching chromedriver are prerequisites (named by `--check` with the install commands;
the major versions must match). Notification permission for the local test server comes from a Chrome policy file
`/etc/opt/chrome/policies/managed/fin_chart_tests.json` with `{"NotificationsAllowedForUrls": ["http://localhost:*"]}`
(one-time `sudo` by the owner, named by `--check`; it allows only localhost). The web group shows a notification
through the wrapper and reads it back with `ServiceWorkerRegistration.getNotifications()` through a few
`dart:js_interop` bindings in `integration_test/src/web_notifications.dart` (no `package:web` dependency).

**Rationale**: headless Chrome has no permission prompt to answer; a policy limited to localhost grants it without
changing the app. `flutter_local_notifications` on the web shows notifications through its service worker, so the
registration lists them.

**Alternatives considered**: `Browser.grantPermissions` over the DevTools protocol (needs the driver's session id,
which `integrationDriver()` does not expose); `--web-browser-flag` switches (none grants notifications); a direct
`web` package dependency (not needed for three calls). If the spike finds the policy ignored in headless mode, the
fallback is a headed Chrome under WSLg (`--no-headless`), which still needs no person.

**Spike result (T027, 2026-11-27)**: three findings, each confirmed by a temporary diagnostic test (removed):

- `flutter drive` starts Chrome with a hard-coded `--disable-notifications`
  (`flutter_tools/lib/src/drive/web_driver_service.dart`), so `window.Notification` is undefined and the wrapper
  reports `unsupported`, headless or headed. Not an app bug (the owner's manual check of 009 used a normal Chrome).
  Fix in the test setup only: `flutter drive --chrome-binary` points at `scripts/integration_chrome.sh`, which drops
  that one flag and execs the real Chrome. With it, `Notification.permission` is `granted` from the localhost policy
  in headless mode and `initialize()` succeeds; the `dart:js_interop` bindings planned for T029 are not needed, the
  plugin's own `getActiveNotifications()` reads the service worker's notifications.
- In the browser, the integration binding records only widget tests in `results`, which is what the driver reports;
  a failing plain `test()` went unreported (the first spike run printed "All tests passed" with three failures).
  Every case now goes through `integrationTest()` (`integration_test/src/integration_case.dart`, a `testWidgets`), and
  the web entry sends one summary line per test as report data (`integration_test/src/report.dart`), printed by the
  driver because browser output never reaches `flutter drive`.
- A real app bug on the web: Binance answers a `ticker/tradingDay` chunk with an unknown symbol with 400 **without**
  CORS headers (the 200 answers have `access-control-allow-origin: *`), so the browser reports a network error, the
  app's per-symbol retry never starts and all day opens (changes) of the watchlist are missing on the web. Owner's
  decision (2026-11-27): fixed by its own bug-fix spec from `develop`; 014 is merged after it, the web `market` test is
  not weakened.

## Decision 7: Real services through the app's own repositories

**Decision**: `market_groups.dart` uses `BinanceRepository()`: `fetchCandles('BTCUSDT', '1d')` (≥ 100 candles,
ascending times, `low ≤ open, close ≤ high`, positive volume, `takerBuyVolume` present), `fetchPrices()` (contains
BTCUSDT and ETHUSDT, all positive), `fetchDayOpens(['BTCUSDT', 'ETHUSDT', 'NOSUCHUSDT'])` (two opens at today's 00:00
UTC, the unknown symbol skipped), `watchCandles('BTCUSDT', '1m')` and `watchPrices(['BTCUSDT'])` (a `LiveUpdate`
within 60 s each). `onchain_groups.dart` uses `CoinMetricsRepository()`: the catalog contains `btc` and `eth`;
`fetchMvrvDays('btc')` gives ≥ 5 000 ascending days and `mvrvZScore()` values for the last 30 days within −5…15.
Negative controls: a real response body with one field removed fails `parseKlines()` / `parseMvrvDays()`. Network
failures (`MarketDataException.network`) fail the test with a message starting `network:` (FR-010, edge case); a
repository pointed at an unreachable local address proves that classification in every run, so no step needs the
host taken offline.
Timeouts: 2 minutes per test, 60 s for a live event (FR-011).

**Rationale**: the repositories are the code under test; plausibility bounds survive changing markets; the known
quirk of `ticker/tradingDay` (one unknown symbol rejects a chunk) is exercised for real.

**Alternatives considered**: recorded responses (the owner chose real services); exact values (markets move).

## Decision 8: The app against the real services

**Decision**: `app_groups.dart` first calls `SharedPreferences.setPrefix('itest.')` (before any `getInstance()`, see
D12), clears the prefixed keys, pumps
`FinChartApp(state: loaded AppState, repository: BinanceRepository(), onChain: CoinMetricsRepository(), notifier:
PluginAlertNotifier())` and waits with a bounded `pump` loop (never `pumpAndSettle`, live streams keep frames coming)
for a BTCUSDT row with a price, taps it and waits for a `CandleChart` with candles; then turns on MVRV Z and waits for
a ready `MvrvPane`. Runs on both platforms.

**Rationale**: covers "the app as a whole" from the transition clause with the same keys the widget tests use.

**Alternatives considered**: launching the real `main()` (no handle on the state to clear first; the entry stays the
same code otherwise).

## Decision 9: Merge hook: integration tests after the full check

**Decision**: `pre-commit` keeps its order and, when the commit is a merge (`GIT_REFLOG_ACTION` merge or `MERGE_HEAD`,
as for the session log) on `develop` or `main`, runs `scripts/integration_test.sh` after `scripts/check.sh`; a non-zero
exit cancels the merge with the summary and the log path. Normal commits are unchanged (FR-005). There is no bypass
variable (Constitution III). `scripts/test_git_hooks.sh` (in `scripts/check.sh`) builds throwaway repositories with the
hooks installed, `FIN_CHART_INTEGRATION_SCRIPT` and `FIN_CHART_CHECK_SCRIPT` pointing at fakes, and asserts: merge
into `develop` with failing fake → cancelled; passing → merged; merge into another branch → no integration run;
normal commit → no integration run; the session-log rule still applies.

**Rationale**: the hook already distinguishes merges; adding one step keeps one place for merge rules; fakes make the
hook testable in seconds (FR-013).

**Alternatives considered**: running only when wrappers changed (the owner chose every merge); a CI service (none in
this project).

## Decision 10: Closing the transition clause and the "by hand" notes

**Decision**: after the integration tests pass, `/speckit-constitution` replaces the Development Workflow transition
clause with "Integration tests run through `scripts/integration_test.sh` before every merge into `develop` and `main`"
(PATCH or MINOR, decided there); `alert_notifier_plugin.dart` and `quickstart.md` files of 009, 011 and 012 point to
the covering integration test; `CLAUDE.md` gets the command table rows, the log files and the new folders; the
`.vscode` launch configurations are unchanged.

**Rationale**: FR-012 and SC-002; the constitution itself named this feature as the one that closes the clause.

## Decision 11: Timing and budget **(spike)**

**Decision**: budget per run with a booted emulator: device build + install ≤ 3 min, device tests ≤ 3 min, web build
≤ 2 min, web tests ≤ 2 min (SC-001: < 10 min); cold boot adds ≤ 5 min (`FIN_CHART_BOOT_TIMEOUT` 300 s, < 15 min). The
spike records real numbers in `format-comparison.md`; if the budget fails, the owner decides before tests are added.

The script enforces the budget (SC-001 verified by every run, not by reading numbers): `FIN_CHART_RUN_BUDGET`
(default 600 s with a booted emulator) and `FIN_CHART_COLD_BUDGET` (default 900 s when the script started the
emulator). A run over budget ends with exit 6 and `[FAIL] budget: <measured> s > <budget> s`, even when every test
passed; the script test drives both cases with slow fakes. For SC-005, `scripts/check.sh` measures the two new script
test suites together and fails with `FAILED -> budget` above 20 s, so the regular check stays as fast as before within
that margin.

**Rationale**: the build dominates; two entries (D2) bound it.

**Spike result (T006, 2026-11-27, device part only)**: emulator ready in 10 s (snapshot boot); cold Gradle build 69 s,
install 1.2 s, cold run 76 s in all; warm run 50 s. Far inside the budget; the web part is measured in T027 / T033.
T011 through `scripts/integration_test.sh --device-only` with the emulator running and the build cached: 12 s.

## Decision 14: The emulator renders with `-gpu host` under WSL (found by T024)

**Decision**: `scripts/emulator.sh` starts the emulator under WSL with `-gpu host` instead of
`-gpu swiftshader_indirect` (owner's decision of 2026-11-27, which also approved changing the matching assertions of
`scripts/test_emulator.sh`); `specs/005-live-updates/contracts/emulator-script.md` is updated with it.

**Rationale**: with `swiftshader_indirect` the API 36 emulator's render thread died with signal 4 (`dmesg`:
"qemu-system-x86_64-headless: RenderThread: potentially unexpected fatal signal 4") while the `app` group drew the
chart; its log warns "Guest Angle is still unstable for API > 35". With `-gpu host` (WSLg's `llvmpipe`, still
software rendering) all 17 device tests passed in 85 s. The crash would also hit the owner's F5 debugging of charts.

**Alternatives considered**: `-gpu host` only for integration runs (a running emulator in the other mode would still
crash; the script would have to refuse it); an API 35 image (owner setup, and the app targets API 36).

## Decision 12: The owner's data on the emulator stays untouched (found by the legacy design)

**Decision**: the integration tests run with the same application id on the same emulator the owner debugs on (F5),
and `flutter test` reinstalls with `-r`, which keeps the app's data. Every integration group that touches settings
calls `SharedPreferences.setPrefix('itest.')` before the first `getInstance()` and clears only keys with that prefix,
so the owner's watchlist, drawings and setups (default prefix `flutter.`) are never read or changed. A test in the
`app` group asserts that a key written before the run under the default prefix is still there afterwards.

**Rationale**: `shared_preferences` supports a per-process prefix; it isolates the data without a second AVD, a
product flavor or changes in `android/`.

**Alternatives considered**: a separate AVD for tests (owner setup, double boot time); an `applicationIdSuffix` flavor
for integration builds (changes `android/app/build.gradle.kts`, and `flutter test` needs `--flavor`); backing up and
restoring the data (lost when a run is killed).

**Spike result (T006, 2026-11-27)**: the prefix worked (no `flutter.` key was touched by the test), but `flutter test`
**uninstalls the app after integration tests by default** (`--[no-]uninstall`, default on), which deleted the owner's
app data on the emulator (11 keys: watchlist, a group, setups and views). The data was restored from the backup taken
before the run (app reinstalled, file written back with `run-as`, byte-identical, the app showed it). Changes:

- the script always passes `--no-uninstall`; the app (the test build, until the owner's next F5 reinstalls the app
  build), its data and the notification permission stay;
- a data guard in the script: before the device run it saves the list and content of the `flutter.`-prefixed entries
  of `shared_prefs/FlutterSharedPreferences.xml` (through `adb exec-out run-as com.example.fin_chart cat …`) into
  `.dev/integration-owner-prefs.xml`; afterwards the package must still be installed and those entries unchanged,
  otherwise the run fails with exit 7 and prints the restore command for the saved copy. When the app is not installed
  before the run there is nothing to guard and the guard says so.

Neither design format foresaw the uninstall: the legacy design asked about the data but assumed a reinstall.

Found in T024 and added to the guard: when the device dropped off adb, the guard first reported the app as removed
(it could not list the package); it now waits up to `FIN_CHART_DEVICE_WAIT` (60 s) and otherwise reports the device
offline (still exit 7). The `app` group left its own `itest.` keys in the owner's file; it now clears them in a
tear-down, and the guard fails when any `itest.` key is left. The `app` group itself no longer writes a default-prefix
key to prove isolation (that would need `shared_preferences_platform_interface` as a direct dependency); the guard,
which reads the real file, is that proof.

## Decision 13: One run at a time

**Decision**: `scripts/integration_test.sh` holds `flock` on `.dev/integration.lock` for the whole run; a second run
waits up to 20 minutes and then fails with exit 5 ("another integration run is in progress"). The script test covers
both cases with a held lock.

**Rationale**: a merge started while a run is going would otherwise share the emulator, the app install and the
chromedriver port.

**Alternatives considered**: failing at once (a merge right after another would fail needlessly); no lock (flaky
results).

Note (legacy open item, no change): a merge started from VS Code's Source Control view runs the same hook and simply
waits for it; git hooks have no timeout, and the summary appears in the Git output channel.
