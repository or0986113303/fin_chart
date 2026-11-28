# Automated Integration Tests (legacy design format)

- Date: 2026-11-27
- Branch: `014-integration-tests`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Constitution 2.0.0 forbids verifying anything only by hand. Three things are still verified by hand: system
notifications (Android and browser), the real market and on-chain services, and the app as a whole on a device and in
a browser. The owner wants them tested automatically on the Android emulator and in a headless browser, before every
merge into `develop` and `main`, against the real services.

## Requirements and Constraints

- One command runs everything; it boots the emulator if needed, reports pass / fail per test and keeps a log; it names
  missing setup and installs nothing.
- Merges into `develop` / `main` run it and are cancelled on failure; commits do not.
- Tests: notification shown and listed by the system, permission read and requested; candles, prices, day opens, live
  candle and price; on-chain catalog and history; the app reaches a watchlist with prices and a chart with candles.
- Web: same where it applies; platform-only tests are "not applicable", never "passed".
- A test that cannot do its work fails (no network, permission, device or browser).
- The command's logic and the hook are themselves tested automatically.
- Constraints: WSL with the emulator under WSLg; no third-party packages without reason (Constitution IV); no bypass
  of checks (Constitution III); the regular check stays fast and offline.

## Options

### Test framework

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Flutter SDK `integration_test` (`flutter test -d emulator`; `flutter drive` for the web) | in the SDK, same `WidgetTester` API as the widget tests, real plugins | cannot tap system dialogs (permission prompt) or read the notification shade |
| B | A third-party driver that also automates native UI | taps the permission dialog, opens the shade | new dependency and native runner, more setup on WSL |
| C | Shell + `adb` UI automation (`uiautomator dump`, `input tap`) around a debug build | no Dart dependency | brittle coordinates, no access to app state, hard to assert values |

**Choice**: A. The permission dialog is avoided by granting with `adb shell pm grant` from the command, and shown
notifications are read through the notification plugin's own query for active notifications.

### Where the command lives

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | A bash script next to `emulator.sh`, with fake-tool tests | same pattern as the emulator and device scripts | bash logic grows (process control of emulator, driver) |
| B | A Dart program under `tool/` | unit-testable in Dart | process control and `adb` handling are awkward; another style |

**Choice**: A.

### When it runs

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | In the `pre-merge-commit` path for `develop` / `main` | automatic where work lands | a merge takes minutes; a merge started from a GUI waits |
| B | A scheduled run (nightly) | no wait on merges | failures found after the merge |

**Choice**: A (the owner's decision).

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph tooling["development tooling"]
    cmd["scripts/integration_test.sh"]:::new
    cmdTest["scripts/test_integration_test.sh<br/>fake flutter / adb / chrome"]:::new
    hookTest["hook tests<br/>throwaway repositories"]:::new
    emu["scripts/emulator.sh --wait"]
    check["scripts/check.sh"]:::changed
    hook["git pre-commit / pre-merge-commit"]:::changed
  end
  subgraph itests["integration_test/"]
    dev["device entry"]:::new
    web["web entry"]:::new
    groups["groups: notifications, market, on-chain, app"]:::new
  end
  subgraph app["app code under test"]
    notif["PluginAlertNotifier"]:::changed
    bin["BinanceRepository + LiveConnection"]
    cm["CoinMetricsRepository"]
    fin["FinChartApp"]
  end
  emulator[("Android emulator (WSLg)")]
  chrome[("headless Chrome + chromedriver")]
  services[("Binance, Coin Metrics")]

  hook --> check
  hook -- "merge into develop / main" --> cmd
  check --> cmdTest
  check --> hookTest
  cmdTest -. fakes .-> cmd
  cmd --> emu --> emulator
  cmd -- "pm grant POST_NOTIFICATIONS" --> emulator
  cmd -- "flutter test" --> dev
  cmd -- "flutter drive" --> web
  cmd --> chrome
  dev --> groups
  web --> groups
  groups --> notif
  groups --> bin
  groups --> cm
  groups --> fin
  bin --> services
  cm --> services
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  M["git merge into develop / main"] --> S["session log check (develop)"]
  S --> C["scripts/check.sh"]
  C -- fail --> X["merge cancelled"]
  C -- pass --> P{"prerequisites present?<br/>SDK, AVD, Chrome, driver"}
  P -- no --> X2["merge cancelled, missing parts and fixes listed"]
  P -- yes --> E{"emulator running?"}
  E -- no --> B["boot and wait (time limit)"]
  B -- timeout --> X3["merge cancelled, emulator log"]
  E -- yes --> D
  B --> D["device run: install, grant permission, tests"]
  D --> W["web run: chromedriver, flutter drive headless"]
  W --> R{"all applicable tests passed?"}
  R -- no --> X4["merge cancelled, failing tests named"]
  R -- yes --> OK["merge commit created"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class AlertNotifier {
    <<interface>>
    +permission() Future
    +requestPermission() Future
    +show(title, body, channelName) Future
  }
  class PluginAlertNotifier {
    +channelId String
  }
  class NotifierGroups {
    +deviceTests()
    +webTests()
  }
  class MarketGroups
  class OnChainGroups
  class AppGroups
  AlertNotifier <|.. PluginAlertNotifier
  NotifierGroups ..> PluginAlertNotifier : show, read back
  MarketGroups ..> BinanceRepository
  OnChainGroups ..> CoinMetricsRepository
  AppGroups ..> FinChartApp
```

### Data and persistence

None in the app. The tests run on the same emulator and with the same application id as the debug app the owner uses
for F5; they reinstall the app and reset its settings (see Open Items).

## Impact on Existing Code

- `lib/data/alert_notifier_plugin.dart`: the channel id becomes injectable so a test can prove the channel check; its
  "verified by hand" comment points to the tests.
- `pubspec.yaml`: dev dependencies from the SDK.
- `dev_config/git/hooks/pre-commit`: the integration step for merges.
- `scripts/check.sh`: runs the command's tests and the hook tests.
- Documents: constitution transition clause, `CLAUDE.md`, `specs/architecture.md`, older quickstarts.

## Test Plan

- Unit tests: none in `test/` beyond what exists (the new code is shell and integration tests).
- Script tests: fake tools for prerequisites (each missing part named), emulator reuse vs boot, timeout, summary
  parsing, exit codes, chromedriver always stopped.
- Hook tests: throwaway repositories: merge into `develop` with a failing / passing fake integration command, merge
  elsewhere, plain commit.
- Integration tests: as listed in Requirements, each with a check that can fail (a title never shown is absent).

## Open Items

- The integration tests reset the app's settings on the emulator the owner also debugs on: the owner's watchlist and
  drawings there are lost on every merge. Options: a separate AVD for tests, or a flavor with its own application id.
- A merge started from the VS Code Source Control view waits minutes for the hook; does the GUI time out?
- Two runs at once (a merge while a run is going) would share the emulator; serialise with a lock file?
- How to grant browser notification permission in headless Chrome without a person.
- Leftover notifications from failed runs: cancel all at the start, not only at the end.

## Decision Log

Where the implementation differs from this design, and why.

- `--no-uninstall` and an owner-data guard (exit 7) instead of relying on a reinstall: `flutter test` uninstalls the
  app after integration tests by default, which deleted the owner's data in the first spike (T006).
- `scripts/integration_chrome.sh` (not in this design): `flutter drive` starts Chrome with `--disable-notifications`,
  so the browser notification group needs a wrapper that drops the flag (T027).
- Every case is a `testWidgets` and the web summary travels as report data: the browser binding records only widget
  tests, so a failing plain test went unreported (T027).
- The emulator renders with `-gpu host` under WSL: `swiftshader_indirect` crashed while drawing charts (T024).
- Processes started by a run never inherit the lock (found by T033): the emulator the script started kept the lock
  and blocked the next run.
- The web day-opens bug the run found was fixed in the app by its own feature (015), not worked around here.
