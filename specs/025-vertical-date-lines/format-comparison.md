# Format Comparison: Vertical Date Lines

- Feature: `specs/025-vertical-date-lines/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/date-lines.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Line at every period start in view, empty area included, none before the first candle (FR-001) | found (D2, P2, P3) | found | |
| Period follows the interval, UTC, weeks from Monday (FR-002) | found, with bands for other intervals (D1) | found, five intervals only | Spec Kit also covers a future interval |
| Through every pane, behind everything, at `xOfTime()` (FR-003) | found, paint order named (D3, P5) | found (flow) | |
| Faint, dashed, no label (FR-004) | found, values fixed (D3) | found, values open | legacy leaves colour and dash as an open item |
| App-wide switch, default off, kept, not reset (FR-005) | found (D4, S1–S5) | found | |
| Nothing else changes (FR-006, SC-004) | found (P1, P6: price range, moon marks, drawings, alerts, view) | found (one test line) | Spec Kit names each thing that must not change |
| Both languages (FR-007) | found (D6, S6) | found | |
| 1 ms budget on every interval (FR-008, SC-003) | found, five intervals, two sub-panes, run alone (M1) | found, interval and panes not stated | |
| Boundary exactly at the right plot edge | found, inclusive end (D2, P3) | open item | |
| Calendar arithmetic for months and years, leap years | found (D1, D2) | found (test plan) | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where the starts are computed | painter, per paint, pure model (D1, D2) | same (option A) | no | both follow the moon marks |
| Third option weighed | caching in the painter | a separate layer painter behind the chart (option C) | yes | different alternatives, same choice |
| Paint step | after the grid, before the price pane clip, one raw-points call | after the grid, before the clip, dashed lines | slightly | Spec Kit fixes the draw call for cost |
| Colour and dash | text colour at 35 %, 4 / 4 px, 1 px | open item (probably text colour, low opacity) | slightly | |
| Setting | key `dateLines`, outside `IndicatorSetup` | same | no | |
| Names | `periodStarts()`, `datePeriodFor()`, `dateLines(Size)`, field `showDateLines` | `startsBetween()`, `periodOf()`, `dateLineTimes(size)`, field `dateLines` | yes | the legacy names keep a field and method apart by giving the method another name |

Alternatives considered: Spec Kit: 2–3 per decision in `research.md` (D1–D4) vs Legacy: 3 options for the overall
structure.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/date_period.dart` (new) | yes | yes ("new pure model file") | yes (56 lines) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes (+72: imports of `date_period.dart`, `dart:typed_data` and `PointMode`, the painter members, the paint step, `shouldRepaint`, the widget flag) |
| `lib/screens/chart_screen.dart` | yes | yes | yes (1 line) |
| `lib/widgets/indicator_sheet.dart` | yes | yes | yes (the switch row) |
| `lib/state/app_state.dart`, `lib/data/settings_store.dart` | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes |
| tests: `date_period_test`, `date_lines_test`, `date_lines_flow_test`, `date_lines_perf_test` (new); `app_state_test`, `settings_store_test`, `app_strings_test` | yes, each named (`app_strings_test` added by the first `/speckit-analyze` round) | partly (kinds of tests, no files) | yes, exactly these; no other test changed |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | yes (plus `README.md`, `specs/README.md`) |

Diagrams: the legacy flow diagram puts the paint steps and the switch's way to every open chart in one picture, which
the Spec Kit documents state in prose (D2–D4); the Spec Kit contract fixes the values (dash, colour, bounds) the legacy
document leaves open.

## Effort

- Time or size of each format: Spec Kit about 5 documents and 8 decisions (research, data model, contract with 18
  rules, quickstart, plan); legacy one document of about a third of that size.
- Issues found by `/speckit-analyze` (first round, 2026-12-08; six, none critical or high, all fixed): U1 the lines
  while a new interval loads over the previous interval's candles (unspecified; now a spec edge case, contract P4 and
  T014); B1 FR-004's "faint" wording (now points to the fixed values of data-model.md); I1 `dateLineColor` called a
  getter in data-model.md but `dateLineColor()` in research D3; I2 `test/l10n/app_strings_test.dart` in tasks but not
  in plan, research D7 or quickstart; U2 the last line's x a fraction of a pixel past the plot edge with no clip active
  (now clamped, research D3, contract P5, T008); D1 one test task for P1–P6 (split into T004 / T005). The legacy
  document caught none of them: it leaves colour and the right-edge question open (its "Open questions") and does not
  mention the loading state or the text tests.

- Implementation (2026-12-08): 26 tasks in one session, no rework of the design; the four problems met were in the new
  tests, not in the plan: an `// ignore:` written and removed at once, a `Paint` colour compared as a `Color` (a paint
  keeps 32-bit ARGB), the fake repository's candles being daily on every interval (the loading test now checks the
  list identity instead of the spacing), and `dart:ui` needed after all for `PointMode` / `PointerDeviceKind`. The
  definitions of T007 / T009 were written before the T005 tests so that no analyzer error was left across an edit;
  T005 still preceded the paint step it tests (T008).

## Verdict

The Spec Kit documents predicted the implementation exactly: every file in the scope table changed and no other did;
the members and names of data-model.md are the code's names; the contract's values (dash 4 / 4, width 1, 35 %, the
inclusive right edge, the clamp of U2) needed no change. The legacy document predicted the same files and the same
overall structure but left colour, dash and the right edge open and named no test files; its "Open Items" were
exactly the gaps `/speckit-analyze` and the contract closed. For a small feature following an existing pattern (023)
both formats reach the same design; Spec Kit's advantage is in the fixed values and the test inventory.
