---

description: "Task list for 013-drawing-color-size"
---

# Tasks: Colour and Size of Drawings

**Input**: Design documents from `/specs/013-drawing-color-size/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. This feature adds no wrapper (research.md D8).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow)
- One Edit or Write per `.dart` file per message (CLAUDE.md item 6): an import or definition goes in its own edit,
  sent first; the edit that uses it follows in a later message, after the analyzer result. A task that touches
  several places of one file is several messages, or one Write of the whole file.

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- A phase that adds or changes a wrapper also ends with `scripts/integration_test.sh` (emulator and
  headless Chrome); the merge hook runs it again before every merge into `develop` and `main`. No phase of this
  feature does (research.md D8).
- Three failed rounds on the same problem: stop and report to the user.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Baseline; no new dependency (plan.md Technical Context, Constitution IV)

- [X] T001 Confirm the baseline on branch `013-drawing-color-size`: run `scripts/check.sh`; on failure read
  `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The style value on every drawing and its stored form; every story depends on it

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T002 Unit tests in test/models/drawing_test.dart (new group `DrawingStyle`): `DrawingStyle.defaultFor()` per
  kind (data-model.md `DrawingStyle.color`, `DrawingStyle.size`: blue `0xFF42A5F5`, size 0 for hline / trend / fib, 1
  for text); `drawingColors` has 9 distinct colours, the drawing blue first, then `IndicatorConfig.palette`, none
  equal to the chart background (the app's dark theme surface: `ColorScheme.fromSeed(seedColor: Color(0xFF2962FF),
  brightness: Brightness.dark).surface`, as built in lib/app.dart); `lineWidths` and `noteFontSizes` as in research.md D2; `toJson()` / `fromJson(json,
  kind)` round trip; unreadable parts (colour not in `drawingColors`, size outside 0–3, wrong types, missing members,
  not a map) each fall back to the kind's default without touching the other part; `==` / `hashCode`
- [X] T003 Unit tests in test/models/drawing_test.dart (new group `Drawing style`): `kind` of every kind matches its
  JSON type; every kind's JSON round trip with a non-default style; `style` absent in JSON → the kind's default
  (drawings stored before 013 equal their default-style drawing, SC-003); the default style is not written (stored
  bytes of unstyled drawings unchanged); an unreadable `style` keeps the drawing; `withStyle()` keeps id, points,
  price, text and alert (FR-009); `moveBy`, `withEnd`, `withText`, `withAlert`, `withId` keep the style; `==` differs by
  style (data-model.md `Drawing`)
- [X] T004 Add `DrawingKind` (hline / trend / fib / text with the JSON type names), `DrawingStyle` (data-model.md
  `DrawingStyle.color`, `DrawingStyle.size`; `defaultFor`, `copyWith`, `toJson`, `fromJson`, `==`, `hashCode`) and the
  constants `drawingColors`, `lineWidths`, `noteFontSizes` to lib/models/drawing.dart (definitions in their own edit,
  research.md D1, D2)
- [X] T005 Add `style` (default `DrawingStyle.defaultFor(kind)`), `kind` and `withStyle()` to `Drawing` and all four
  kinds in lib/models/drawing.dart, carried by every `copyWith`, part of `==` / `hashCode` / `toString`; `toJson()`
  writes `"style"` only when not default; `fromJson()` reads it with `DrawingStyle.fromJson(json['style'], kind)`
  (data-model.md `Drawing`, research.md D5, contracts/drawing-style.md "Stored data")
- [X] T006 [P] Store test in test/data/settings_store_test.dart: `saveDrawings()` / `loadDrawings()` keep the styles of
  every kind; a stored list from before 013 (no `style`) loads with defaults; one drawing with an unreadable `style`
  loads with the default and its neighbours are unaffected
- [X] T007 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Change the colour and size of a selected drawing (Priority: P1) 🎯 MVP

**Goal**: a selected drawing can be restyled from the tool row and is painted in its colour and size on every interval
and after a restart

**Independent Test**: place a trend line, select it, choose red and the thickest width: red and thicker on 1d and 1h
and after a restart; select a note, choose the largest text size: the box grows and taps on the larger box select it

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T008 [P] [US1] State tests in test/state/app_state_test.dart (group `setDrawingStyle`): unknown symbol or id →
  `false`, nothing changes; an invalid style (colour not in `drawingColors`, size −1 or 4) → `false`, nothing changes
  and nothing is written; same style → `true` without notifying or writing; a new style restyles only that drawing
  (position, text, alert unchanged, FR-009), notifies once and writes `drawings.<SYMBOL>`; a new `AppState` loaded from
  the same preferences has the style (SC-002 with 100 styled drawings over several symbols)
- [X] T009 [P] [US1] Painter helper tests in test/widget/drawing_stroke_test.dart (new): `CandleChartPainter.strokeOf()`
  for the default style of each kind gives today's colour `0xFF42A5F5` and today's widths: 1.2 / 2 when selected for
  horizontal lines, trend lines and Fibonacci, the box border 1 / 2 when selected for notes (SC-003); a line or
  Fibonacci style gives its colour and `lineWidths[size]`, +0.8 when selected, at every step (edge case "selection
  visible"); a note's border stays 1 / 2 at every text size; the Fibonacci joining line width
  `lineWidths[size] / 1.2` is 1 at the default (data-model.md "Painting");
  `labelTextOn()` gives white for the default blue and black for white and yellow (research.md D11);
  `noteBoxSize()` grows with each step of `noteFontSizes` for the same text (FR-005)
- [X] T010 [P] [US1] Frame tests in test/widget/chart_frame_test.dart: with `noteSize` from `noteBoxSize()` of an
  18 pt note anchored near the right plot edge, `noteRect()` is shifted left inside the plot and `hitDrawing()` hits a
  point inside the larger box that the 12 pt box would miss (FR-005, edge case)
- [X] T011 [US1] Widget flow tests in test/widget/app_flow_test.dart (group `drawing style`): no `drawing-style` without
  a selection (US1 scenario 5); with a drawing selected, choosing a tool clears the selection, so `drawing-style`,
  `drawing-alert`, `drawing-edit` and `drawing-delete` disappear and putting the tool away does not bring them back
  (edge case); select a trend line → `drawing-style` →
  `style-color-<i>` → `style-size-3` restyles it in three taps (SC-001) and the sheet `style-sheet` stays open with the
  choices marked; the chart's `CandleChartPainter.drawings` carries the new style at once (FR-002); a Fibonacci
  retracement and a horizontal line restyle the same way (US1 scenario 1); a note shows `drawingTextSizeLabel` and
  restyles text size (scenario 2); the style is kept after an interval switch and after rebuilding the app from the
  same preferences (scenario 3); drawings stored before 013 show and restyle (scenario 4); restyling keeps a line's
  alert (FR-009); the sheet texts in Traditional Chinese (from `AppStringsZhHant()`) and English (FR-010)

### Implementation for User Story 1

- [X] T012 [US1] Add `setDrawingStyle(symbol, id, style)` to lib/state/app_state.dart following the AppState mutator
  rules, rejecting an invalid style (data-model.md "Remembered styles" `AppState` paragraph and data-model.md
  `DrawingStyle.color`, `DrawingStyle.size`; restyling part only; remembering per kind follows in T022)
- [X] T013 [US1] Add `strokeOf(drawing, selected)` → `({Color color, double width, bool dashed})` and
  `labelTextOn(Color)` to `CandleChartPainter` in lib/widgets/candle_chart.dart (definitions in their own edit;
  research.md D3, D11, data-model.md "Painting"). `strokeOf()` always returns the drawing's own colour and `dashed`
  for a waiting alert, so from here on a waiting line is no longer amber; US3 (Phase 5) verifies this rule and removes
  the leftover `_colorOf()`
- [X] T014 [US1] Paint every drawing through `strokeOf()` in lib/widgets/candle_chart.dart: `_paintDrawing`,
  `_paintFib` (levels, minor levels and labels in the style colour and width; the joining line in the colour at
  `lineWidths[size] / 1.2`, FR-004), `_paintNote` (border width from `strokeOf()`),
  `_noteLabel` / `noteBoxSize` with `noteFontSizes[note.style.size]` and the style colour; the horizontal line's axis
  price box in its colour with `labelTextOn()` text; replace `noteFontSize` by `noteFontSizes`
  (contracts/drawing-style.md "Painting")
- [X] T015 [P] [US1] Add `drawingStyleTooltip`, `drawingStyleTitle`, `drawingColorLabel`, `drawingWidthLabel`,
  `drawingTextSizeLabel`, `drawingColorOption(int)`, `drawingSizeOption(int)` to lib/l10n/app_strings.dart, then
  implement them in lib/l10n/app_strings_zh_hant.dart and lib/l10n/app_strings_en.dart (contracts/drawing-style.md
  "UI"; definitions first, one edit per file per message)
- [X] T016 [US1] Make `_toggleTool()` clear `_selectedDrawingId` when it turns a tool on (research.md D7), and add the
  `drawing-style` button (selected drawing) and the private `_StyleSheet` bottom sheet
  (`style-sheet`; swatches `style-color-0`–`style-color-8` with semantics `drawingColorOption(i + 1)`; size choices
  `style-size-0`–`style-size-3` as a line of that width or "Aa" at that text size with semantics
  `drawingSizeOption(i + 1)`; current choices marked; each tap calls `setDrawingStyle()`, the sheet stays open and
  follows the drawing's new style) in lib/screens/chart_screen.dart (research.md D7, contracts/drawing-style.md "UI")
- [X] T017 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - New drawings start with the style used last (Priority: P2)

**Goal**: each kind remembers the style last chosen, app-wide and across restarts; new drawings and their previews
start with it

**Independent Test**: restyle a trend line red-thick, place a new trend line: red-thick (also its preview); place a
horizontal line: default; restart and place another trend line: still red-thick

### Tests for User Story 2

- [X] T018 [P] [US2] Store tests in test/data/settings_store_test.dart: `saveDrawingStyles()` / `loadDrawingStyles()`
  round trip of all four kinds; missing key, wrong version, not a map → empty map; one unreadable kind left out, the
  others read (data-model.md "Remembered styles")
- [X] T019 [P] [US2] State tests in test/state/app_state_test.dart (group `remembered drawing styles`):
  `drawingStyleFor()` is the default for a kind never restyled (US2 scenario 2); `setDrawingStyle()` on any drawing of a
  kind makes its style the remembered one of that kind only and writes `drawingStyles`; `addDrawing()` on any symbol
  gives the new drawing the remembered style of its kind whatever style it was passed with (scenario 1); a new
  `AppState` from the same preferences remembers every kind (scenario 3, SC-002)
- [X] T020 [US2] Widget flow tests in test/widget/app_flow_test.dart (group `drawing style`): after restyling a trend
  line, the preview of the next trend line (`CandleChartPainter.preview`) and the placed line have that style, a new
  horizontal line has the default, a note keeps its own kind's style; after rebuilding the app from the same
  preferences the next trend line still starts with it (research.md D10)

### Implementation for User Story 2

- [X] T021 [US2] Add `loadDrawingStyles()` / `saveDrawingStyles()` with key `drawingStyles` (`"v": 1`) to
  lib/data/settings_store.dart (data-model.md "Remembered styles", research.md D5)
- [X] T022 [US2] In lib/state/app_state.dart: load the remembered styles in `load()`, add `drawingStyleFor(kind)`, make
  `addDrawing()` apply it, and make `setDrawingStyle()` remember the style for the drawing's kind and write
  `drawingStyles` when it changes (research.md D6)
- [X] T023 [US2] Add `newDrawingStyle` (`DrawingStyle?`) to `CandleChart` in lib/widgets/candle_chart.dart and paint the
  preview of an unfinished drawing with it (research.md D10)
- [X] T024 [US2] Pass `newDrawingStyle: state.drawingStyleFor(kind)` for the active tool (null without one) from
  lib/screens/chart_screen.dart (research.md D10)
- [X] T025 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Alerts stay visible on coloured lines (Priority: P3)

**Goal**: a line with a waiting alert keeps its own colour and is dashed; the amber axis mark stays

**Independent Test**: colour a horizontal line green and set an alert: green and dashed with the alert mark; after it
fires once (triggered), green and solid

### Tests for User Story 3

- [X] T026 [P] [US3] Painter helper tests in test/widget/drawing_stroke_test.dart: `strokeOf()` of a horizontal line and
  of a trend line in every offered colour with a waiting alert → its own colour, `dashed: true` (US3 scenario 1);
  triggered and off → its own colour, solid (scenario 2); no alert → solid; Fibonacci and notes never dashed by
  `strokeOf()`
- [X] T027 [US3] Widget flow test in test/widget/app_flow_test.dart (group `alerts`, which has the live price helpers): a green horizontal line
  with an alert set keeps its colour in the painter's drawings with the alert waiting; after
  `FakeRepository.pushPriceToAll()` crosses it once (repeat once → triggered) it is still green; the axis mark shows
  through the existing alert-mark painting (FR-008)

### Implementation for User Story 3

- [X] T028 [US3] In lib/widgets/candle_chart.dart remove `_colorOf()`; `alertColor` is used only by
  `_paintAlertMark()`; confirm `strokeOf()` keeps the drawing's colour while `dashed` follows the waiting alert
  (research.md D3, contracts/drawing-style.md "Painting")
- [X] T029 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Performance (SC-004)

**Purpose**: mixed styles keep the paint budget

- [X] T030 Add a case to test/widget/candle_chart_paint_test.dart: 50 drawings of all kinds in mixed colours, widths
  and text sizes (some lines with waiting alerts) add at most 2 ms per paint, with the label cache on (research.md D9)
- [X] T031 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 7: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T032 Update `specs/architecture.md` as listed in plan.md Design Delta: component diagram (style sheet,
  `DrawingStyle`), the drawing flow (style applied on placing; restyling), Stored Data (`style`, `drawingStyles`),
  Decision Log (013: waiting alert dashed in its own colour); add 013 to the index in `specs/README.md`
- [X] T033 Dual design documents: update specs/013-drawing-color-size/format-comparison.md with what the
  implementation actually changed (Implementation Scope actual column, `/speckit-analyze` findings, Verdict) and the
  Decision Log of specs/013-drawing-color-size/legacy-design.md
- [X] T034 Update `CLAUDE.md`: "Architecture" lines of `drawing.dart`, `settings_store.dart`, `app_state.dart`,
  `candle_chart.dart`, `chart_screen.dart` and the tests; "Drawings and alerts" (style on drawings, remembered style per
  kind, waiting alert dashed in its own colour); Roadmap "Done" entry for 013
- [X] T035 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [X] T036 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3)
  - US2 uses `setDrawingStyle()` (T012) and the style sheet (T016) of US1 to restyle; its own rules (remembering,
    `addDrawing()`, preview) are independent of US1's painting
  - US3 overlaps US1 on purpose: `strokeOf()` (T013) already keeps a waiting line's own colour, because one helper
    decides colour and dash; US3 adds the tests that pin the rule (T026, T027) and removes `_colorOf()` (T028)
- **Performance (Phase 6)**: after US1–US3 (all painting changes in place)
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- In lib/widgets/candle_chart.dart, lib/state/app_state.dart and lib/screens/chart_screen.dart, a definition goes in
  its own edit before the edit that uses it (one edit per file per message)
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2: T006 (settings store test) alongside T002 / T003 (model tests)
- US1: T008, T009, T010 in different test files; T015 (strings) alongside T012–T014
- US2: T018 and T019
- US3: T026 alongside T027

---

## Parallel Example: User Story 1

```text
Task: "State tests for setDrawingStyle in test/state/app_state_test.dart"          (T008)
Task: "strokeOf / labelTextOn / noteBoxSize tests in test/widget/drawing_stroke_test.dart" (T009)
Task: "noteRect / hitDrawing for a larger note in test/widget/chart_frame_test.dart" (T010)
Task: "AppStrings members in the three l10n files"                                  (T015)
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: Test User Story 1 independently, report to the user

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → report
3. Add User Story 2 → Test independently → report
4. Add User Story 3 → Test independently → report
5. Performance, then documentation and handoff

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
