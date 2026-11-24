# Format Comparison: Chart Drawings and Price Alerts

- Feature: `specs/009-chart-drawings-alerts/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/drawings-alerts.md`,
  `quickstart.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats were complete and before `/speckit-implement`. The "Actually changed" column of
> "Implementation Scope" and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Two tools, placing in 1–2 taps, select / move / delete (FR-001–FR-004, SC-001) | found (D4, D5, contract keys) | found (flow diagram) | same interaction; Spec Kit names the 12 px hit tolerance and "last drawn wins" |
| Gestures unchanged without a tool (FR-001) | found (D4) | found (constraint, flow) | |
| Time and price anchoring, every interval, range not widened (FR-005, SC-003) | found (D1, D3: extrapolation by the interval length into the empty area) | found (mapper, "incl. the empty area") | only Spec Kit says how a time past the newest candle is placed |
| Trend line alert level, after the right end, nothing before the left end (FR-008) | found (D6 `alertLevel`) | found (flow) | |
| Side decided by the first price off the line, re-decided on a move (FR-009) | found (D6, state diagram) | found (flow) | |
| Once / every time, one-minute gap (FR-009, Q3) | found (D6: prices in the gap ignored, side kept) | found (flow) | Spec Kit says what happens to the side during the gap |
| Delivery in front / background / queued without permission (FR-010, Q1) | found (D7, D8) | found (flow) | |
| Fires at start after closing; reconnect (FR-011) | found (D9: persisted side, no extra fetch) | partly (stored `side`, not explained) | |
| Alert list, notifications-off notice (FR-012) | found (D10, contract keys) | found (component) | legacy has no route decision (named route for reload) |
| Background is best effort (SC-004) | found (D8 "Limits") | missing | |
| Existing tests keep their meaning (Constitution III) | found (new parameters optional, `FinChartApp` keeps its constructor) | missing | legacy adds a required `DrawingState` to `FinChartApp`, so every widget test would change |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where drawings live | `AppState` (extended) | new `DrawingState` | yes | same split as in 008 (legacy chose a new state class there too); Spec Kit keeps one state object and unchanged constructors |
| Watching alerts | `AlertMonitor` owned by a stateful `FinChartApp`, own stream, not paused | `AlertWatcher` created in `main.dart`, own stream, not paused | owner only | same mechanism; legacy keeps the second connection as an open item |
| Notifications | `package:web` + `flutter_local_notifications` on Android (owner decision at design confirmation) | `package:web` + own Android channel | yes | both formats first proposed an own channel; the owner chose the plugin for Android robustness after weighing the trade-off |
| Geometry | `ChartFrame` (pure), painter and gestures share it | `ChartMapper` (pure), same | naming only | |
| Storage | `drawings.<SYMBOL>`, `"v": 1`, alert inside | `chartDrawings.<SYMBOL>`, `"version": 1`, alert inside | naming only | Spec Kit follows the `"v"` field of 007 / 008 |
| Ids | `d<n>` per symbol | numeric strings | naming only | |
| Alert list | named route `/alerts` | a page (route not decided) | partly | |

Alternatives considered: Spec Kit has 12 decisions in research.md, most with alternatives; the legacy document has 6
options in three tables (A/B state, C/D watching, E/F notifications).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/drawing.dart`, `alert.dart` (new) | yes | yes (one models file) | |
| `lib/widgets/chart_frame.dart` / `ChartMapper` (new) | yes | yes | |
| `lib/state/alert_monitor.dart` / `AlertWatcher` (new) | yes | yes | |
| `lib/state/drawing_state.dart` (new) | no | yes | |
| `lib/state/app_state.dart` | yes | no | |
| `lib/data/alert_notifier*.dart` (new) | yes | yes | |
| `lib/data/settings_store.dart` | yes | yes | |
| `lib/screens/alerts_screen.dart` (new) | yes | yes | |
| `lib/screens/chart_screen.dart`, `watchlist_screen.dart` | yes | yes | |
| `lib/widgets/candle_chart.dart` | yes | yes | |
| `lib/app.dart` | yes (stateful, owns the monitor) | yes (passes the new state) | |
| `lib/main.dart` | no | yes | |
| `lib/routing/app_routes.dart` | yes (`AlertsRoute`) | no | |
| `lib/util/format.dart` (`snapPrice`) | yes | no (snapping only in the test plan) | |
| `lib/l10n/*` | yes | no | |
| `AndroidManifest.xml`, `pubspec.yaml`, Android Gradle settings | yes | yes (manifest, pubspec) | |
| `MainActivity.kt` | no (plugin instead) | yes | |
| existing widget tests (`FinChartApp(...)` calls) | no | yes | |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | |

Diagrams:
- The legacy flow diagrams show the tap decision (tool / select / clear), the drag decision (end / body / pan) and the
  whole alert evaluation with delivery in two pictures; the Spec Kit documents spread these over research D4, D6, D7
  and the contract.
- The Spec Kit state diagram covers the alert life (waiting, triggered, off, moved, deleted); the legacy document has
  no equivalent and leaves "how the line looks when its alert is off or triggered" open, which the contract settles.

## Effort

- Spec Kit documents (plan, research, data model, contract, quickstart): about three times the text of the legacy
  document.
- Issues found by `/speckit-analyze` (round 1, 2026-11-24): 8 findings, 0 CRITICAL, 1 HIGH, 3 MEDIUM, 4 LOW, all fixed
  before implementation.
  - HIGH: the constrained fields `HorizontalLine.price` (snapped) and `Drawing.alert` (nullable) were not cited by an
    implementing task. Fixed: cited in T010, snapping cited in T019.
  - MEDIUM:
    - SC-002 had no measurable budget. Fixed: the owner set 2 ms more per `paint` with 50 drawings; new unit test
      T022a on a `PictureRecorder` canvas.
    - what a click on a web notification does was open. Fixed: it focuses the app's window (contract, T036).
    - the Android channel name came "from `AppStrings`" without a member. Fixed: `alertChannelName`.
  - LOW: the placeholder id `''` of `onPlace` vs the `d<n>` rule (clarified in data-model), US3 scenario 2 wording vs
    FR-009, SC-001 tap counts and SC-004 "same event, no timer" made explicit in T018 / T022 / T029 / T032.
  - Legacy document: it shares the SC-002 vagueness (no number) and leaves the web notification click open as well;
    it has no field-level model to cite.
  - Round 2: 2 MEDIUM, 1 LOW, all fixed. The new painter test T022a needed painter parameters that no skeleton
    created (added to T017 and the contract); the 60 s quiet period was a constant of `AlertMonitor` (state) used by
    `evaluateAlert()` (models), a layering inversion missed in round 1 (moved to `Alert.quietPeriod`); the new test
    file was missing from the plan and quickstart. Legacy: it keeps the one-minute gap inside the watcher flow, so it
    has no such split.
- Before analysis, the legacy document misses two points the Spec Kit documents settle: background delivery being
  best effort, and keeping `FinChartApp`'s constructor so existing tests do not change.

## Verdict

(Filled in after implementation.)
