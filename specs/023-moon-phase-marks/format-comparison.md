# Format Comparison: Moon Phase Marks

- Feature: `specs/023-moon-phase-marks/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/moon-phase-marks.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| New and full moons only, once each at its moment (FR-001, SC-004) | found (contract M2, M4) | found | |
| Same moment → x as drawings (FR-002) | found (M2: `xOfTime()`) | found (flow: `xOfTime()`) | |
| Phases look different, no line (FR-002) | found, exact look (D5, M7) | found, look left open ("Open Items") | Spec Kit fixes radius, inset, fill / ring |
| 10 minutes over 2009–2040 against published values (FR-003, SC-001) | found, with the recorded USNO table (D3, C1) | found, "a recorded table" without a source | Spec Kit names and recorded the source |
| Offline (FR-004) | found (C5) | found | |
| App-wide switch, kept, untouched by reset / make default (FR-005) | found (S1–S5) | found | |
| Price range, sub-panes, drawings, view unchanged (FR-006) | found (M6) | partly: only "never stored" and the vertical move | |
| Texts in both languages (FR-007) | found (L4, data model texts) | found | |
| Legend only with the crosshair (FR-008) | found (L1–L3, candle span rule) | found (flow) | |
| 1 ms on 1 000 candles (FR-009, SC-003) | found, daily and weekly (D8, M8) | found, daily only implied | weekly has the most events in view |
| Nothing before the first candle (edge case) | found (M3) | found | |
| Marks behind or over candles | behind (D5) | not stated | the spec says marks do not cover candles |
| ΔT (TT → UTC) | found (D2) | mentioned ("then TT → UTC") without a formula | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Algorithm | Meeus ch. 49 + ΔT polynomial | Meeus ch. 49 + TT → UTC | no | |
| Where events are computed | painter, per paint, for the visible span (D4) | `ChartScreen`, once per candle list, for the whole reachable span, passed in as a list | **yes** | Spec Kit: no span bookkeeping in the screen, cost per frame measured by M8; legacy: painter fed like overlays, cost once per list, but the screen must know how far the empty area reaches |
| How tests reach mark positions | `CandleChartPainter.moonMarks(Size)` | not stated (painting only) | yes | Spec Kit gives the tests a geometry method like `frame()` |
| Legend span | `ChartFrame.slotEnd(i)` | next start or start + interval, inline | no (same rule) | Spec Kit names the helper |
| Setting | key `moonPhases`, `AppState.setMoonPhases()` | same | no | both set aside the `IndicatorSetup` convention for the same reason |
| Switch place | after Bollinger Bands in the sheet | in the sheet, place not stated | slightly | |
| Mark look | radius 5, 3 px above the bottom, text colour, behind candles | about 10 px, neutral theme colour | slightly | |

Alternatives considered: Spec Kit: 3–4 options per decision over D1–D7 (about 20 in all) vs Legacy: 3 options for the
main question (where and how to compute).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/moon_phase.dart` (new) | yes | yes | yes |
| `lib/data/settings_store.dart` | yes | yes | yes |
| `lib/state/app_state.dart` | yes | yes | yes |
| `lib/screens/chart_screen.dart` | yes (pass the flag) | yes (compute and memoize events) | yes: one line, the flag only (as Spec Kit) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes: painter field, constants, `moonMarks()`, paint step, widget field, legend line |
| `lib/widgets/chart_frame.dart` | yes (`slotEnd()`) | no | yes (`slotEnd()`) |
| `lib/widgets/indicator_sheet.dart` | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes (four members, both languages) |
| `lib/util/format.dart` | yes | yes | yes (`formatUtcMoment()`) |
| `test/models/fixtures/moon_phases_2009_2040.json` (new) | yes | yes (unnamed) | yes |
| tests: `moon_phase_test`, `moon_phase_marks_test`, `moon_phase_flow_test`, `moon_phase_perf_test` (new); `settings_store_test`, `app_state_test`, `app_strings_test`, `format_test`, `chart_frame_test` | yes, each named | partly (kinds of tests, no files) | yes, as Spec Kit named them |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | yes |

17 files changed and 7 added; no file changed that the Spec Kit documents did not name.

Diagrams: the legacy flow diagram shows the switch reaching every open chart through the state notification in one
picture, which the Spec Kit documents state only in prose (research D7). The Spec Kit documents list every member and
test file; the legacy class diagram leaves out the legend, `ChartFrame` and the texts.

## Effort

- Time or size of each format: Spec Kit about 4 documents and 9 decisions (research, data model, contract with 22 rules,
  quickstart, plan); legacy one document of about a third of that size.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch (run of 2026-12-07: 0 critical,
  1 high, 3 medium, 4 low, coverage 100 %, all fixed in the documents):
  - E1 (high, task citations of the setting's members) and C2: a Spec Kit format issue; not applicable to the legacy
    document.
  - E2 (no test that marks are painted before the candles): the legacy document did not state the order at all.
  - E3 (alerts missing from FR-006's test): the legacy document missed FR-006 more widely (row "Price range, sub-panes,
    drawings, view unchanged").
  - E4 (edge cases without a test: no candles, marks at the plot edge, a moment at a candle's start): the legacy test
    plan named "not before the first candle" only.
  - B1, C1 (SC-002's two taps), D1 (confirmation not recorded): not caught by the legacy document either.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. The implementation followed them
  member for member (data model, contract rules M1–M8, L1–L4, S1–S5, C1–C5, each with the test file it named); the one
  real difference between the formats, where the events are computed, was decided by the plan (per paint in the painter)
  and the timing test confirmed it cheap: 1 000 daily candles cost 91 µs more with 68 marks, 1 000 weekly candles
  376 µs more with 477 marks, against 1 ms allowed. The legacy design's choice would have needed the open item it
  listed (how far the empty area reaches) and a memo in `ChartScreen`; neither was needed. Its prediction of a changed
  `ChartScreen` was right in name only (one line).
- What the other format caught that this one missed: nothing the implementation needed. The legacy flow diagram (the
  switch reaching every open chart through one notification) is the clearer picture of US2 and was reused in
  `architecture.md` "Changing indicator settings". Two test mistakes found during implementation (a ΔT expectation for
  a year outside the clamped range; an ambiguous `BTCUSDT` finder with two markets) were in neither document.
- Recommendation: keep both. As in 022, the Spec Kit contract with named test files predicted the scope exactly; the
  legacy document stays useful as the independent check of the one design choice that differed.
