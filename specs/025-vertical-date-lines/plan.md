# Implementation Plan: Vertical Date Lines

**Branch**: `025-vertical-date-lines` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/025-vertical-date-lines/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

Draw a faint dashed vertical line at every period start in a chart's visible time span (empty area included), from the
top of the price pane through every sub-pane: days on 15m and 1h charts, weeks (Mondays) on 4h, months on 1d, years on
1w, all in UTC. The starts come from a pure model (`periodStarts()`), the painter asks it for the visible span and
places each line at `ChartFrame.xOfTime()`, behind everything else on the chart. One app-wide switch in the indicator
sheet next to the moon phase switch, off by default, stored under its own key `dateLines`, outside each symbol's
`IndicatorSetup`.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package (research D8)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: new key `dateLines` (`bool`)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check + integration)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: a paint with the lines on costs at most 1 ms more on 1 000 candles of any interval (FR-008,
SC-003)

**Constraints**: UTC periods only; no network; no labels

**Scale/Scope**: one new model file, the chart painter, `CandleChart`, `ChartScreen`, the indicator sheet, `AppState`,
`SettingsStore`, `AppStrings` (both languages); at most about 50 lines in view

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec with the owner's three answers on `025-vertical-date-lines`; Design Delta below; the design summary (after the dual design documents) was confirmed by the owner on 2026-12-08 by going on to `/speckit-tasks` |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper around code `flutter test` cannot reach (plugins, real services, platform selectors) is listed with the `integration_test` group that covers it (`scripts/integration_test.sh --list`); development tooling that calls external tools or services has script tests with fake tools plus automated verification against the real service where one exists; manual checks only supplement | pass: every FR / scenario / SC maps to a rule of [contracts/date-lines.md](contracts/date-lines.md) with its test; the starts are a pure function, the lines come from `dateLines(Size)`, the setting from `AppState`; wrappers: no new wrapper (research D7) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: only new tests; existing paint, legend and sheet tests stay as they are (lines off by default) |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram, Painting the chart, Changing indicator settings,
Class Diagrams, Stored Data, Decision Log), `specs/023-moon-phase-marks/` (the app-wide overlay pattern: pure model,
painter method shared with tests, `moonPhases` key), `specs/009-chart-drawings-alerts/` (`ChartFrame.xOfTime()`, one
geometry for painting and gestures), `specs/022-price-vertical-pan/` (moved price range), `specs/024-stablecoin-supply-flows/`
(sub-pane painting, per-paint allocation cost)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | Time-based overlays: moon phase marks (023) from a pure model, asked by the painter; app-wide settings: language, drawing styles, moon phases | A second computed time overlay spanning every pane: period starts from a pure model, asked by the painter; a second app-wide chart switch | add `lib/models/date_period.dart`; change `lib/widgets/candle_chart.dart`, `lib/screens/chart_screen.dart`, `lib/widgets/indicator_sheet.dart`, `lib/state/app_state.dart`, `lib/data/settings_store.dart`, `lib/l10n/app_strings*.dart` |
| Flows | Painting: grid and separators → price pane clip: band fill → moon marks → candles → … → sub-panes → labels | Painting: grid and separators → **date lines across every pane** → price pane clip: … unchanged; the switch: sheet → `setDateLines()` → notify → every open chart repaints | "Painting the chart" and "Changing indicator settings" flows gain a step |
| Classes | `CandleChart`, `CandleChartPainter`, `AppState`, `SettingsStore`, `AppStrings`, `IndicatorSheet` | add `DatePeriod`, `datePeriodFor()`, `periodStarts()`; `CandleChart.showDateLines`; `CandleChartPainter.showDateLines`, `dateLineDash`, `dateLineGap`, `dateLineWidth`, `dateLineColor`, `dateLines()`; `AppState.dateLines` / `setDateLines()`; `SettingsStore.loadDateLines()` / `saveDateLines()`; `AppStrings.dateLinesTitle` / `dateLinesHint` | members added only; nothing removed or renamed |
| Stored data | `language`, `drawingStyles`, `moonPhases`, …; per-symbol `setup.<SYMBOL>` | new key `dateLines` (`bool`); `IndicatorSetup` unchanged | no migration; earlier versions ignore the key |

**Conflicts with the current design**: none. CLAUDE.md "Wiring indicators into the chart" names the moon phase marks as
the pattern for "a future app-wide overlay", which this follows; the one difference is that the lines are painted
before the price pane's clip so they reach the sub-panes (research D3).

**`specs/architecture.md` update required**: yes: Component Diagram (`date_period.dart`, the setting), Painting the chart
(the date line step), Changing indicator settings (the second app-wide switch), Class Diagrams (members above), Stored
Data (`dateLines`), Decision Log (period starts by calendar arithmetic, lines behind everything across every pane,
app-wide key). CLAUDE.md: layout, tests, "Wiring indicators into the chart", roadmap. `README.md`: the feature list.
`specs/README.md`: the 025 entry.

## Project Structure

### Documentation (this feature)

```text
specs/025-vertical-date-lines/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── date-lines.md
├── checklists/
│   └── requirements.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── models/date_period.dart         # new: DatePeriod, datePeriodFor(), periodStarts()
├── data/settings_store.dart        # loadDateLines() / saveDateLines()
├── state/app_state.dart            # dateLines, setDateLines(), load()
├── l10n/app_strings.dart           # dateLinesTitle, dateLinesHint
├── l10n/app_strings_en.dart
├── l10n/app_strings_zh_hant.dart
├── screens/chart_screen.dart       # passes state.dateLines to CandleChart
└── widgets/
    ├── candle_chart.dart           # CandleChart.showDateLines, painter dateLines(), the paint step
    └── indicator_sheet.dart        # date-lines-switch row after the moon phase switch

test/
├── models/date_period_test.dart             # D1–D5
├── data/settings_store_test.dart            # dateLines key (S3)
├── state/app_state_test.dart                # S3–S5
├── l10n/app_strings_test.dart               # the two texts in both languages (supplements S6)
└── widget/
    ├── date_lines_test.dart                 # P1–P6
    ├── date_lines_flow_test.dart            # S1, S2, S6, the interval switch while loading (P4)
    └── date_lines_perf_test.dart            # M1 (timing test, run alone)
```

**Structure Decision**: the period starts are a pure model next to `moon_phase.dart`, not under `lib/indicators/`
(research D1); the painter asks for the visible span (D2) and paints before the per-pane clips (D3); the setting follows
`moonPhases` (D4).

## Complexity Tracking

No constitution violations.
