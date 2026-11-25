# Implementation Plan: Chart Drawings and Price Alerts

**Branch**: `009-chart-drawings-alerts` | **Date**: 2026-11-24 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/009-chart-drawings-alerts/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Horizontal lines and trend lines on the price pane, per symbol and shared by its intervals, each optionally carrying a
price alert that fires once or every time; alerts are told in the app and, while the app runs in the background, by a
system notification.

- **Drawings**: `Drawing` (sealed: `HorizontalLine`, `TrendLine`) with points as UTC moments and prices (D1), stored
  per symbol in `drawings.<SYMBOL>` with the alert inside (D2). A pure `ChartFrame` maps price ↔ y and moment ↔ x for
  painting and gestures alike (D3). `CandleChart` gains a tool mode, selection and moving; without a tool gestures are
  unchanged (D4). Controls in a row on the chart page (D5).
- **Alerts**: pure `alertLevel()` / `evaluateAlert()` (D6). An app-wide `AlertMonitor` owned by `FinChartApp` keeps one
  live price subscription for the symbols with waiting alerts, never paused when the app is hidden (D7), and delivers
  each firing once: a `SnackBar` in front, a system notification in the background (D8). The persisted watched side
  covers starts and reconnects (D9). An alert list page `/alerts` (D10).
- **Notifications** (D8, owner decision at design confirmation, revised in T002): `flutter_local_notifications` on
  Android and, since its version 23 supports it, on the web too (no Kotlin and no browser code of our own).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`;
**`flutter_local_notifications`** 23.0.4 is added (third party, notifications and the Android 13 permission; chosen
by the owner for its handling of Android versions and devices; used on the web too, revised in T002, so `web` stays
transitive). Android: `compileSdk = 37`, core library desugaring (`desugar_jdk_libs` 2.1.4), `multiDexEnabled`.
Constitution IV: the reason is stated here and in research D8

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; new keys `drawings.<SYMBOL>` (D2)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check); the native
notification code by hand (quickstart steps 8–9)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**:
- 50 drawings on a symbol add no visible cost to panning and zooming (SC-002; measured: at most 2 ms more per `paint`
  than without drawings, T022a): at most 50 line segments and labels per
  frame, no allocation-heavy work in `paint`.
- An alert is evaluated per live price in O(number of alerts of that symbol); delivery within 2 s in front (SC-004).

**Constraints**:
- Public Binance market data only; alerts use the miniTicker stream of 005.
- No server: nothing is delivered while the app is closed (spec Q1).
- Background delivery is best effort: Android may restrict a background app; a hidden browser tab may be throttled.
- Existing chart gestures, indicators, views (007) and the watchlist (008) unchanged.

**Scale/Scope**:
- New: `lib/models/drawing.dart`, `lib/models/alert.dart`, `lib/widgets/chart_frame.dart`,
  `lib/state/alert_monitor.dart`, `lib/data/alert_notifier.dart` (+ `_plugin` implementation and `_web` / `_io`
  platform selectors),
  `lib/screens/alerts_screen.dart`.
- Changed: `CandleChart` / `CandleChartPainter`, `ChartScreen`, `WatchlistScreen` (bell button), `AppState`,
  `SettingsStore`, `FinChartApp` (stateful, owns the monitor), `AppRoute` (`AlertsRoute`), `util/format.dart`
  (`snapPrice`), `AppStrings` and both languages, `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`,
  Android build settings the plugin requires; tests and `test/support/` (fake notifier).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec with three owner clarifications on `009-chart-drawings-alerts`, Design Delta below; confirmation pending (workflow step 5) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: geometry, levels, evaluation, ids, snapping and JSON are pure; `AlertMonitor` tested with fake streams, a fake notifier and an injected clock; the native notification code (not reachable by `flutter test`) has manual steps in quickstart |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: `CandleChart` and `FinChartApp` keep their existing parameters (new ones optional), so existing tests are unchanged; the painter's range rule is kept and covered by `ChartFrame` tests |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | pass: `flutter_local_notifications` added with a stated reason (owner decision: Android version and device handling; an own channel was the alternative, research D8); used on the web too, so `web` stays transitive (revised in T002) |

Post-design re-check (after Phase 1): unchanged, all pass. The `pubspec.lock` report shows
`flutter_local_notifications` with its dependencies added (revised in T002: `web` is no longer made direct).

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/005-live-updates/` (live streams, pausing),
`specs/007-per-symbol-settings/` (per-symbol keys, `RememberedView` time anchoring, mutator rules),
`specs/008-watchlist-sort-groups/` (watchlist screen, `PriceFeed`), `specs/legacy/pane-order.md` (`PaneLayout`).

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `FinChartApp` (stateless) builds pages; `ChartScreen` → `CandleChart` (pan, zoom, crosshair); live prices only in `PriceFeed` (watchlist, paused when hidden) and `CandleFeed` | `FinChartApp` (stateful) owns an `AlertMonitor` (own live subscription, not paused) and an `AlertNotifier`; `ChartScreen` has drawing controls; `CandleChart` draws and edits drawings via `ChartFrame`; new `AlertsScreen` | new `drawing.dart`, `alert.dart`, `chart_frame.dart`, `alert_monitor.dart`, `alert_notifier*.dart`, `alerts_screen.dart`; changed `app.dart`, `app_routes.dart`, `candle_chart.dart`, `chart_screen.dart`, `watchlist_screen.dart`, `app_state.dart`, `settings_store.dart`, `format.dart`, `lib/l10n/*`, `AndroidManifest.xml`, Android Gradle settings, `pubspec.yaml` |
| Flows | Startup: load settings, watchlist prices; chart: load candles + live; painting computes the price range inside the painter | Startup also loads `drawings.*` and starts the monitor on the symbols with waiting alerts; new flows "Placing and moving a drawing" and "An alert fires (in front / hidden)"; painter and gestures share `ChartFrame` | updated "Startup" and "Painting the chart"; two new sequences in `architecture.md` |
| Classes | `CandleChart(candles, overlays, bands, subPanes, ...)`; `AppState` without drawings; `AppRoute` = Home / Chart | `CandleChart` + `drawings`, `tool`, `selectedDrawingId`, `interval`, `onPlace` / `onSelect` / `onMove`; `AppState` + drawing and alert members; `AlertsRoute`; new `Drawing`, `HorizontalLine`, `TrendLine`, `ChartPoint`, `Alert`, `AlertRepeat`, `AlertState`, `AlertSide`, `ChartFrame`, `DrawingTool`, `AlertMonitor`, `AlertFiring`, `AlertNotifier`, `NotificationPermission` | see [contracts/drawings-alerts.md](contracts/drawings-alerts.md) |
| Stored data | 007 keys, 008 keys, `watchlist`, `language` | new `drawings.<SYMBOL>` (versioned JSON, alert inside) | `SettingsStore.loadDrawings()` / `saveDrawings()`; no existing key changes |

**Conflicts with the current design**: one, justified. 005 established that live data stops while the app is hidden
(both feeds pause). The `AlertMonitor` deliberately keeps its own subscription in the background, because background
delivery is the owner's choice (Q1 = B); the watchlist and chart feeds keep pausing. `architecture.md` records the
exception.

**`specs/architecture.md` update required**: yes. Sections to update:
- Component diagram: `AlertMonitor`, `AlertNotifier` (web / `flutter_local_notifications`), `AlertsScreen`, `ChartFrame`, the new
  models, `FinChartApp` as owner.
- Main flows: startup with drawings and the monitor; new "Placing and moving a drawing", "An alert fires"; painting
  with `ChartFrame`.
- Class diagrams: `CandleChart`, `ChartScreen`, `AppState`, `SettingsStore`, `FinChartApp`, `AppRoute`, the new classes.
- Stored Data: `drawings.<SYMBOL>`.
- Decision Log: an entry for 009, including the background exception to 005's pausing.

## Project Structure

### Documentation (this feature)

```text
specs/009-chart-drawings-alerts/
├── plan.md              # This file
├── research.md          # Phase 0 (D1–D12)
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/
│   └── drawings-alerts.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── app.dart                         # FinChartApp: stateful, owns AlertMonitor, scaffoldMessengerKey, lifecycle
├── routing/app_routes.dart          # + AlertsRoute (/alerts)
├── models/
│   ├── drawing.dart                 # new: ChartPoint, Drawing (HorizontalLine, TrendLine), nextDrawingId, JSON
│   └── alert.dart                   # new: Alert, AlertRepeat, AlertState, AlertSide, alertLevel, evaluateAlert
├── data/
│   ├── settings_store.dart          # + loadDrawings / saveDrawings
│   ├── alert_notifier.dart          # new: interface + platformAlertNotifier() (conditional import)
│   ├── alert_notifier_plugin.dart   # new: flutter_local_notifications (web and Android)
│   ├── alert_notifier_web.dart      # new: platform selector, always the plugin
│   └── alert_notifier_io.dart       # new: platform selector, the plugin on Android, unsupported elsewhere
├── state/
│   ├── app_state.dart               # + drawings and alert mutators
│   └── alert_monitor.dart           # new
├── screens/
│   ├── chart_screen.dart            # drawing controls, alert sheet, bell button
│   ├── watchlist_screen.dart        # bell button
│   └── alerts_screen.dart           # new
├── widgets/
│   ├── chart_frame.dart             # new: pure geometry + hitDrawing
│   └── candle_chart.dart            # drawings, tool, selection, moving; painter uses ChartFrame
├── util/format.dart                 # + snapPrice
└── l10n/                            # new members in both languages

android/app/src/main/
├── AndroidManifest.xml              # + POST_NOTIFICATIONS
└── (android/app/build.gradle*: settings the plugin requires, e.g. core library desugaring)

test/
├── models/drawing_test.dart, alert_test.dart
├── widget/chart_frame_test.dart, candle_chart_paint_test.dart (SC-002), app_flow_test.dart (groups drawings, trend lines, alerts)
├── data/settings_store_test.dart
├── state/app_state_test.dart, alert_monitor_test.dart
├── routing/app_routes_test.dart (AlertsRoute parse and location)
└── support/fake_alert_notifier.dart
```

**Structure Decision**: single Flutter project as before; no native or browser code of our own (notifications through
`flutter_local_notifications`).

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations. The one design conflict (alerts live while hidden) is recorded in the Design Delta.
