---

description: "Task list for 009-chart-drawings-alerts"
---

# Tasks: Chart Drawings and Price Alerts

**Input**: Design documents from `/specs/009-chart-drawings-alerts/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/drawings-alerts.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- **Skeleton first** (adopted from 007): each phase starts with a skeleton task that creates the classes and
  signatures its tests use. Plain data (fields, constructors, constants, enums, `copyWith`, `==`, `hashCode`) and
  texts are written for real; behaviour is `throw UnimplementedError()`. The skeleton leaves the whole project
  analyzable (`scripts/analyze.sh` reports zero issues) before any test is written.
- **One Edit per change that belongs together** (lesson of 008): an import goes in the same Edit as its first use, a
  definition in the same or an earlier Edit than its use; a change spanning distant places of one file is one Write.
- **Existing assertions keep their meaning**: `CandleChart(...)` and `FinChartApp(state:, repository:)` keep their
  current parameters (new ones are optional); the price range rule of the painter is unchanged. Review the assertion
  report at the end of each phase and explain every listed item.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

Abbreviations: **DM** = [data-model.md](data-model.md), **C** = [contracts/drawings-alerts.md](contracts/drawings-alerts.md),
**R** = [research.md](research.md) (D*n* = Decision *n*).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: the two packages of plan Technical Context, and the starting point.

- [X] T001 Run `scripts/check.sh` on the branch before any change and record the test count (baseline 569) in this
  task's line when done. Done 2026-11-25: all checks pass, 569 tests, zero analyzer issues.
- [X] T002 Add `web` (direct) and `flutter_local_notifications` to pubspec.yaml (`flutter pub add`, through
  `scripts/_env.sh` for the PATH); reasons are in R D8 (Constitution IV). Follow the plugin's Android setup guide for
  the resolved version: `android.permission.POST_NOTIFICATIONS` in android/app/src/main/AndroidManifest.xml and the
  Gradle settings it requires (for example core library desugaring in android/app/build.gradle*). Verify with
  `flutter build apk --debug`; record the resolved versions and every Android setting changed in this task's line.
  Done 2026-11-25: `flutter_local_notifications` 23.0.4 (with `_platform_interface` 13.0.0, `_web` 2.0.0, `_linux`
  9.0.0, `_windows` 4.0.1, `timezone` 0.11.2, `xml` 7.1.0, `petitparser` 7.1.0). It supports the web, so the owner
  chose it for the web too and `web` was removed again (stays transitive 1.1.2; R D8 revised). Android:
  `POST_NOTIFICATIONS` in the manifest; android/app/build.gradle.kts `compileSdk = 37` (plugin minimum; Gradle
  installed Android SDK Platform 37.0), `isCoreLibraryDesugaringEnabled = true`, `multiDexEnabled = true`,
  `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")`; AGP 9.3.1 already meets the 9.1.1 minimum.
  `flutter build apk --debug` succeeded.
- [X] T003 Run `scripts/check.sh`; review the lock file report (expected, revised in T002: the plugin and its
  dependencies added, `web` unchanged); on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass. Done 2026-11-25: all pass, 569 tests;
  lock report: 9 packages added (the plugin and its 5 platform parts, `dbus`, `petitparser`, `timezone`, `xml`), none
  changed, `web` unchanged.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: the drawing model, its storage and `ChartFrame`, used by every story.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T004 Skeleton per Phase Rules:
  - lib/models/alert.dart: enums `AlertRepeat`, `AlertState`, `AlertSide`; `Alert` with DM `Alert.repeat`,
    `Alert.state`, `Alert.watching`, `Alert.lastFired` (constructor, `Alert.on()`, `Alert.quietPeriod`, `copyWith`,
    `==`, `hashCode`);
    `toJson()` / `fromJson()` throwing (`alertLevel` / `evaluateAlert` come in US3);
  - lib/models/drawing.dart: `ChartPoint` with DM `ChartPoint.time`, `ChartPoint.price`; sealed `Drawing` with
    `HorizontalLine` and `TrendLine` (DM `Drawing.id`, `Drawing.alert`, `HorizontalLine.price`, `TrendLine.a`,
    `TrendLine.b`; constructors, `copyWith`, `==`, `hashCode`); `toJson()`, `Drawing.fromJson()`, `moveBy()`,
    `TrendLine.withEnd()` and `nextDrawingId()` throwing;
  - lib/widgets/chart_frame.dart: `ChartFrame` constructor with its inputs (candles, overlays, bands, viewport,
    size, `PaneLayout`, interval) and the members of DM "ChartFrame" throwing; `hitDrawing()` throwing (C "Pure
    functions");
  - lib/util/format.dart: `snapPrice()` throwing;
  - lib/data/settings_store.dart: `loadDrawings()` / `saveDrawings()` throwing (C "SettingsStore");
  - lib/state/app_state.dart: `drawingsFor`, `addDrawing`, `updateDrawing`, `removeDrawing` throwing (DM "AppState").

### Tests for the foundation

- [X] T005 [P] Unit tests in test/models/drawing_test.dart: JSON round trips of both types with and without an alert
  (DM "Stored data"); unreadable entries and unreadable alerts (the alert dropped, the line kept); `ChartPoint.price`
  ≤ 0 or not finite rejected; `TrendLine` points normalised so `a.time` ≤ `b.time`, equal times refused (DM
  `TrendLine.a` / `TrendLine.b`); `Drawing.id` form `d<n>` and `nextDrawingId()` (`d1` for none, one above the
  highest, gaps not reused); `moveBy()` / `withEnd()` move the right points and reset `Alert.watching` to null.
- [X] T006 [P] Unit tests in test/widget/chart_frame_test.dart: `lo` / `hi` equal today's painter rule for candles,
  overlays and band edges (6 % padding, flat range); `yOf` / `priceAt` round trip; `xOfIndex` equals today's `xOf`;
  `xOfTime` / `timeAt` round trip at candle starts, interpolated between them, extrapolated by the interval before the
  first and in the empty area after the newest candle (R D3); `hitDrawing()` within 12 px of a horizontal line, of a
  trend line body and of each end, the last drawn wins, nothing outside tolerance.
- [X] T007 [P] Unit tests in test/util/format_test.dart (group `snapPrice`): 2 / 4 / 6 decimals by level per R D11,
  agreeing with `formatPrice()`.
- [X] T008 [P] Store tests in test/data/settings_store_test.dart (group `drawings`): round trip per symbol; an empty list
  removes the key; unreadable key or other version → no drawings for that symbol, other symbols kept; unreadable entry
  skipped.
- [X] T009 [P] State tests in test/state/app_state_test.dart (group `drawings`): `addDrawing` assigns `nextDrawingId()`,
  appends, persists, notifies once; invalid drawing → `null`, nothing changes; `updateDrawing` by id, unknown id →
  `false`; `removeDrawing`; drawings are per symbol and survive `load()`; `resetSymbol()` and `removeSymbol()` leave
  them untouched.

### Implementation for the foundation

- [X] T010 [P] Implement lib/models/drawing.dart and the JSON of lib/models/alert.dart per DM "ChartPoint",
  "Drawing", "Alert" (fields `ChartPoint.time`, `ChartPoint.price`, `Drawing.id`, `Drawing.alert`,
  `HorizontalLine.price`, `TrendLine.a`, `TrendLine.b`, `Alert.repeat`, `Alert.state`, `Alert.watching`,
  `Alert.lastFired`) and R D1 / D2.
- [X] T011 [P] Implement lib/widgets/chart_frame.dart per DM "ChartFrame", R D3 and C `hitDrawing`.
- [X] T012 [P] Implement `snapPrice()` in lib/util/format.dart per R D11.
- [X] T013 Implement `loadDrawings()` / `saveDrawings()` in lib/data/settings_store.dart per DM "Stored data" (after
  T010).
- [X] T014 Implement the drawing members of lib/state/app_state.dart per DM "AppState" and the CLAUDE.md mutator rules;
  `load()` reads every `drawings.*` key (after T013).
- [X] T015 Make `CandleChartPainter` in lib/widgets/candle_chart.dart use `ChartFrame` instead of its local range,
  `yOf` and `xOf` (no visible change; existing chart tests keep passing unchanged).
- [X] T016 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Mark a price level on the chart (Priority: P1) 🎯 MVP

**Goal**: place, select, move and delete horizontal lines; per symbol, every interval, persisted; gestures unchanged
without a tool (FR-001, FR-002, FR-004–FR-006).

**Independent Test**: on BTCUSDT 1h add a line at about 51 000, switch to 4h, restart: same price; ETHUSDT: none.

### Skeleton for User Story 1

- [X] T017 [US1] Skeleton per Phase Rules:
  - lib/widgets/candle_chart.dart: `enum DrawingTool { hline, trend }`; the optional `CandleChart` parameters and the
    optional `CandleChartPainter` parameters (`drawings`, `selectedDrawingId`, `preview`, `interval`) of C
    "CandleChart" (stored, not yet used), so the US1 and US2 tests (T018, T022, T022a) compile;
  - lib/screens/chart_screen.dart: the tool row with `Key('tool-hline')`, `Key('tool-trend')`, `Key('drawing-delete')`
    (buttons present, callbacks throwing);
  - lib/l10n/app_strings.dart and both languages: `toolHorizontalLine`, `toolTrendLine`, `deleteDrawing` with real
    texts (C "AppStrings").

### Tests for User Story 1

- [X] T018 [US1] Widget flow tests in test/widget/app_flow_test.dart (group `drawings`), US1 scenarios 1–6:
  `tool-hline` then a tap places a line at the snapped price under the tap (expected price from the same `ChartFrame`
  as the chart, or from the stored drawing), the tool is put away; drag the selected line moves it and persists on
  release; tap the line selects it, `drawing-delete` removes it, gone after a restart; switching to 1d and restarting
  keeps the price; ETHUSDT has no line; a line outside the range does not change the axis labels; without a tool, a
  drag still pans (the remembered view changes as today) and a long press still shows the crosshair legend. SC-001:
  placing uses exactly 2 taps (`tool-hline`, then the chart).

### Implementation for User Story 1

- [X] T019 [US1] In lib/widgets/candle_chart.dart: paint horizontal lines (clipped to the price pane, price label on
  the axis, handles when selected); tap handling with `tool == hline` → `onPlace` with the price snapped per DM
  `HorizontalLine.price` (`snapPrice()`); without a tool
  `hitDrawing()` → `onSelect`; a drag starting on the selected line moves it (`onMove` on release), otherwise pans
  (R D4).
- [X] T020 [US1] In lib/screens/chart_screen.dart: tool state, selection, wiring to `AppState` (`addDrawing`,
  `updateDrawing`, `removeDrawing`); an interval switch clears tool and selection (R D5); pass `interval` as a
  `Duration`.
- [X] T021 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Story 1 works on its own

---

## Phase 4: User Story 2 - Draw a trend line (Priority: P2)

**Goal**: place trend lines with two taps and a preview, move an end or the whole line, anchored to moments (FR-003,
FR-004, FR-005).

**Independent Test**: draw between two lows on 1h, zoom out, switch to 4h: same moments and prices; restart: unchanged.

No skeleton task: T017 already created every signature the US2 tests use (`DrawingTool.trend`, the `CandleChart`
and `CandleChartPainter` drawing parameters incl. `preview`), so this phase starts with its tests.

### Tests for User Story 2

- [X] T022 [US2] Widget flow tests in test/widget/app_flow_test.dart (group `trend lines`), US2 scenarios 1–6: two taps
  with `tool-trend` create a line (SC-001: 3 taps in all) whose points are the moments and prices under the taps; a preview is painted after
  the first tap (painter receives the preview); dragging an end moves only that end, dragging the body moves both by
  the same time and price; switching to 4h keeps both points; an end in the empty area keeps its moment when a live
  candle arrives; an interval switch or putting the tool away after one tap creates nothing.
- [X] T022a [P] [US2] SC-002 unit test in test/widget/candle_chart_paint_test.dart: call `CandleChartPainter.paint` on a
  `Canvas(PictureRecorder())` (1000 candles, 120 visible, default panes) with 0 and with 50 drawings (25 horizontal,
  25 trend lines, some with alerts), 100 runs each after a warm-up, measured with `Stopwatch`; the average with 50
  drawings is at most 2 ms above the average without drawings.

### Implementation for User Story 2

- [X] T023 [US2] In lib/widgets/candle_chart.dart: paint trend lines as segments (`xOfTime`, `yOf`), the preview, the
  handles; the two-tap placement; end / body dragging via `hitDrawing().end`.
- [X] T024 [US2] In lib/screens/chart_screen.dart: the unfinished-line state is dropped on interval switch, tool change
  and leaving (R D5).
- [X] T025 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Be told when the price reaches a line (Priority: P3)

**Goal**: alerts on lines, once / every time, delivered in the app and in the background, listed on `/alerts`
(FR-007–FR-015).

**Independent Test**: a "once" alert 1 000 above the price; a pushed live price above it: one SnackBar, state
triggered; restart: kept; hidden app: the fake notifier receives one notification.

### Skeleton for User Story 3

- [X] T026 [US3] Skeleton per Phase Rules:
  - lib/models/alert.dart: `alertLevel()` and `evaluateAlert()` throwing (C "Pure functions");
  - lib/data/alert_notifier.dart (+ alert_notifier_plugin.dart, alert_notifier_web.dart, alert_notifier_io.dart;
    revised in T002): `NotificationPermission`, `AlertNotifier`, `UnsupportedAlertNotifier` (real),
    `platformAlertNotifier()` by conditional import of the web / io selectors (real); `PluginAlertNotifier` throwing
    (C "AlertNotifier");
  - test/support/fake_alert_notifier.dart: a real fake (configurable permission, records `requestPermission()` and
    `show()` calls);
  - lib/state/alert_monitor.dart: `AlertMonitor`, `AlertFiring`, the members of C "AlertMonitor" throwing;
  - lib/state/app_state.dart: `alertDrawings`, `setAlert`, `deleteAlert`, `updateAlert` throwing (DM "AppState");
  - lib/routing/app_routes.dart: `AlertsRoute` (`location` `/alerts`, `==`, `hashCode`), `parse()` unchanged for now;
  - lib/screens/alerts_screen.dart: an empty page; `FinChartApp` in lib/app.dart becomes a `StatefulWidget` with the
    optional `notifier` (C "FinChartApp"), building pages as before, no monitor yet;
  - lib/l10n/app_strings.dart and both languages: every remaining member of C "AppStrings" with real texts.

### Tests for User Story 3

- [X] T027 [P] [US3] Unit tests in test/models/alert_test.dart: `alertLevel` for a horizontal line, along a trend line,
  after its later point and `null` before its earlier point; `evaluateAlert` per R D6 and DM state diagram (side
  decided by the first price off the level, a price on the level decides nothing; rising fires at `>=`, falling at
  `<=`; once → triggered; every time → other side; prices within `Alert.quietPeriod` after `lastFired` ignored
  and the side kept; off / triggered never fire); JSON of every state.
- [X] T028 [P] [US3] State tests in test/state/app_state_test.dart (group `alerts`): `setAlert` on / off / switching
  repeat (on resets `Alert.watching`); `deleteAlert` keeps the line; `removeDrawing` removes its alert; `alertDrawings`
  over all symbols; `updateAlert` persists and notifies only when `Alert.state` changed; all survive `load()`.
- [X] T029 [P] [US3] Monitor tests in test/state/alert_monitor_test.dart (testWidgets clock, `FakeRepository.enableLive()`,
  `FakeAlertNotifier`, injected `now`): SC-004 in front: a firing is emitted while the crossing price event is
  handled, without any timer (the fake clock does not advance); subscribes only to symbols with a waiting alert and resubscribes when the set
  changes, none when empty; a crossing price fires once and updates the alert; in front → `firings`, hidden with
  permission → `notifier.show` once with `AppStrings` texts, hidden without permission → queued and emitted once on
  `setInFront(true)`; every time fires again only after `Alert.quietPeriod`; a trend line alert fires along its slope; reconnect
  (`pushPriceResumed`) and a fresh monitor over persisted state (scenario 9) fire from the stored side; not paused when
  hidden; `dispose()` cancels.
- [X] T030 [P] [US3] Routing test in test/routing/app_routes_test.dart: `parse('/alerts')` → `AlertsRoute`,
  `AlertsRoute().location`, unknown paths still → `HomeRoute`.
- [X] T031 [P] [US3] l10n tests in test/l10n/app_strings_test.dart: `alertTitle`, `alertBody`, `alertFired` place each
  value once in both languages.
- [X] T032 [US3] Widget flow tests in test/widget/app_flow_test.dart (group `alerts`), US3 scenarios 1–9 with a
  `FakeAlertNotifier`: select a line → `drawing-alert` → `alert-once` asks permission once, the line is painted in the
  alert style (SC-001: 2 taps after the selection); a pushed live price shows `Key('alert-snackbar')` on the chart page and on the watchlist page, its
  action opens the chart; `alert-every` fires again only after the quiet period; `alerts-button` opens `/alerts`
  from both pages, rows for every symbol, switch, menu once / every / chart / delete; `notifications-off` banner when
  denied; an alert on a symbol neither in the watchlist nor open still fires; restart keeps alerts and states; a reload
  on `/alerts` shows the list.

### Implementation for User Story 3

- [X] T033 [P] [US3] Implement `alertLevel()` and `evaluateAlert()` in lib/models/alert.dart per DM "Alert" (fields
  `Alert.state`, `Alert.watching`, `Alert.lastFired`) and R D6.
- [X] T034 [US3] Implement the alert members of lib/state/app_state.dart per DM "AppState".
- [X] T035 [US3] Implement lib/state/alert_monitor.dart per C "AlertMonitor" and R D7 / D9 (after T033, T034).
- [X] T036 [P] [US3] Implement `PluginAlertNotifier` in lib/data/alert_notifier_plugin.dart
  (`flutter_local_notifications` on the web and on Android; revised in T002) per C "AlertNotifier" and R D8.
  Not reachable by `flutter test`; verified by hand in T042 (quickstart steps 8–9).
- [X] T037 [US3] In lib/app.dart: own the `AlertMonitor`, `scaffoldMessengerKey`, `AppLifecycleListener` →
  `setInFront`, `SnackBar` per C "FinChartApp", `AlertsRoute` in `_buildRoute` and the initial stack; `AppRoute.parse()`
  maps `/alerts` in lib/routing/app_routes.dart.
- [X] T038 [US3] In lib/screens/chart_screen.dart and lib/widgets/candle_chart.dart: `drawing-alert` and its sheet
  (`ensurePermission()` on turning on), the alert style of C "CandleChart", `alerts-button`.
- [X] T039 [US3] Implement lib/screens/alerts_screen.dart per C "AlertsScreen" and add `alerts-button` to
  lib/screens/watchlist_screen.dart.
- [X] T040 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: all stories work

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T041 `flutter build apk --debug` and a web build (`flutter build web`) succeed with the plugin (on both platforms since T002).
- [X] T042 Manual validation per quickstart.md steps 1–12 on the web and on Android (steps 8–9 cover the code that
  automated tests cannot reach). Steps that need the owner's browser or device are run by the owner and reported back;
  record the results in format-comparison.md.
- [X] T043 Update `specs/architecture.md` as listed in plan.md Design Delta (component diagram, startup flow, new flows
  "Placing and moving a drawing" and "An alert fires", painting with `ChartFrame`, class diagrams, Stored Data,
  Decision Log incl. the exception to 005's pausing); add the 009 row to specs/README.md.
- [X] T044 Dual design documents: update `format-comparison.md` with what the implementation actually changed (the
  "Actually changed" column, effort, `/speckit-analyze` findings, Verdict) and the Decision Log of legacy-design.md.
- [X] T045 Update `CLAUDE.md`: "Architecture" tree (new models, `ChartFrame`, `AlertMonitor`, notifier, alerts screen,
  tests), dependencies (`flutter_local_notifications` and the Android settings), conventions for drawings if
  needed, the Roadmap (item 2 done).
- [X] T046 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch.
- [X] T047 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies.
- **Foundational (Phase 2)**: after Setup; blocks every story.
- **US1 (Phase 3)**: after Foundational.
- **US2 (Phase 4)**: after US1 (shares the gesture and painting code of `CandleChart` and the tool row).
- **US3 (Phase 5)**: after Foundational; its chart parts (T038) after US1 (selection) — in practice after US2 so the
  alert style covers both line types.
- **Documentation (Phase 6)**: after all stories.

### Within Each User Story

- Skeleton → tests (run, confirm they fail) → implementation → `scripts/check.sh`.
- Models before state, state before monitor, monitor before `FinChartApp`.

### Parallel Opportunities

- Phase 2: T005–T009 in parallel (different test files); T010–T012 in parallel; T013 → T014 sequential.
- Phase 4: T022a in parallel with T022.
- Phase 5: T027–T031 in parallel; T033 and T036 in parallel with each other.

## Parallel Example: Phase 5

```text
T027 test/models/alert_test.dart
T028 test/state/app_state_test.dart (group alerts)
T029 test/state/alert_monitor_test.dart
T030 test/routing/app_routes_test.dart
T031 test/l10n/app_strings_test.dart
```

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Setup + Foundational → foundation ready (no visible change)
2. User Story 1 → horizontal lines (MVP) → report
3. User Story 2 → trend lines → report
4. User Story 3 → alerts and notifications → report
5. Documentation and handoff

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Commit only when the owner asks; never `--no-verify`.
