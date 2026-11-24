# Implementation Plan: Indicator Settings and Visible Range Remembered per Symbol and Interval

**Branch**: `007-per-symbol-settings` | **Date**: 2026-11-23 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/007-per-symbol-settings/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Every chart (symbol + interval) remembers its view, and every symbol remembers its own indicator setup, on the device.

- **Setup**: the indicator settings that `AppState` holds today become one immutable value, `IndicatorSetup` (moving averages,
  Bollinger Bands, volume, Delta, CVD, RSI, MACD, pane order).
  - `AppState` keeps a default setup and a map `symbol → IndicatorSetup`.
  - Every indicator mutator takes the symbol as its first parameter.
  - The chart page copies the default setup for a symbol the first time it opens it.
- **View**: a new pure value, `RememberedView`, holds the number of candles shown and either "at the newest candle"
  (with the width of the empty area) or the start time of the last candle in view.
  - Pure functions in `chart_viewport.dart` convert between `ChartViewport` and `RememberedView`.
  - `CandleChart` applies the remembered view on every load and reports the view at the end of each drag, pinch or wheel zoom.
  - `ChartScreen` connects both to `AppState.viewFor()` / `saveView()`.
- **Storage**: one SharedPreferences key per symbol setup (`setup.<SYMBOL>`), one per chart view (`view.<SYMBOL>.<interval>`)
  and `defaultSetup`. An unreadable key only affects its own symbol or chart.
- **Update**: the setup saved by earlier versions (keys `indicators`, `macd`, …) is read as the default setup while
  `defaultSetup` does not exist. Nothing is migrated in place and nothing is deleted.
- **Reset and default**: the indicator sheet gets two confirmed actions, "Reset this chart" and "Make default".

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket` (no new packages)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`. New keys:
- `defaultSetup`;
- `setup.<SYMBOL>`;
- `view.<SYMBOL>.<interval>`.

The legacy indicator keys are read only while `defaultSetup` is missing (research Decision 3).

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**:
- Starting the app and opening a chart take no perceivably longer with 200 remembered charts (SC-003).
- A gesture writes at most one key when it ends, never one per frame.

**Constraints**:
- Public Binance market data only, no account, no sync.
- The live behaviour of `005` stays unchanged (FR-004).

**Scale/Scope**:
- One new model file each for `IndicatorSetup` and `RememberedView` / `ChartKey`.
- Changed: `AppState`, `SettingsStore`, `ChartViewport`, `CandleChart`, `ChartScreen`, `IndicatorSheet`, `AppStrings` and its
  two languages.
- About 104 test call sites move to the per-symbol API.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec and clarifications on `007-per-symbol-settings`, Design Delta below; confirmation pending (workflow step 5) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: capture / restore are pure functions (`test/widget/chart_viewport_test.dart`); `IndicatorSetup` / `RememberedView` JSON round trips and corrupt data are unit-tested; per-symbol state, legacy default and reset are tested in `test/state/app_state_test.dart` with mock preferences; flows in `test/widget/app_flow_test.dart` |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing AppState and flow tests move to the per-symbol API with the same expectations; the assertion report lists every changed call for the owner's review |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Post-design re-check (after Phase 1): unchanged, all pass. The contract adds no package, and every new behaviour has a named
test location (see [quickstart.md](quickstart.md) "Automated checks").

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md`, `specs/005-live-updates/` (view reset on `viewResetCount`,
`ChartViewport.follow()`, empty area), `specs/003-i18n-language-setting/` (texts through `AppStrings`), `specs/legacy/`
(pane order, indicator settings).

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `AppState` holds one global indicator setup; `SettingsStore` stores one key per indicator type; `CandleChart` owns the view and resets it to the current zoom aligned with the newest candle on every load | `AppState` holds the default setup, the setups per symbol and the remembered views per chart; `SettingsStore` stores one key per setup and per view; `CandleChart` starts every load from a given remembered view and reports view changes | new `lib/models/indicator_setup.dart`, `lib/models/remembered_view.dart`; changed `app_state.dart`, `settings_store.dart`, `chart_viewport.dart`, `candle_chart.dart`, `chart_screen.dart`, `indicator_sheet.dart`, `lib/l10n/*` |
| Flows | Change indicators: sheet → `AppState.setX(config)` → notify → save the type's key. Open chart: load → default view, keeping the zoom of the previous load | Open chart: `openSymbol()` copies the default setup if needed → load → `CandleChart` restores `viewFor(symbol, interval)`. Gesture end → `saveView()` (ignored while a load runs). Change indicators: `setX(symbol, config)` → save `setup.<SYMBOL>`. Reset / use as default: confirm dialog → `resetSymbol()` / `makeDefault()` | new sequence diagrams "Opening a chart …" (extended) and "Resetting a chart / using a setup as default" in `architecture.md` |
| Classes | `AppState.indicators/macd/rsi/volume/bollinger/delta/cvd/paneOrder` getters and `setX(config)` mutators; `CandleChart(viewResetCount)`; `IndicatorSheet(state)` | Getters removed in favour of `setupFor(symbol)` (`IndicatorSetup`); mutators gain `String symbol` first. New `defaultSetup`, `hasOwnSetup()`, `openSymbol()`, `viewFor()`, `saveView()`, `resetSymbol()`, `makeDefault()`. `CandleChart` gains `initialView` and `onViewChanged`. `IndicatorSheet` gains `symbol` and `onReset`. `ChartViewport.restore()` / `remember()` | see [contracts/per-symbol-settings.md](contracts/per-symbol-settings.md) |
| Stored data | keys `indicators`, `bollinger`, `volume`, `delta`, `cvd`, `rsi`, `macd`, `paneOrder` written on every change | new keys `defaultSetup`, `setup.<SYMBOL>`, `view.<SYMBOL>.<interval>` (versioned JSON, `"v": 1`); legacy keys never written again, read only while `defaultSetup` is missing, never deleted (a downgrade still finds them) | `SettingsStore` legacy `save*` methods for indicator keys removed; legacy `load*` kept for the default setup |

**Conflicts with the current design**:
- `005` made `CandleChart` keep the previous zoom on a reset (`ChartViewport(visible: _view.visible)`). This plan replaces that
  with the remembered view of the chart that is loading, or the default view (spec US1 scenario 3: an interval opened for the
  first time shows the default view). This is intended. `follow()` and the live behaviour stay unchanged (FR-004).
- `architecture.md` "Changing indicator settings" shows `setRsi(config)` and `saveRsi(config)`. The new calls are
  `setRsi(symbol, config)` and `saveSetup(symbol, setup)`.

**`specs/architecture.md` update required**: yes. Sections to update:
- Component diagram: `IndicatorSetup` and `RememberedView` nodes.
- Main flows: opening a chart restores the view; changing indicator settings becomes per symbol; a new flow for reset and
  "use as default".
- Class diagrams: `AppState`, `SettingsStore`, `CandleChart`, `IndicatorSheet`.
- Stored Data: the new keys, and the legacy keys marked read-only.
- Decision Log: an entry for 007.

CLAUDE.md also needs updates: "Architecture" tree (new model files), "AppState mutators" and "Wiring indicators into the chart"
(per symbol), and "Chart coordinates" (remembered view).

## Project Structure

### Documentation (this feature)

```text
specs/007-per-symbol-settings/
├── plan.md              # This file
├── research.md          # Phase 0
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/
│   └── per-symbol-settings.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks (not yet)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/
│   ├── indicator_setup.dart     # new: IndicatorSetup (all indicator configs + pane order), JSON v1
│   └── remembered_view.dart     # new: ChartKey, RememberedView, JSON v1
├── data/settings_store.dart     # changed: defaultSetup / setup.<S> / view.<S>.<iv>; legacy loaders kept, legacy savers removed
├── state/app_state.dart         # changed: default + per-symbol setups, views, openSymbol / resetSymbol / makeDefault
├── widgets/
│   ├── chart_viewport.dart      # changed: ChartViewport.restore() / remember()
│   ├── candle_chart.dart        # changed: initialView, onViewChanged (scale end, wheel)
│   └── indicator_sheet.dart     # changed: symbol, reads setupFor(symbol), reset / use-as-default actions with dialogs
├── screens/chart_screen.dart    # changed: openSymbol, per-symbol setup, view restore / save, reset counter
└── l10n/app_strings*.dart       # changed: texts of the two actions and their dialogs

test/
├── models/indicator_setup_test.dart   # new
├── models/remembered_view_test.dart   # new
├── data/settings_store_test.dart      # new or extended: keys, isolation of corrupt keys, legacy default
├── state/app_state_test.dart          # changed: per-symbol API, isolation, copy on open, reset, make default
├── widget/chart_viewport_test.dart    # extended: restore / remember
└── widget/app_flow_test.dart          # changed + new flows: view restored after leaving and after restart, per-symbol indicators, reset / default dialogs
```

**Structure Decision**:
- The two value classes go to `lib/models/` next to the configs they bundle.
- The conversion to and from `ChartViewport` stays in `lib/widgets/chart_viewport.dart`, so `RememberedView` has no
  dependency on widgets.
- No new layer, no new package.

## Complexity Tracking

No constitution violations; nothing to justify.
