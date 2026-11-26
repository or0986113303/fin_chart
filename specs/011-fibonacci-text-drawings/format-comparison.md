# Format Comparison: Fibonacci Retracement and Text Notes

- Feature: `specs/011-fibonacci-text-drawings/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/drawing-tools.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Eleven ratios and the level formula (FR-003) | found | found | same |
| Non-positive levels hidden | found | found | same |
| Points kept in the order set | found (D2) | found (stored as `first` / `second`) | same; both use `first` / `second` since the design confirmation |
| Equal moments: second tap ignored, tool keeps waiting | found (D8) | found (flow diagram) | same |
| Note text 1–100 characters, trimmed, line breaks | found (D7) | found | legacy leaves the counting unit open |
| Note box readable at the right edge | found (D4) | missing | legacy only states "labels readable at the plot edges" |
| Fibonacci labels kept inside the plot area | found (D3) | missing | legacy has no label placement |
| Edit only for notes, alert only for lines | found | found | same |
| Alert list never shows the new kinds | found | found | same |
| SC-002 with mixed kinds | found (D5, paint test case) | found (test plan) | Spec Kit also plans a label cache |
| `.gitignore` housekeeping | found | found | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Restricting alerts to lines | sealed `LineDrawing` owns the alert; `Drawing.alert` getter kept (D1) | `canAlert` flag on every drawing, extra switch arms | yes | Spec Kit makes FR-008 a type rule; legacy is a smaller change with unreachable arms |
| Note box for hit tests | `noteSize` function passed into the pure `ChartFrame`, `noteRect()` shared (D4) | measurement helper called by both painter and frame | partly | both measure with `TextPainter`; Spec Kit keeps `ChartFrame` free of text layout |
| Editing a note | edit button (D6) | edit button | no | |
| Placing a note | `onPlaceNote(ChartPoint)` callback, page opens the dialog (D6) | page opens the dialog (callback not named) | no | |
| Note length unit | user-perceived characters via `package:characters`, made a direct dependency (D7) | open item | yes | legacy defers it; Spec Kit records a dependency change |
| Fibonacci JSON keys | `a` / `b` (as for trend lines) | `first` / `second` | yes | legacy names are clearer; the owner chose `first` / `second` at design confirmation (2026-11-26), Spec Kit documents updated |
| Note JSON key for the anchor | `at` | `point` | yes | naming only |
| Label layout cache | planned, measured by the paint test (D5) | not mentioned | yes | |
| Two-point placement code shared with trend lines | yes (`_pendingStart`, D8) | implied by the flow | partly | |

Alternatives considered: Spec Kit: 2–3 per decision in research.md (D1–D9) vs Legacy: 2–3 options for three decisions.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/drawing.dart` | yes | yes | yes: `LineDrawing`, `FibRetracement`, `TextNote`, JSON |
| `lib/models/alert.dart` | yes | yes | yes: `alertLevel(LineDrawing, …)` (one line) |
| `lib/util/format.dart` (`formatRatio`) | yes | no | yes |
| `lib/widgets/chart_frame.dart` | yes | yes | yes: `noteSize`, `noteRect()`, two `hitDrawing()` cases |
| `lib/widgets/candle_chart.dart` | yes | yes | yes: tools, `_pendingStart`, `onPlaceNote`, painting, label cache, `noteBoxSize()` |
| `lib/screens/chart_screen.dart` | yes | yes | yes: two tool buttons, `drawing-edit`, `_NoteDialog` |
| `lib/screens/alerts_screen.dart` | yes | yes | yes: one line (type `LineDrawing`); no extra switch arm as legacy predicted |
| `lib/state/app_state.dart` | yes | yes | yes: alert mutators and `alertDrawings` take lines only |
| `lib/state/alert_monitor.dart` | yes | yes | yes: four lines |
| `lib/l10n/app_strings*.dart` | yes | yes | yes: five members |
| `pubspec.yaml` / `pubspec.lock` (`characters`) | yes | no | yes: direct dependency, same locked version |
| `.gitignore` | yes | yes | yes |

No file outside both predictions changed (tests aside: `drawing_test`, `format_test`, `chart_frame_test`,
`app_state_test`, `app_flow_test`, `candle_chart_paint_test`). Tests grew from 697 to 751.

Diagrams: the legacy flow diagram shows the selection branch (which buttons appear for which kind) in one picture; the
Spec Kit documents state it as a table in the contract. The legacy component diagram adds a separate measurement
component that the Spec Kit design folds into the painter.

## Measurements

- SC-002 (T022, 2026-11-26, three runs): one paint without drawings about 220 us; with 50 Fibonacci retracements
  about 4 760 us without the label cache (+4.5 ms, over the 2 ms limit) and about 840 us with it (+0.6 ms). The cache
  of research D5 is needed; the legacy design, which has no cache, would have failed SC-002.
- SC-002 (T033, 2026-11-26): one paint without drawings about 160 us; with 50 mixed drawings (17 Fibonacci
  retracements, 17 notes with wrapped and multi-line texts, 8 horizontal and 8 trend lines) about 530 us (+0.4 ms).
- SC-001 of 010 during US2 (T024–T034): every analyzer error right after an edit was expected and fixed by the next
  edit, none came from two edits of one file in one message: the `TextNote` tests written before the class (test
  first), the three `switch` statements over the sealed `Drawing` that lacked a `TextNote` case once the class existed
  (`hitDrawing()`, `_movedTo()`, `_paintDrawing()`), and `_onTap()` after `DrawingTool.text` was added on its own. The
  "not used yet" information came up for `_NoteDialog`, `_placeNote()` and `_editSelectedNote()` until their use.
  Two new flow tests failed on their own first run (a missing `pump()` before tapping save, and an exact price
  comparison after a drag); both were fixed in the new tests, no existing assertion changed.
- Manual validation (T039, 2026-11-26): the owner ran quickstart.md steps 1–10 on the web and on Android; done, no
  issue reported.

## Effort

- Time or size of each format: Spec Kit about 430 lines over five documents; legacy about 230 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 (2026-11-26): 0 CRITICAL,
  0 HIGH, 4 MEDIUM, 5 LOW, all fixed. C1 (no test for the placement preview) and C2 (flat retracement selectable): the
  legacy test plan misses them too. I1 (FR-010 named a "length hint" text that the design shows as numbers): the legacy
  document repeats the spec wording. A1 (label cache measurement order): legacy has no cache. C3–C6 (far extension
  levels and the price range, a note in the empty area, zoom / scroll, note text after a language switch): not in the
  legacy test plan. I2: a stale note in this document. Round 2 (2026-11-26): no findings.

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. Every file it named changed and nothing else
  did; the members in data-model.md (`LineDrawing`, `noteRect()`, `onPlaceNote`, `_pendingStart`, `_NoteDialog`) were
  built as written. The legacy design named the same screens and widgets but missed `format.dart` and the
  `characters` dependency, and its `canAlert` flag would have meant switch arms that the sealed `LineDrawing` made
  unnecessary (`alerts_screen.dart` and `alert_monitor.dart` changed by a type only). Most decisive was the label
  cache: absent from the legacy design, measured as required (+4.5 ms without it, over the 2 ms limit).
- What the other format caught that this one missed: the legacy JSON key names `first` / `second`, adopted at design
  confirmation, and the one-picture flow of which buttons a selected kind shows, which made the contract table easier
  to review. Its open item on character counting was the same question Spec Kit settled in D7.
- Recommendation: keep Spec Kit authoritative; for drawing features the measurement-driven decisions (paint cost, hit
  geometry) are where the legacy format falls short, while its naming and its single flow picture remain worth reading
  at design confirmation.
