---

description: "Task list for 007-per-symbol-settings"
---

# Tasks: Indicator Settings and Visible Range Remembered per Symbol and Interval

**Input**: Design documents from `/specs/007-per-symbol-settings/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/per-symbol-settings.md, quickstart.md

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
- Every Edit / Write leaves the Dart file analyzable: imports and definitions come with or before their first use
  (CLAUDE.md, Development Workflow step 6)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- **Skeleton first** (so tests fail at run time, never with analyzer errors): each story starts with a skeleton task. It
  creates the new classes and signatures that the story's tests use. Plain data (fields, constructors, `defaults`,
  `copyWith`, `==`) is written for real; behaviour is `throw UnimplementedError()`. The skeleton task leaves the whole
  project analyzable (`scripts/analyze.sh` reports zero issues) before any test is written.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.

Abbreviations: **DM** = [data-model.md](data-model.md), **C** = [contracts/per-symbol-settings.md](contracts/per-symbol-settings.md),
**R** = [research.md](research.md) (D*n* = Decision *n*).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Confirm the starting point. No package is added (plan Constitution Check IV: N/A).

- [X] T001 Run `scripts/check.sh` on the unchanged branch and record the test count as the baseline in this task's line (no code change). Baseline 2026-11-23: all checks pass, 388 tests.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Nothing blocks all three stories. US1 (views) and US2 (setups) touch separate models and keys, and US3 builds
on both, so each model is created in the first story that needs it.

**Checkpoint**: Foundation ready (T001 passed).

---

## Phase 3: User Story 1 - The chart comes back the way I left it (Priority: P1) 🎯 MVP

**Goal**: every symbol + interval remembers its zoom and position across leaving, interval switches, restarts and web
reloads (FR-001–FR-004, FR-009).

**Independent Test**: open a chart, zoom and scroll, leave and reopen it (also after a restart with the same mock
preferences). The same number of candles ends at the same candle; a chart never opened shows the default view.

### Skeleton for User Story 1

- [X] T002 [US1] Skeleton per Phase Rules:
  - lib/models/remembered_view.dart: `ChartKey`, `RememberedView` with their fields, constructors, `atNewest`,
    `minVisible` and `==`; `storageKey`, `parseStorageKey`, `toJson` and `fromJson` throw `UnimplementedError`.
  - lib/widgets/chart_viewport.dart: `remember()` and `restore()`, throwing.
  - lib/data/settings_store.dart: `loadViews`, `saveView`, `removeViews`, throwing.
  - lib/state/app_state.dart: `viewFor`, `saveView`, throwing.
  - lib/widgets/candle_chart.dart: the `initialView` and `onViewChanged` parameters, accepted and not used yet.

  `scripts/analyze.sh` reports zero issues.

### Tests for User Story 1

> Write these tests first and confirm they fail (at run time).

- [X] T003 [P] [US1] Unit tests for `ChartKey` and `RememberedView` in test/models/remembered_view_test.dart:
  - `storageKey` and `parseStorageKey` (valid key, missing parts, split on the last `.`) per DM `ChartKey.symbol` /
    `ChartKey.interval`;
  - JSON round trip with and without `lastTime`;
  - `fromJson` returns `null` for a wrong `v`, a non-map, `visible` below `RememberedView.minVisible` or non-finite
    (DM `RememberedView.visible`), a negative or non-finite `rightGap` (DM `RememberedView.rightGap`), and a non-integer
    `lastTime` (DM `RememberedView.lastTime`);
  - a stored `rightGap` next to a `lastTime` is read as `rightGap: 0`;
  - `RememberedView.minVisible == ChartViewport.minVisible`;
  - `==` / `hashCode`.
- [X] T004 [P] [US1] Unit tests for `ChartViewport.remember()` / `ChartViewport.restore()` in
  test/widget/chart_viewport_test.dart (DM "Conversions", R D5):
  - `restore(null)` gives `ChartViewport()`;
  - offset 0 and a negative offset remember `lastTime: null` with `rightGap = -offset`;
  - a scrolled-back view remembers the time of its last visible candle;
  - an offset between 0 and 1 counts as "at the newest candle" (the last candle at least partly in view; changed from
    0.5 during T012, see R D5);
  - restoring after new candles were appended keeps the same end candle (scrolled back) or the newest candle (aligned);
  - a `lastTime` older than every candle restores to the oldest candle, clamped;
  - a `lastTime` between two candles restores to the earlier one;
  - `rightGap` larger than the limit is clamped to `ChartViewport.minOffset`;
  - round trip `restore(v.remember(c), c) == v` for integer and non-positive offsets.
- [X] T005 [P] [US1] Store tests in the new test/data/settings_store_test.dart (`SharedPreferences.setMockInitialValues`), per C
  "SettingsStore":
  - `saveView` / `loadViews` round trip for two symbols and two intervals;
  - a corrupt value or a value of another type under one `view.*` key skips only that key;
  - a key `view.` without both parts is skipped;
  - `removeViews('BTCUSDT')` removes every `view.BTCUSDT.*` key and leaves `view.ETHUSDT.*` and other keys.
- [X] T006 [P] [US1] State tests in test/state/app_state_test.dart (group `remembered views`), per C "Lifecycle and actions":
  - `viewFor` is `null` before anything is saved;
  - `saveView` stores per symbol and interval without calling listeners;
  - an equal view is not written again (check the preferences value is unchanged after a manual edit);
  - `load() with 200 view entries` returns every view, skips one corrupt key, and finishes in under 100 ms measured with a
    `Stopwatch` (SC-003).
- [X] T007 [P] [US1] Widget flow tests in test/widget/app_flow_test.dart (group `remembered view`):
  - US1 scenario 1: drag BTCUSDT back, open ETHUSDT, reopen BTCUSDT; the same last candle is shown, read from the
    legend or the time axis by key;
  - US1 scenario 2: aligned view plus live candles pushed while away; reopened at the newest candle;
  - US1 scenario 3: an interval switch shows the default view, and switching back restores;
  - US1 scenario 4: a restart, by rebuilding `FinChartApp` with a new `AppState` loaded from the same mock preferences,
    restores;
  - edge case: a load error keeps the stored view;
  - C "ChartScreen" `_saveView`: a drag while the new interval is still loading, held with a `FakeRepository` gate, stores
    nothing under the new interval and does not change the old interval's view.

### Implementation for User Story 1

- [X] T008 [US1] Implement `ChartKey` and `RememberedView` (`storageKey`, `parseStorageKey`, `toJson` / `fromJson` v1) in
  lib/models/remembered_view.dart per DM `ChartKey.symbol`, `ChartKey.interval`, `RememberedView.visible`,
  `RememberedView.lastTime`, `RememberedView.rightGap` (R D11). Makes T003 pass.
- [X] T009 [US1] Implement `ChartViewport.remember()` and `ChartViewport.restore()` in lib/widgets/chart_viewport.dart per DM
  "Conversions". Makes T004 pass.
- [X] T010 [US1] Implement `loadViews`, `saveView`, `removeViews` (view prefix constant `view.`) in
  lib/data/settings_store.dart per C "SettingsStore". Makes T005 pass.
- [X] T011 [US1] Implement `_views`, `viewFor()`, `saveView()` (no notification, equal views skipped) and the loading of views
  in `load()` in lib/state/app_state.dart per C "Lifecycle and actions". Makes T006 pass.
- [X] T012 [US1] Use `initialView` and `onViewChanged` in `CandleChart` in lib/widgets/candle_chart.dart per C "CandleChart":
  - apply `ChartViewport.restore(widget.initialView, candles)` in `initState` and on a `viewResetCount` change, replacing
    `ChartViewport(visible: _view.visible)`;
  - call `onViewChanged(_view.remember(candles))` from a new `onScaleEnd` and after each wheel zoom step;
  - `follow()` stays as is.
- [X] T013 [US1] Wire the views in lib/screens/chart_screen.dart per C "ChartScreen":
  - `initialView: widget.state.viewFor(widget.symbol, _feed.interval)`;
  - `onViewChanged: _saveView`, which ignores views while `_feed.loading` is true.

  `viewResetCount` stays `_feed.viewResetCount`; `_manualResets` comes with US3 (T033). Makes T007 pass.
- [X] T014 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: US1 works on its own, with the global indicator setup still in place. Report to the user.

---

## Phase 4: User Story 2 - Each market keeps its own indicators (Priority: P2)

**Goal**: one indicator setup per symbol, shared by its intervals (FR-005–FR-008, FR-011, FR-012).

**Independent Test**: different indicators on two symbols survive switching, interval changes and a restart. A symbol
never opened starts from the default, and the old global setup becomes the default.

### Skeleton and API shape for User Story 2

- [X] T015 [US2] Skeleton per Phase Rules:
  - lib/models/indicator_setup.dart: `IndicatorSetup` with its fields, constructor, `defaults`, `copyWith`, `==` /
    `hashCode` written for real, per DM `IndicatorSetup.indicators`, `IndicatorSetup.bollinger`, `IndicatorSetup.volume`,
    `IndicatorSetup.delta`, `IndicatorSetup.cvd`, `IndicatorSetup.rsi`, `IndicatorSetup.macd`, `IndicatorSetup.paneOrder`;
    `toJson` / `fromJson` throw.
  - lib/data/settings_store.dart: `loadDefaultSetup`, `saveDefaultSetup`, `loadLegacySetup`, `loadSetups`, `saveSetup`,
    throwing.
- [X] T016 [US2] Change the API shape of lib/state/app_state.dart to C "AppState" without changing behaviour:
  - one `IndicatorSetup _setup` replaces the eight fields;
  - `defaultSetup` and `setupFor(symbol)` return it, and `hasOwnSetup` returns `false`;
  - `openSymbol` does nothing;
  - every mutator takes `String symbol` first and ignores it;
  - the legacy keys are still loaded and saved as today.

  In the same task, move every caller to the new API, one file per Edit / Write in this order:
  - lib/screens/chart_screen.dart (`setupFor(widget.symbol)`, `symbol:` for the sheet);
  - lib/widgets/indicator_sheet.dart (`required String symbol`; reads `setupFor(widget.symbol)`, passes `widget.symbol`);
  - test/state/app_state_test.dart and test/widget/app_flow_test.dart (`state.setX(config)` → `state.setX('BTCUSDT',
    config)`, `state.x` → `state.setupFor('BTCUSDT').x`, with the same expected values).
- [X] T017 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass. Every existing test passes unchanged in meaning. In `.dev/logs/assertions-latest.log`, every listed change is a moved call with the same expectation.

### Tests for User Story 2

- [X] T018 [P] [US2] Unit tests for `IndicatorSetup` in the new test/models/indicator_setup_test.dart (R D1, D11):
  - `defaults` equals today's built-in values;
  - JSON round trip of a non-default setup;
  - a missing member takes its default;
  - a pane order without `delta` gets it appended;
  - `fromJson` returns `null` for `v: 2`, a non-map, an invalid RSI period, and duplicate or out-of-range moving averages;
  - `copyWith` and `==` (lists compared by element).
- [X] T019 [P] [US2] Store tests in test/data/settings_store_test.dart, per C "SettingsStore" and R D3:
  - `loadDefaultSetup` returns `present: false` when absent, `present: true, setup: null` for a corrupt value or one of
    another type, and the setup when readable;
  - `loadLegacySetup` builds the setup from legacy keys, including a corrupt `macd` key falling back to its default and
    the built-in defaults on an empty store;
  - `saveSetup` / `loadSetups` round trip, skipping one corrupt `setup.*` key.
- [X] T020 [US2] State tests in test/state/app_state_test.dart (group `per-symbol setups`):
  - isolation across BTCUSDT, ETHUSDT and SOLUSDT (SC-002, FR-006);
  - `openSymbol` copies the default once, without notifying, and a second call does nothing;
  - a mutator on a symbol without its own setup starts from the default;
  - `defaultSetup` is never changed by a mutator;
  - the legacy keys become `defaultSetup` on `load()` and are never written again (FR-008, SC-004);
  - a corrupt `defaultSetup` gives the built-in defaults;
  - a corrupt `setup.ETHUSDT` falls back for ETHUSDT only (FR-012);
  - removing ETHUSDT from the watchlist and adding it back keeps its setup (edge case);
  - `load() with 200 entries` (200 `setup.*` and 200 `view.*` keys) returns every setup and view in under 100 ms
    (SC-003).
- [X] T021 [US2] Widget flow tests in test/widget/app_flow_test.dart (group `per-symbol indicators`):
  - US2 scenarios 1 and 2: BTCUSDT and ETHUSDT keep different indicators;
  - scenario 3: a new symbol shows the default, and its changes do not reach the default;
  - scenario 4: legacy keys in the mock preferences appear on every symbol;
  - scenario 5: restart;
  - scenario 6: 4h → 1d keeps the BTCUSDT indicators.

### Implementation for User Story 2

- [X] T022 [US2] Implement `IndicatorSetup.toJson` / `fromJson` v1 in lib/models/indicator_setup.dart per DM
  `IndicatorSetup.indicators` (ids unique, sorted, periods in range), `IndicatorSetup.paneOrder` (`parsePaneOrder`), and
  the `isValid` rules of `IndicatorSetup.bollinger`, `.volume`, `.delta`, `.cvd`, `.rsi` and `.macd` (R D11). Makes T018
  pass.
- [X] T023 [US2] Implement `loadDefaultSetup`, `saveDefaultSetup`, `loadLegacySetup`, `loadSetups`, `saveSetup` (prefix
  `setup.`, key `defaultSetup`) in lib/data/settings_store.dart per C "SettingsStore". Makes T019 pass.
- [X] T024 [US2] Make lib/state/app_state.dart per symbol per C "AppState" and DM "Loading" / state diagram:
  - `_defaultSetup` and `_setups` replace `_setup`, with real `defaultSetup`, `setupFor()` and `hasOwnSetup()`;
  - `openSymbol()` copies the default;
  - mutators change the symbol's setup and write `saveSetup`;
  - `load()` decides the default setup per R D3.

  Then remove the now unused legacy `save*` methods from lib/data/settings_store.dart. Makes T020 pass.
- [X] T025 [US2] Call `unawaited(widget.state.openSymbol(widget.symbol))` in `initState` of lib/screens/chart_screen.dart,
  before `_feed.start()`. Makes T021 pass.
- [X] T026 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass. Review `.dev/logs/assertions-latest.log` again.

Two edge cases need no task of their own:
- **A symbol gone from the data source**: setups and views are read only by the chart page of that symbol (C "ChartScreen"),
  so state of a symbol that is never opened is never shown or used.
- **Rotation and resize**: a view is stored in candles, not pixels (R D5). The conversions are tested in T004, and the
  rotation itself is checked by hand (quickstart "Android").

**Checkpoint**: US1 and US2 work. Report to the user, including the assertion report summary.

---

## Phase 5: User Story 3 - Start over, and choose the default (Priority: P3)

**Goal**: reset one symbol (setup and the views of all its intervals), and make a symbol's setup the default, each with
one confirmation (FR-010, FR-013, FR-014, SC-005).

**Independent Test**: after a confirmed reset, the symbol shows the default setup and view while another symbol is
unchanged; a cancel changes nothing. After "make default", a new symbol starts with that setup and existing symbols are
unchanged.

### Skeleton for User Story 3

- [X] T027 [US3] Skeleton per Phase Rules:
  - lib/state/app_state.dart: `resetSymbol()` and `makeDefault()`, throwing.
  - lib/l10n/app_strings.dart, lib/l10n/app_strings_zh_hant.dart and lib/l10n/app_strings_en.dart: `resetChart`,
    `resetChartMessage(String symbol)`, `makeDefault`, `makeDefaultMessage(String symbol)`, `cancel` and `confirm`, with
    their real texts (C "AppStrings"). The texts are data, so T029 is a check that passes on its first run.
  - lib/widgets/indicator_sheet.dart: the `VoidCallback? onReset` parameter, not used yet.

### Tests for User Story 3

- [X] T028 [P] [US3] State tests in test/state/app_state_test.dart (group `reset and default`), per C "Lifecycle and actions"
  and R D9:
  - `resetSymbol('BTCUSDT')` sets the setup to the default, removes the views of every BTCUSDT interval from memory and
    preferences, notifies once, and keeps ETHUSDT's setup and views;
  - `makeDefault('ETHUSDT')` writes `defaultSetup`, notifies, and changes no other symbol's own setup;
  - a symbol opened afterwards copies the new default;
  - a symbol opened before it keeps its copy, even if never edited (US3 scenario 3, R D8);
  - `makeDefault` with an equal setup does not notify.
- [X] T029 [P] [US3] l10n tests in test/l10n/app_strings_test.dart: `resetChartMessage` and `makeDefaultMessage` place the
  symbol in both languages, with zh-Hant expectations from `AppStringsZhHant()`.
- [X] T030 [P] [US3] Widget flow tests in test/widget/app_flow_test.dart (group `reset and default`):
  - US3 scenario 2: `Key('reset-symbol')` then `Key('cancel-reset')` changes nothing;
  - scenario 1: `Key('confirm-reset')` closes the sheet, the chart shows the default indicators and the default view, the
    other BTCUSDT intervals open in the default view, and ETHUSDT is unchanged;
  - scenario 3: `Key('make-default')` then `Key('confirm-make-default')`, then a new symbol shows that setup;
  - the dialogs in English after a language switch.

### Implementation for User Story 3

- [X] T031 [US3] Implement `resetSymbol()` and `makeDefault()` in lib/state/app_state.dart per C "Lifecycle and actions":
  `resetSymbol` uses `SettingsStore.removeViews` and `saveSetup`, and `makeDefault` uses `saveDefaultSetup`. Makes T028
  pass.
- [X] T032 [US3] Add the "Reset this chart" and "Make default" buttons and their `AlertDialog`s to
  lib/widgets/indicator_sheet.dart, with the keys of C "IndicatorSheet". A confirmed reset calls `resetSymbol`, then
  `onReset`, then closes the dialog and the sheet. Check `mounted` after every `await`.
- [X] T033 [US3] Add `int _manualResets = 0` to lib/screens/chart_screen.dart, together with its first write in the same
  Edit:
  - pass `viewResetCount: _feed.viewResetCount + _manualResets`;
  - pass `onReset: () => setState(() => _manualResets++)` to `IndicatorSheet`.

  Makes T030 pass.
- [X] T034 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass.

**Checkpoint**: all stories work.

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T035 Manual validation per quickstart.md steps 1–9 on the web, and "Update from an earlier version". Record the
  results in format-comparison.md. Steps that need the owner's browser are run by the owner and reported back.
- [X] T036 Update `specs/architecture.md` as listed in plan.md Design Delta:
  - component diagram;
  - flows "Opening a chart and loading candles" and "Changing indicator settings", plus the new flow for reset and
    "make default";
  - class diagrams;
  - Stored Data;
  - Decision Log.

  Add the 007 row to specs/README.md.
- [X] T037 Dual design documents: update `format-comparison.md` with what the implementation actually changed (the "Actually
  changed" column, effort, `/speckit-analyze` findings, Verdict) and the Decision Log of legacy-design.md.
- [X] T038 Update `CLAUDE.md`:
  - "Architecture" tree (`indicator_setup.dart`, `remembered_view.dart`, test/models, test/data/settings_store_test.dart);
  - "AppState mutators" (per symbol, `openSymbol`);
  - "Wiring indicators into the chart" (`setupFor(symbol)`);
  - "Chart coordinates" (remembered view applied on `viewResetCount`, saved at gesture end, not while loading);
  - the Roadmap (item 2 done).
- [X] T039 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch.
- [X] T040 Run `scripts/check.sh`

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: T001 first.
- **Foundational (Phase 2)**: empty; nothing blocks.
- **US1 (Phase 3)**: after T001. It does not need US2.
- **US2 (Phase 4)**: after T001. It is independent of US1 in its models and keys, but it edits
  lib/screens/chart_screen.dart, lib/state/app_state.dart and the same test files, so do it after US1 when working
  alone.
- **US3 (Phase 5)**: needs US1 (`removeViews`) and US2 (`IndicatorSetup`, `defaultSetup`, `symbol` on the sheet).
- **Documentation (Phase 6)**: after the stories that ship.

### Within Each User Story

- Skeleton → tests (fail at run time) → implementation → `scripts/check.sh`.
- Models and pure functions come before the store, the store before `AppState`, and `AppState` before widgets and screens.
- US2's API-shape task (T016) and its check (T017) come before US2's tests, so the existing tests prove the move kept the
  behaviour before any new behaviour is added.

### Parallel Opportunities

- US1: once T002 is done, T003, T004, T005, T006 and T007 are in different files. T008 and T009 can run in parallel.
- US2: once T017 is done, T018 and T019 can run in parallel; T020 and T021 are in different files.
- US3: once T027 is done, T028, T029 and T030 can run in parallel.

### Parallel Example: User Story 1

```text
(after T002)
T003 test/models/remembered_view_test.dart
T004 test/widget/chart_viewport_test.dart
T005 test/data/settings_store_test.dart
T006 test/state/app_state_test.dart
T007 test/widget/app_flow_test.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. T001 baseline.
2. Phase 3 (US1): remembered views with today's global indicator setup.
3. **STOP and VALIDATE**: quickstart steps 1–3, report to the user.

### Incremental Delivery

1. US1 → check → report.
2. US2 → check and assertion report review → report.
3. US3 → check → report.
4. Phase 6 documentation and handoff.

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
