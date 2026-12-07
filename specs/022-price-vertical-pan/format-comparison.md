# Format Comparison: Vertical Movement of the Price Pane

- Feature: `specs/022-price-vertical-pan/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/price-pan.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the "Implementation Scope" actual column and
> the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Vertical drag past a threshold moves the range, diagonally with the time pan | found (FR-002, G1–G2) | found | same |
| Threshold measured from the press; prices follow the pointer exactly | found (research D3, G2) | found (flow diagram) | Spec Kit explains why `focalPointDelta` alone would lose the slop |
| Moved range fixed during pans, zooms, live updates | found (FR-003, G7, R1) | found | same |
| Pinch ends the vertical part of a gesture | found (G6) | missing | legacy did not consider two pointers |
| Limits: zero and 10 × highest high; a base already below zero | found (L1–L4) | found (zero and 10 ×) | only Spec Kit covers the fitted range's padding below zero and the wall without dead zone |
| Fit button, one tap, translated tooltip | found (U1–U2) | found | same |
| Reset on load, interval switch, reset, reopen; never stored | found (R2–R3, FR-009) | found | legacy adds a test that no key is written |
| Drag on the selected drawing still moves the drawing | found (G5) | found (flow) | same |
| Crosshair unchanged | found (D8, after a spec correction) | not mentioned | |
| 10 % frame budget | found (SC-004, perf test) | found | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where the state lives | `_CandleChartState._movedRange` | chart widget state | no | |
| Absolute range vs offset | absolute (D2) | absolute (option B over A) | no | both reject the drifting offset |
| Pure helpers | `PriceRange` value class + `movePriceRange()` + `PricePan` drag object | record `(double, double)` + two functions | yes (shape) | Spec Kit's value class gives `==` for `shouldRepaint`; a record would also compare by value |
| Fit control | `IconButton` `price-fit`, bottom-right of the price pane (D6) | "fit button", place not fixed | partly | |
| Stored data | none | none | no | |

Alternatives considered: Spec Kit: 2–3 per decision in `research.md` (D1–D7) vs Legacy: 3 overall options (A–C).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/widgets/price_pan.dart` (new) | yes | yes (unnamed file) | |
| `lib/widgets/chart_frame.dart` | yes | yes | |
| `lib/widgets/candle_chart.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `lib/screens/chart_screen.dart` | no | no | |
| `test/widget/price_pan_test.dart`, `price_pan_flow_test.dart`, `price_pan_perf_test.dart` | yes | yes (unnamed) | |
| `specs/architecture.md`, `CLAUDE.md` | yes | no | |

Diagrams: the legacy flow diagram shows the per-drag decision (drawing move / sub-pane / threshold) in one picture,
which the Spec Kit documents spread over the contract's G rows and the data model's state diagrams.

## Effort

- Spec Kit: plan, research (10 decisions), data model, contract (4 tables), quickstart; legacy: one document.
- Issues found by `/speckit-analyze` (first run, 8 findings, all fixed before implementation): a field of `PricePan`
  not cited by its implementing task (H1); FR-003 naming "loads of older candles", which the app does not have and which
  FR-009 resets (I1); FR-005 still naming a crosshair price after the spec correction (I2); a test asserting canvas
  axis label text that widget tests cannot read (U1); the edge cases "very small prices" and "no candles" without a test
  (C1, C2); alert marks only indirectly covered (C3); a vague FR-010 (A1). The legacy document caught none of them: it
  has no requirement ids, field citations or per-task tests, and it also lists no test for the two edge cases.
  Second run: the user story text still naming a crosshair price (I3) and the decimals edge case (C4). Third run, after
  a full reread: FR-004 stating the zero limit without the exception the contract makes for a fitted range already
  below zero (I4); a test "no stored key changes" that the first view report of a freshly opened chart would break
  (U2); a task pointing at wording only found in the conversation (U3); the live-update refit after "fit prices" untested
  (C5). The legacy document states the limits like the first FR-004 and plans the same "no key written" test, so it
  shares I4 and U2. Fourth run: SC-001 asked for a price 50 % above the candles in two gestures, which a move that keeps
  the price per pixel cannot reach on real hourly charts (U4); the owner chose to restate it relative to the visible
  range and leave vertical zoom to a later feature. The legacy document has no such criterion, so it neither caught nor
  shared it.

## Verdict

(after implementation)
