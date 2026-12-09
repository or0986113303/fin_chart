# Format Comparison: Adjustable Pane Heights

- Feature: `specs/028-pane-height-resize/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/pane-resize.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Drag a border, only the two neighbours change (FR-001) | found (B1, L3) | found | same |
| Limits 30 %–90 % / 8 %–50 % (FR-002) | found (L1) | found | same |
| Touch target and feedback (FR-003) | found: 12 px each side, primary colour 2 px, `resizeRow` cursor (B10, B11) | found: "a few pixels", highlighted border, cursor | Spec Kit states numbers that a test can check |
| A border press does nothing else (FR-004) | found (B4–B7) | found (flow) | same |
| App-wide per kind, reset / make default leave it (FR-007, FR-008) | found (S2–S6, P1–P2) | found | same |
| Scaled when the shares do not fit (FR-011) | found (S3, stored value unchanged) | found | same |
| What is saved after a drag | found: every shown kind's displayed share (research D5) | partly: "store paneHeights", which shares not said | Spec Kit covers the jump of untouched panes on a scaled chart |
| Double tap without delaying single taps (FR-009) | found (D7, B9) | found (option B cons) | same |
| Tappable legend inside the border zone | missing at first; added as research D12 / contract B12 | found (Open Items) | the legacy document caught an overlap the first Spec Kit draft missed |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Gesture mechanism | pointer events in the chart's `Listener` (D6) | the same (option B) | no | both rejected per-border handle widgets for the arena contest |
| Stored form | share per sub-pane kind, price = rest (D1) | the same | no | |
| Where the pure logic lives | free functions `resolveSubShares()` / `resizeBorder()` next to `PaneHeights` | methods `sharesFor()` / `moveBorder()` on `PaneHeights` | naming | equivalent; Spec Kit names are used |
| Kind of a sub-pane | `SubPane.pane` | `SubPane.kind` | naming | Spec Kit reuses the `ChartPane` word of the pane order |
| `PaneLayout.subHeight` | removed, `subPaneHeight(k)` | `subPaneHeight(k)`, the old getter not mentioned | partly | Spec Kit lists the two test lines that use the getter |
| Performance check | timing test against a pan frame (D11) | timing of a drag frame, no ratio | partly | Spec Kit gives the 1.1 × budget |

Alternatives considered: Spec Kit: 2–3 per decision across D1–D11 in `research.md` vs Legacy: 3 options for the
gesture.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/pane_heights.dart` (new) | yes | yes | yes |
| `lib/widgets/candle_chart.dart` (`PaneLayout`, `SubPane`, `CandleChart`, painter) | yes | yes | yes (most lines are the re-indented `Stack` under the new `MouseRegion`) |
| `lib/state/app_state.dart` | yes | yes | yes |
| `lib/data/settings_store.dart` | yes | yes | yes |
| `lib/screens/chart_screen.dart` | yes | yes | yes |
| `test/widget/price_pan_flow_test.dart` (two gesture positions) | yes | no | yes |
| `test/models/pane_heights_test.dart`, `test/widget/pane_layout_test.dart`, `test/data/settings_store_test.dart`, `test/state/app_state_test.dart`, `test/widget/pane_resize_flow_test.dart`, `test/widget/pane_resize_perf_test.dart` | yes | yes (by kind of test, no file names) | yes |
| anything else | no | no | no |

Changes during implementation, recorded in the Spec Kit documents first:
- research D3: the scaling of shares that do not fit applies to the part above 8 %, not the whole share (the first
  draft could take a share below 8 %, for example 50 %, 50 %, 8 %). Neither format had caught it; the unit test for
  that case was written from the corrected rule.
- research D7: the border follows the pointer only past the touch slop, so a jittering tap changes no height and counts
  as a border tap; the double tap is measured with pointer time stamps. Neither format had said how a tap is told from
  a drag.
- data-model: `CandleChart.paneHeights` is nullable (`PaneHeights.empty` is not a constant).

Diagrams: the legacy flow diagram shows the double tap and the "tap without change" path in one picture; the Spec Kit
contract states them as separate rows (B5, B9).

## Effort

- Spec Kit documents: plan, research (11 decisions), data model, contract, quickstart; legacy: one document of similar
  length to the research.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: four in the first round (task
  citations of data-model fields, FR-003's 24 px touch target against D12's 12 px, drawing changes missing from a
  test task, a task order note); the legacy document caught none of them, as they are about consistency between the
  Spec Kit documents themselves. The second round was clean.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. They named every file that
  changed, including the two gesture positions in `price_pan_flow_test.dart`, and their contract rows (B1-B12, L, S, P)
  became the widget tests one for one. The legacy document predicted the same production files and the same gesture
  mechanism, but without the numbers (zone size, slop, timing) a test needs.
- What the other format caught that this one missed: the legacy document's Open Items found the overlap of the border
  zone with the MVRV / stablecoin retry legends, which became research D12 and contract B12 before implementation.
  Neither format caught the scaling error of D3 or the tap-versus-drag rule of D7; both were found while writing
  tests and fixed in the Spec Kit documents first.
- Recommendation: keep both. The independent second design again found a real gap (as in earlier features); for
  gesture features, a plan should state how a tap is told from a drag.
