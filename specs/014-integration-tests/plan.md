# Implementation Plan: Automated Integration Tests

**Branch**: `014-integration-tests` | **Date**: 2026-11-27 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/014-integration-tests/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Constitution 2.0.0 requires every requirement to be verified automatically and code that `flutter test` cannot reach
to be covered by integration tests. This feature adds them: `integration_test` / `flutter_driver` from the SDK (D1), one
entry per platform with shared groups and a manifest that makes "not applicable" explicit (D2), and
`scripts/integration_test.sh`, shaped like the emulator script (prerequisites named, nothing installed, fake-tool
tests in `scripts/check.sh`, D3). The device run grants the notification permission itself and reads shown
notifications back from the system (D4, D5); the web run uses headless Chrome with a localhost-only notification
policy and reads notifications from the service worker (D6). Real Binance and Coin Metrics services are exercised
through the app's repositories with plausibility checks and negative controls (D7), and the whole app is started
against them (D8). The merge hook runs the script after `scripts/check.sh` on merges into `develop` and `main`, tested
in throwaway repositories (D9). The constitution's transition clause and every "verified by hand" note are closed
(D10). The tests keep the owner's data on the shared emulator untouched with their own preference prefix (D12), and
one run holds a lock at a time (D13); both came from the legacy design. Three decisions are confirmed by a spike first
(D4, D6, D11).

## Technical Context

**Language/Version**: Dart 3 / Flutter 3.50.0 (stable), bash for the scripts

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`,
`flutter_local_notifications`, `characters`; new dev dependencies `integration_test` and `flutter_driver`, both from the
Flutter SDK (D1); no third-party package. External tools (not packages): Google Chrome and the matching chromedriver
for the web run (D6), installed by the owner when `--check` names them.

**Storage**: N/A (no new key; the device tests clear the app's own `SharedPreferences` on the emulator)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check + script tests,
now also `scripts/test_integration_test.sh` and `scripts/test_git_hooks.sh`); new `scripts/integration_test.sh`
(device and web), run by the merge hook

**Target Platform**: Android (emulator `Pixel_API_36`, API 36) and Web (headless Chrome)

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: full run < 10 min with a booted emulator, < 15 min cold, enforced by the script (SC-001, D11);
the checks added to `scripts/check.sh` within 20 s together, enforced by `check.sh` (SC-005)

**Constraints**: real public services without keys (Binance REST and WebSocket, Coin Metrics Community API); no
automatic installs; no bypass of any check (Constitution III); the emulator runs under WSLg

**Scale/Scope**: 1 changed `lib/` file (`alert_notifier_plugin.dart`: channel id parameter, comment); new
`integration_test/` (2 entries, 5 group files + manifest + web bindings), `test_driver/integration_test.dart`, 3 new
scripts (`integration_test.sh`, `test_integration_test.sh`, `test_git_hooks.sh`), changed `pre-commit` hook and
`check.sh`, `pubspec.yaml` dev dependencies; documents (constitution clause, `CLAUDE.md`, `architecture.md`, three
older quickstarts, the plan template's gate II)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `014-integration-tests`; Design Delta below is complete; design confirmed by the user before implementation | pass so far (scope questions answered by the owner on 2026-11-27; confirmation pending after the dual design documents) |
| II. Testability First | Every requirement verified by an automated test; wrappers listed with their integration test | pass: wrappers in data-model.md "Wrapper" with their groups; the script and the hook are verified by fake-tool and throwaway-repository tests in `scripts/check.sh`; the integration tests verify the wrappers; negative controls show the assertions can fail (SC-003); no manual-only step (quickstart is setup and reading only) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: only additions; `check.sh` gains steps; the hook gains a step with no skip variable; `analysis_options.yaml` unchanged (the new folders are analyzed) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass: `integration_test` and `flutter_driver` are SDK packages (D1); `package:web` avoided with `dart:js_interop` (D6); Chrome and chromedriver are tools, not dependencies |

Post-design re-check (after Phase 1): unchanged, all pass. Spike risk: if D4 or D6 fails, the fallback in research.md
is used or the owner decides; no gate changes.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Design Principles, component diagram "development checks", Decision
Log), `.specify/memory/constitution.md` 2.0.0 (Principle II, Development Workflow transition clause),
`specs/009-chart-drawings-alerts/` (notifier D8, quickstart steps 8–9), `specs/005-live-updates/` (`LiveConnection`),
`specs/012-mvrv-zscore/` (repository, quickstart), `specs/004-dev-guardrails/` and `specs/010-dart-edit-order-guard/`
(hooks and their tests), `scripts/emulator.sh` and its tests

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | development checks: `check.sh` (analyzer, tests, language check, script tests), emulator and device scripts, git hooks (pre-commit runs `check.sh`, session log on merges); notifier and real services verified by hand | `scripts/integration_test.sh` (device + web runs), `integration_test/` entries and groups, `test_driver/`, script tests for it and for the git hooks; the pre-commit hook runs the integration script on merges into `develop` / `main` | new `scripts/integration_test.sh`, `scripts/test_integration_test.sh`, `scripts/test_git_hooks.sh`, `integration_test/**`, `test_driver/integration_test.dart`; changed `dev_config/git/hooks/pre-commit`, `scripts/check.sh`, `pubspec.yaml` |
| Flows | commit → `check.sh`; merge → session log check → `check.sh` | merge into `develop` / `main` → session log check (develop) → `check.sh` → `integration_test.sh` (emulator → device run → chromedriver → web run → summary); normal commits unchanged | hook and script flows in contracts/integration-run.md |
| Classes | `PluginAlertNotifier` with a static `channelId` | `channelId` constructor parameter (default `defaultChannelId = 'price_alerts'`); test-only `IntegrationGroup` / `TestPlatform` in `integration_test/src/manifest.dart` | `lib/data/alert_notifier_plugin.dart` (and its one use of `channelId`, if any outside) |
| Stored data | — | none | none |

**Conflicts with the current design**: none. The constitution's transition clause is closed by this feature as the
clause itself says (D10).

**`specs/architecture.md` update required**: yes — Design Principles (a row for automated verification with
integration tests), component diagram "development checks" (integration script, entries, hook step, script tests),
Decision Log.

## Project Structure

### Documentation (this feature)

```text
specs/014-integration-tests/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── integration-run.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/data/
└── alert_notifier_plugin.dart      # channelId parameter; comment names the covering groups

integration_test/
├── device_test.dart                # Android entry: notifier-device, market, onchain, app
├── web_test.dart                   # web entry: notifier-web, market, onchain, app
└── src/
    ├── manifest.dart               # IntegrationGroup, TestPlatform, integrationGroups, n/a lines
    ├── notifier_groups.dart        # device (active notifications) and web variants
    ├── web_notifications.dart      # dart:js_interop: serviceWorker.ready.getNotifications()
    ├── market_groups.dart          # BinanceRepository, LiveConnection, negative controls
    ├── onchain_groups.dart         # CoinMetricsRepository, mvrvZScore, negative control
    └── app_groups.dart             # FinChartApp against the real services

test_driver/
└── integration_test.dart           # integrationDriver() for flutter drive (web)

test/
├── data/alert_notifier_plugin_test.dart   # channelId default and parameter
└── tool/integration_manifest_test.dart    # manifest rules, wrapper coverage, no "by hand" notes (SC-002)

scripts/
├── integration_test.sh             # the command (contracts/integration-run.md)
├── test_integration_test.sh        # fake flutter / adb / chrome / chromedriver / emulator script
├── test_git_hooks.sh               # throwaway repositories, fake check and integration scripts
└── check.sh                        # runs the two new script tests

dev_config/git/hooks/
└── pre-commit                      # integration script after check.sh on merges into develop / main

pubspec.yaml                        # dev_dependencies: integration_test, flutter_driver (sdk: flutter)
```

**Structure Decision**: integration tests may import `test/support/` (for example `FakeRepository` in the smoke test);
`test/` imports `integration_test/` only in the manifest test. Tests that need a device or browser live in
`integration_test/` (the Flutter convention, never
run by `scripts/test.sh`); shell logic stays in `scripts/` with fake-tool tests like the emulator and device scripts;
the only app change is the notifier's channel id parameter.

## Complexity Tracking

No violations.
