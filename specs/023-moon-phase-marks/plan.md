# Implementation Plan: Moon Phase Marks

**Branch**: `023-moon-phase-marks` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/023-moon-phase-marks/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Mark every new and full moon moment in a chart's visible time span (empty area included) with a small circle along the
bottom edge of the price pane: a filled disc for the new moon, a ring for the full moon, at the x a drawing at that
moment would have. The moments are computed on the device with Meeus's lunar phase method (chapter 49) and ΔT, accurate
to seconds for 2009–2040 (FR-003 asks for 10 minutes), checked against a table recorded once from the U.S. Naval
Observatory. One app-wide switch in the indicator sheet, off by default and stored under its own key (`moonPhases`),
outside each symbol's `IndicatorSetup`. With the crosshair on a candle whose span holds a phase moment, the legend names
the phase and its UTC moment.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package (research D1)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: new key `moonPhases` (`bool`)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check + integration)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a frame with marks on costs at most 1 ms more on 1 000 candles (FR-009, SC-003)

**Constraints**: computed on the device without network (FR-004); 10-minute accuracy for 2009–2040 (FR-003); UTC only

**Scale/Scope**: one new model file, the chart painter and legend, `ChartFrame`, the indicator sheet, `AppState`,
`SettingsStore`, `AppStrings` (both languages), `util/format.dart`; at most about 470 events in view (1 000 weekly
candles)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec with five clarifications on `023-moon-phase-marks`; Design Delta below; the design summary (after the dual design documents) was confirmed by the owner on 2026-12-07 by going on to `/speckit-tasks` |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: every FR / scenario / SC maps to a rule of [contracts/moon-phase-marks.md](contracts/moon-phase-marks.md) with its test; the computation is a pure function, the marks come from `moonMarks(Size)`, the setting from `AppState`; SC-001 uses a recorded table (research D3); wrappers: no new wrapper (research D9) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: only new tests; existing paint, legend and sheet tests stay as they are (marks off by default) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Re-check after Phase 1: unchanged, pass. The reference table was downloaded once with the owner's approval of
2026-12-07 and waits in `.dev/023-usno/` until the implementation adds it as a test fixture (research D3).

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram, Painting the chart, Changing indicator settings,
Resetting a chart and making a setup the default, Class Diagrams, Stored Data, Decision Log),
`specs/009-chart-drawings-alerts/` (`ChartFrame.xOfTime()`, research D3: one geometry for painting and gestures),
`specs/012-mvrv-zscore/` (UTC days, a value fed from outside the candles), `specs/013-drawing-color-size/` (an app-wide
setting `drawingStyles` outside `IndicatorSetup`), `specs/022-price-vertical-pan/` (moved price range, painter field in
`shouldRepaint`, timing tests), `specs/003-i18n-language-setting/` (texts, the `language` key)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Price pane overlays are moving averages and bands, computed by `ChartScreen` from candles; drawings come from `AppState`; app-wide settings: language, drawing styles | A computed time overlay: moon phase events from a pure model, asked by the painter for the visible span; a new app-wide setting | add `lib/models/moon_phase.dart`; change `lib/widgets/candle_chart.dart`, `lib/widgets/chart_frame.dart`, `lib/screens/chart_screen.dart`, `lib/widgets/indicator_sheet.dart`, `lib/state/app_state.dart`, `lib/data/settings_store.dart`, `lib/l10n/app_strings*.dart`, `lib/util/format.dart` |
| Flows | Painting: band fill → candles → moving averages → drawings → crosshair; legend shows OHLC, overlays and bands | Painting: band fill → **moon marks** → candles → …; legend adds the moon phase when the crosshair's candle holds one; the switch: sheet → `setMoonPhases()` → notify → every open chart repaints | "Painting the chart" and "Changing indicator settings" flows gain a step |
| Classes | `CandleChart`, `CandleChartPainter`, `_Legend`, `ChartFrame`, `AppState`, `SettingsStore`, `AppStrings` | add `MoonPhase`, `MoonPhaseEvent`, `moonPhaseEvents()`, `moonPhaseIn()`, `moonPhaseMoment()`, `deltaTSeconds()`; `CandleChart.moonPhases`; `CandleChartPainter.moonPhases`, `moonMarkRadius`, `moonMarkInset`, `moonMarks()`; `_Legend.moonPhase`; `ChartFrame.slotEnd()`; `AppState.moonPhases` / `setMoonPhases()`; `SettingsStore.loadMoonPhases()` / `saveMoonPhases()`; `AppStrings.moonPhasesTitle` / `moonPhasesHint` / `moonPhaseName()` / `moonPhaseLegend()`; `formatUtcMoment()` | members added only; nothing removed or renamed |
| Stored data | `language`, `drawingStyles`, … ; per-symbol `setup.<SYMBOL>` | new key `moonPhases` (`bool`); `IndicatorSetup` unchanged | no migration; earlier versions ignore the key |

**Conflicts with the current design**: one convention is set aside on purpose. CLAUDE.md says "a new indicator setting
goes into `IndicatorSetup` … not into a new key". The moon phase switch is not a per-symbol indicator setting: the owner
chose one switch for every chart (clarification 3) and FR-005 keeps it out of "Reset this chart" and "Make default",
which copy and replace `IndicatorSetup`. It follows the convention for "other setting types" (a new key in
`SettingsStore`), like `language` and `drawingStyles` (research D7).

**`specs/architecture.md` update required**: yes: Component Diagram (`moon_phase.dart`, the setting), Painting the chart
(the marks step), Changing indicator settings (the app-wide switch), Class Diagrams (members above), Stored Data
(`moonPhases`), Decision Log (Meeus + ΔT, marks behind candles, app-wide key). CLAUDE.md: layout, tests, "Wiring
indicators into the chart", roadmap.

## Project Structure

### Documentation (this feature)

```text
specs/023-moon-phase-marks/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── moon-phase-marks.md
├── checklists/
│   └── requirements.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/moon_phase.dart          # new: MoonPhase, MoonPhaseEvent, moonPhaseEvents(), moonPhaseIn(), moonPhaseMoment(), deltaTSeconds()
├── data/settings_store.dart        # loadMoonPhases() / saveMoonPhases()
├── state/app_state.dart            # moonPhases, setMoonPhases(), load()
├── l10n/app_strings.dart           # moonPhasesTitle, moonPhasesHint, moonPhaseName(), moonPhaseLegend()
├── l10n/app_strings_en.dart
├── l10n/app_strings_zh_hant.dart
├── util/format.dart                # formatUtcMoment()
├── screens/chart_screen.dart       # passes state.moonPhases to CandleChart
└── widgets/
    ├── candle_chart.dart           # CandleChart.moonPhases, painter marks, moonMarks(), _Legend moon line
    ├── chart_frame.dart            # slotEnd()
    └── indicator_sheet.dart        # moon-switch row after Bollinger Bands

test/
├── models/moon_phase_test.dart              # C1–C5
├── models/fixtures/moon_phases_2009_2040.json  # recorded USNO table (research D3)
├── util/format_test.dart                    # formatUtcMoment()
├── data/settings_store_test.dart            # moonPhases key (S3)
├── state/app_state_test.dart                # S3–S5
├── l10n/                                    # texts in both languages
└── widget/
    ├── chart_frame_test.dart                # slotEnd()
    ├── moon_phase_marks_test.dart           # M1–M7
    ├── moon_phase_flow_test.dart            # S1–S2, L1–L4
    └── moon_phase_perf_test.dart            # M8 (timing test, run alone)
```

**Structure Decision**: the computation is a pure model next to the other pure models with functions (`day_open.dart`,
`alert.dart`), not under `lib/indicators/`, whose functions return one value per candle; the painter asks it for the
visible span (research D4). The setting follows `language` (research D7).

## Complexity Tracking

No constitution violations.
