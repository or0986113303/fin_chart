---

description: "Task list for 011-fibonacci-text-drawings"
---

# Tasks: Fibonacci Retracement and Text Notes

**Input**: Design documents from `/specs/011-fibonacci-text-drawings/`

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. A change that cannot be tested automatically gets a task stating how
it is verified instead.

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
- Three failed rounds on the same problem: stop and report to the user.
- SC-001 of 010: note every analyzer error reported right after an edit and whether it came from the order of edits
  within one message (for the handoff note, T040).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies and repository housekeeping

- [ ] T001 Add `characters` as a direct dependency in pubspec.yaml with the constraint matching the version already in
  pubspec.lock, run `flutter pub get` through the scripts' environment, and confirm with `scripts/lock_report.sh` that
  only its dependency kind changed (reason: research.md D7, Constitution IV, approved by the owner on 2026-11-26)
- [ ] T002 Keep the pending `.gitignore` lines (`# Widget Preview related`, `.widget_preview/`) unchanged in .gitignore
  so they are committed with this feature (plan.md Summary, Housekeeping)
- [ ] T003 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Restrict alerts to lines by type (research.md D1) without changing any behaviour, so both new kinds can be
added without alert code

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T004 Introduce `sealed class LineDrawing extends Drawing` in lib/models/drawing.dart: `Drawing` keeps `id` and an
  abstract `Alert? get alert` getter (data-model.md `Drawing.alert`); the `alert` field and `withAlert()` move to
  `LineDrawing` (data-model.md `Drawing.withAlert()`); `HorizontalLine` and `TrendLine` extend `LineDrawing`; JSON,
  equality and behaviour unchanged
- [ ] T005 Narrow `alertLevel()` to `LineDrawing` in lib/models/alert.dart (data-model.md "alertLevel")
- [ ] T006 Type `AppState.alertDrawings` with `LineDrawing` and make `setAlert()`, `deleteAlert()` and `updateAlert()`
  return `false` without notifying or writing for a drawing that is not a `LineDrawing`, in lib/state/app_state.dart
  (data-model.md `AppState.alertDrawings`, `AppState.setAlert()`)
- [ ] T007 [P] Switch on `LineDrawing` where the alert code needs the line kind, in lib/state/alert_monitor.dart and
  lib/screens/alerts_screen.dart; in lib/screens/chart_screen.dart `_openAlertSheet()` uses only a `LineDrawing`
- [ ] T008 Confirm that no existing test changed: `scripts/assertion_report.sh` lists nothing for this phase
  (plan.md Constitution Check III)
- [ ] T009 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - Draw a Fibonacci retracement (Priority: P1) 🎯 MVP

**Goal**: Fibonacci retracements placed in two taps with a preview, eleven labelled levels, moved by either end or as a
whole, deleted, stored per symbol and shown on every interval; never an alert

**Independent Test**: on BTCUSDT 1h set a retracement from 50 000 to 52 000: levels 52 000 (0) … 50 000 (1) and the
extensions 48 764 … 42 764; switch to 4h and restart: unchanged; ETHUSDT shows none (spec.md US1)

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T010 [P] [US1] Model tests in test/models/drawing_test.dart: `FibRetracement` JSON round trip with keys `first` /
  `second` (data-model.md "Stored data" `fib`), points never reordered when `second` is earlier
  (data-model.md `FibRetracement.first`, `FibRetracement.second`), `isValid` for equal moments and invalid prices
  (data-model.md `FibRetracement.isValid`), `levels` for a rising (50 000 → 52 000, spec.md US1 values), falling and flat
  range and with non-positive extension levels left out (data-model.md `FibRetracement.levels`, `fibRatios`), `moveBy` and
  `withEnd` (data-model.md `FibRetracement.withEnd`), `alert` always null and an `alert` member in its JSON ignored,
  unreadable `fib` entries → null; the stored form of `hline` and `trend` unchanged
- [ ] T011 [P] [US1] `formatRatio()` tests in test/util/format_test.dart for all eleven ratios (data-model.md
  "formatRatio")
- [ ] T012 [P] [US1] `hitDrawing()` tests in test/widget/chart_frame_test.dart: near `first` → end 0, near `second` →
  end 1, on a level segment or the joining line → whole drawing, beside a level but outside the time span → no hit, a
  later drawing over a retracement wins, a flat retracement (equal prices) is hit (data-model.md "ChartFrame"
  `hitDrawing()`); `CandleChartPainter.frame()` gives the same price range (`lo` / `hi`) with and without a retracement
  whose extension levels lie far outside it (spec.md Edge Cases)
- [ ] T013 [P] [US1] State tests in test/state/app_state_test.dart: adding, moving and removing a `FibRetracement`
  stores `drawings.<SYMBOL>`; a flat retracement (equal prices) is accepted by `addDrawing()`; `setAlert()` /
  `deleteAlert()` / `updateAlert()` return false for it without notifying; `alertDrawings` never lists it
  (contracts/drawing-tools.md "AppState")
- [ ] T014 [US1] Widget flows in test/widget/app_flow_test.dart: `tool-fib` places a retracement in three taps (tool,
  first, second), the tool is put away; after the first tap the painter's `preview` is a `FibRetracement` from the
  first point, and it is null again after placing or changing the tool (FR-002); a second tap at the first point's
  moment keeps waiting; changing the tool or
  the interval drops the pending point; selecting it shows `drawing-delete` but no `drawing-alert`; dragging an end and
  the body moves it; panning and zooming without a tool leave the stored retracement unchanged (SC-004); interval
  switch and restart keep it; tooltip in both languages (contracts/drawing-tools.md
  "CandleChart", "ChartScreen")

### Implementation for User Story 1

- [ ] T015 [US1] Add `FibRetracement`, `fibRatios` and its `fromJson` / `toJson` branch (type `fib`, keys `first` /
  `second`) in lib/models/drawing.dart (data-model.md "FibRetracement": `first`, `second`, `isValid`, `levels`,
  `start` / `end`, `moveBy`, `withEnd`, `alert`)
- [ ] T016 [P] [US1] Add `formatRatio()` in lib/util/format.dart (data-model.md "formatRatio")
- [ ] T017 [P] [US1] Add `toolFibonacci` to lib/l10n/app_strings.dart, then lib/l10n/app_strings_zh_hant.dart and
  lib/l10n/app_strings_en.dart (contracts/drawing-tools.md "AppStrings")
- [ ] T018 [US1] Extend `hitDrawing()` for `FibRetracement` in lib/widgets/chart_frame.dart (research.md D3)
- [ ] T019 [US1] In lib/widgets/candle_chart.dart: `DrawingTool.fib` (data-model.md "DrawingTool"); `_trendStart` →
  `_pendingStart` shared by both two-point tools with the Fibonacci preview and the "same moment keeps waiting" rule
  (research.md D8); `_movedTo()` for `FibRetracement` ends and body
- [ ] T020 [US1] Paint `FibRetracement` in `CandleChartPainter` in lib/widgets/candle_chart.dart: level segments over
  the time span (0, 0.5, 1 solid, others thinner), `<ratio> (<price>)` labels kept inside the plot area, dashed joining
  line, handles when selected, non-positive levels skipped (research.md D3); label layouts through a bounded cache
  (research.md D5)
- [ ] T021 [US1] In lib/screens/chart_screen.dart: `tool-fib` button (tooltip `toolFibonacci`); `drawing-alert` shown
  only when the selected drawing is a `LineDrawing` (contracts/drawing-tools.md "ChartScreen")
- [ ] T022 [US1] SC-002: add a case with 50 Fibonacci retracements (550 labels) to test/widget/candle_chart_paint_test.dart,
  same 2 ms limit; measure once with the label cache bypassed and once with it, and record both numbers in
  format-comparison.md (the cache stays; research.md D5)
- [ ] T023 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Write a text note on the chart (Priority: P2)

**Goal**: Notes placed with one tap and a dialog, drawn as a box at their anchor, moved, edited and deleted, stored per
symbol; never an alert

**Independent Test**: on BTCUSDT 1h put a note "breakout", switch to 1d and restart: same text and place; edit it to
"false breakout": kept after a restart (spec.md US2)

### Tests for User Story 2

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T024 [P] [US2] Model tests in test/models/drawing_test.dart: `TextNote` JSON round trip (data-model.md "Stored
  data" `text`), `isValid` for empty, spaces only, 100 and 101 characters and an emoji or combined character counted
  once (data-model.md `TextNote.isValid`, `TextNote.maxLength`), line breaks kept (data-model.md `TextNote.text`),
  `moveBy`, `withText` (data-model.md `TextNote.withText`), `alert` always null, unreadable `text` entries → null
- [ ] T025 [P] [US2] `ChartFrame` tests in test/widget/chart_frame_test.dart with a fixed `noteSize` function:
  `noteRect()` left edge at the anchor and centred on it, shifted left at the right edge; `hitDrawing()` inside the box
  (inflated by 4 px) and at the anchor → the note; without `noteSize` only the anchor hits; a note anchored in the empty
  area right of the newest candle keeps its x from `xOfTime()` when a candle is appended (data-model.md
  `ChartFrame.noteSize`, `ChartFrame.noteRect()`)
- [ ] T026 [P] [US2] State tests in test/state/app_state_test.dart: adding, editing (`updateDrawing` with `withText`),
  moving and removing a `TextNote`; `setAlert()` false for it; an invalid text is refused by `addDrawing()`
- [ ] T027 [US2] Widget flows in test/widget/app_flow_test.dart: `tool-text` then a tap opens `note-dialog` with title
  `noteAddTitle`; `note-save` disabled for empty or spaces; `note-cancel` creates nothing and puts the tool away; typing
  `breakout` and saving creates the note with the trimmed text; `note-field` stops at 100 characters; selecting the note
  shows `drawing-edit` and `drawing-delete` but no `drawing-alert`; edit with save changes the text, edit with cancel
  keeps it; restart keeps it; English and Traditional Chinese texts, and the note text unchanged after switching the
  language (FR-010) (contracts/drawing-tools.md "ChartScreen")

### Implementation for User Story 2

- [ ] T028 [US2] Add `TextNote` and its `fromJson` / `toJson` branch (type `text`, keys `at` / `text`) in
  lib/models/drawing.dart, counting characters with `package:characters` (data-model.md "TextNote": `at`, `text`,
  `isValid`, `maxLength`, `moveBy`, `withText`, `alert`)
- [ ] T029 [P] [US2] Add `toolText`, `noteAddTitle`, `noteEditTitle`, `noteHint` to lib/l10n/app_strings.dart, then
  lib/l10n/app_strings_zh_hant.dart and lib/l10n/app_strings_en.dart (contracts/drawing-tools.md "AppStrings")
- [ ] T030 [US2] Add `noteSize`, `noteRect()` and the `TextNote` case of `hitDrawing()` in lib/widgets/chart_frame.dart
  (data-model.md "ChartFrame"; research.md D4)
- [ ] T031 [US2] In lib/widgets/candle_chart.dart: `DrawingTool.text` and `CandleChart.onPlaceNote` (data-model.md
  "CandleChart" `onPlaceNote`); `_movedTo()` for notes; paint notes (box, wrapped text up to 180 px, anchor dot, border
  when selected) through the label cache; `CandleChartPainter.frame()` passes `noteSize` measured the same way
  (research.md D4, D5)
- [ ] T032 [US2] In lib/screens/chart_screen.dart: `tool-text` button; `_NoteDialog` (own `TextEditingController`,
  `note-field` with `maxLength` `TextNote.maxLength`, `minLines` 1, `maxLines` 4, `note-save` enabled for a non-empty
  trimmed text, `note-cancel`); `onPlaceNote` → dialog → `addDrawing()`; `drawing-edit` for a selected `TextNote` →
  dialog with the current text → `updateDrawing()`; the tool is put away after save or cancel (research.md D6, D7;
  contracts/drawing-tools.md "ChartScreen")
- [ ] T033 [US2] SC-002: add a case with 50 mixed drawings (Fibonacci retracements, notes, lines) to
  test/widget/candle_chart_paint_test.dart, same 2 ms limit (research.md D5)
- [ ] T034 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Both user stories work independently

---

## Phase 5: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T035 Update `specs/architecture.md` as listed in plan.md Design Delta: component diagram, "Painting the chart",
  "Placing and moving a drawing", `Drawing` class diagram (`LineDrawing`, `FibRetracement`, `TextNote`), `ChartFrame` /
  `CandleChart` / `ChartScreen` members, Stored Data (`drawings.<SYMBOL>` entry types), Decision Log
- [ ] T036 [P] Add the 011 row to the index in specs/README.md
- [ ] T037 Dual design documents: update `format-comparison.md` (Implementation Scope actual column, Effort,
  `/speckit-analyze` findings, Verdict) and the Decision Log of `legacy-design.md`
- [ ] T038 Update `CLAUDE.md`: tree entries of `drawing.dart`, `alert.dart`, `format.dart`, `chart_frame.dart`,
  `candle_chart.dart`, `chart_screen.dart`, the test folders; the "Drawings and alerts" convention (alerts on lines only,
  `LineDrawing`, note boxes through `ChartFrame.noteRect()`); Roadmap (Fibonacci and text done)
- [ ] T039 Manual validation: the owner runs quickstart.md steps 1–10 on the web and on Android; record the result in
  format-comparison.md
- [ ] T040 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including the SC-001 statement of 010
  (whether any analyzer error right after an edit came from the order of edits within one message)
- [ ] T041 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2)
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority
- US1: T015 → T018 → T019 → T020 → T021 (T016, T017 any time before T020 / T021)
- US2: T028 → T030 → T031 → T032 (T029 any time before T032); US2 paints through the label cache added in T020; its
  model, frame and page changes do not depend on other US1 code

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Tests for a user story marked [P] can be written together: T010–T013 (US1), T024–T026 (US2)
- T016 and T017 (US1), T029 (US2) are independent of the model and chart tasks
- Two tasks on the same `.dart` file are never parallel (one Edit per file per message)

### Parallel Example: User Story 1

```text
T010 test/models/drawing_test.dart   T011 test/util/format_test.dart
T012 test/widget/chart_frame_test.dart   T013 test/state/app_state_test.dart
then T016 lib/util/format.dart and T017 lib/l10n/*.dart next to T015 lib/models/drawing.dart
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
4. Each story adds value without breaking previous stories

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
