# Format Comparison: Colour and Size of Drawings

- Feature: `specs/013-drawing-color-size/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/drawing-style.md`, `quickstart.md`,
  `tasks.md` (36 tasks)
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 / FR-003 style per drawing, 9 colours, 4 widths, 4 text sizes, defaults = today | found (D1, D2) | found | same values (1.2 / 2 / 3 / 4; 10 / 12 / 14 / 18; blue first + `IndicatorConfig.palette`) |
| FR-002 controls only while selected, applied at once | found (D7, contract) | found | both: bottom sheet that stays open |
| FR-004 Fibonacci one colour and width, major / minor kept | found | found | the joining line's width differs: Spec Kit "as today, with the style's colour and width" (ambiguous), legacy `width / 1.2` (1 px at the default) |
| FR-005 note box, hit area, edge shift follow the text size | found (D4) | found | same mechanism (`noteBoxSize` → `ChartFrame.noteSize`) |
| FR-006 stored with the drawing, old data loads as default | found (D5) | found | both write `style` only when not default |
| FR-007 remembered style per kind, app-wide | found (D6) | found, plus an open item | Spec Kit decided that any restyle updates the kind's style; legacy left it open with the same proposal |
| FR-008 waiting alert dashed in own colour; amber axis mark stays | found (D3, contract) | found | see "axis price label" below |
| FR-009 restyle keeps position / text / alert | found | found | both: `withStyle()`, every `copyWith` carries the style |
| FR-010 texts in both languages, swatches only | found: 7 named `AppStrings` members | found: members described, not named | Spec Kit is more precise |
| Edge case: selection visible at every width | found (+0.8) | found (+0.8) | same |
| Edge case: style control not offered while a tool is active | found (contract "no tool is active") | found (widget test) | same |
| Edge case: unreadable style keeps the drawing | found | found | same |
| Edge case: colours readable, none equal to the background | found (palette reasoning) | found, plus a palette test | legacy adds an explicit test |
| Preview of an unfinished drawing in the remembered style | missing | found (`CandleChart.newDrawingStyle`) | not stated in the spec; without it a trend line is previewed blue and placed red. Legacy is right; worth adding to the plan |
| Axis price label of a horizontal line (today: box in `_colorOf()`, so amber while waiting, white text) | missing: only the alert mark is specified | found: box in the line colour, text black or white by luminance | Spec Kit leaves the box colour undefined once `_colorOf()` goes away; white text on the white or yellow swatch is unreadable. Legacy is right |
| Old builds rewriting a symbol drop its styles | not mentioned ("old builds ignore `style`") | mentioned and accepted | consistent with spec Assumptions |
| FR-011 / SC-005 automated tests | found (Constitution Check, quickstart) | found (Test Plan) | equivalent |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Where the style lives | field of `Drawing` | field of `Drawing` | no | |
| Size form | step 0–3 | step 0–3 | no | |
| Colour form | ARGB int, must be offered | ARGB int, must be offered | no | |
| Source file of `DrawingStyle` / `DrawingKind` | `lib/models/drawing.dart` | new `lib/models/drawing_style.dart` | yes | small; a separate file keeps `drawing.dart` (462 lines) from growing, Spec Kit avoids a new file |
| Constant names | `drawingColors`, `noteFontSizes`, fields `color` / `size` | `drawingPalette`, `noteTextSizes`, fields `colorValue` / `sizeStep` | yes (names) | Spec Kit names are authoritative |
| JSON member names | `{"color", "size"}` | `{"c", "s"}` | yes | Spec Kit's form is readable and matches the field names; it wins |
| Where the remembered style is applied | `AppState.addDrawing()` | `AppState.addDrawing()` (+ preview parameter) | partly | same rule; legacy also feeds the preview |
| Mutator name | `setDrawingStyle()` | `restyleDrawing()` | yes (name) | Spec Kit wins |
| Painting helper | `strokeOf()` → `(color, width, dashed)` | same | no | |
| Controls | `drawing-style` → `_StyleSheet` bottom sheet | same | no | keys `style-color-<i>`, `style-size-<i>` in both |
| Remembered-style key | `drawingStyles`, `"v": 1` | same | no | |

Alternatives considered: Spec Kit: 6 alternatives over D1, D5, D6, D7 (free values / picker, per-kind classes, always
writing `style`, applying in `ChartScreen`, popup menus, inline swatches) vs Legacy: 5 option tables with 12 options
(style location, size form, colour form, where the remembered style is applied, controls).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/drawing.dart` | yes | yes | yes: `DrawingKind`, `DrawingStyle`, offered values, `style` / `kind` / `withStyle()` on every kind |
| `lib/models/drawing_style.dart` (new) | no | yes | no (Spec Kit plan followed) |
| `lib/data/settings_store.dart` | yes | yes | yes: `loadDrawingStyles()` / `saveDrawingStyles()` |
| `lib/state/app_state.dart` | yes | yes | yes: `drawingStyleFor()`, `addDrawing()` applies it, `setDrawingStyle()` |
| `lib/widgets/candle_chart.dart` (painter) | yes | yes | yes: `strokeOf()`, `fibJoiningWidth()`, `labelTextOn()`, `noteFontSizes`; `_colorOf()` and `drawingColor` removed |
| `lib/widgets/candle_chart.dart` (`CandleChart.newDrawingStyle`, preview) | no (added after the comparison, D10) | yes | yes; also `DrawingTool.kind` (not predicted by either) |
| `lib/widgets/chart_frame.dart` | no (tests only) | no (tests only) | no (one test added) |
| `lib/screens/chart_screen.dart` | yes | yes | yes: `drawing-style`, `_StyleSheet`, `_toggleTool()` clears the selection, `newDrawingStyle` |
| `lib/l10n/app_strings*.dart` | yes | yes | yes: 7 members |
| `lib/state/alert_monitor.dart`, `lib/screens/alerts_screen.dart` | no | no (stated unchanged) | no |
| `specs/architecture.md`, `CLAUDE.md`, `specs/README.md` | yes | yes (`README.md` not named) | yes |

Diagrams: the legacy painting flow made the horizontal line's axis label visible as a separate step, which is how the
undefined label colour (and the white-on-yellow contrast problem) surfaced; the legacy component diagram also showed
`CandleChart` needing the remembered style for the preview. The Spec Kit contract's painting table is more precise per
part (Fibonacci labels at 10 pt, minor alpha) and names every new `AppStrings` member and UI key, which the legacy
document only describes.

## Effort

- Time or size of each format: Spec Kit about 330 lines over 5 files; legacy about 330 lines in one file with 4
  diagrams. Written in one session each.
- Issues found by `/speckit-analyze` (round 1, 2026-11-28; 2 HIGH, 3 MEDIUM, 2 LOW, all fixed):
  - I1 (HIGH) the spec claimed a tool already clears the selection; the code never did (only an interval switch).
    Neither format caught it: the legacy test plan also assumed it. Fixed: choosing a tool clears the selection.
  - I2 (HIGH) `strokeOf()` width undefined for notes. Neither format caught it (legacy kept the note border at 1 / 2
    in its data section but its painter test also said "today's widths" for every kind).
  - A1 (MEDIUM) Fibonacci joining line width ambiguous; the legacy document had already fixed it (`width / 1.2`), and
    that rule was taken over.
  - U1 (MEDIUM) `setDrawingStyle()` with an invalid style unspecified; the legacy flow had the "style valid?" check.
  - I3 (MEDIUM) US1 already implements the US3 colour rule; noted as an intended overlap.
  - C1, D1 (LOW) background colour named; design confirmation recorded.
- `/speckit-analyze` round 2: 2 LOW findings (wording), fixed before the tasks were committed.
- Implementation: 7 phases, `scripts/check.sh` passed after each (926 tests at the end). Deviations from tasks.md:
  `DrawingTool` gained a `kind` field so `ChartScreen` maps the active tool to its `DrawingKind` without names (T024);
  the US3 flow test sits in the `alerts` group, which has the live price helpers (T027); one 013 flow test placed its
  stored line at an in-view price after the first attempt used a price outside the fake data (no assertion changed).
- SC-004 (013): 50 drawings of every kind in mixed styles, some lines with waiting alerts: about 160 us without
  drawings, about 500 us with them (+0.34 ms, budget 2 ms).

## Verdict

- Which document predicted the implementation better, and why: after both gaps were folded in, the Spec Kit documents predicted the code almost exactly (file list, names, keys, texts; only `DrawingTool.kind` was unplanned). Before that fold-in, the legacy document predicted more of the implementation: the preview style and the axis label colour would otherwise have been found during implementation.
- What the other format caught that this one missed: before implementation, the legacy document caught two gaps in the
  Spec Kit design (preview style, axis price label colour and contrast); the Spec Kit documents fixed names, keys and
  texts that the legacy document left loose. Both gaps were taken into the Spec Kit documents on 2026-11-28 (research
  D10, D11; plan, data-model, contract) before `/speckit-tasks`.
- Recommendation: keep writing the legacy document from the spec before `/speckit-tasks`; its painting and component diagrams surface per-part visual details (labels, previews) that the Spec Kit plan summarised. Neither format caught assumptions about existing code (I1); `/speckit-analyze` against the code remains necessary.
