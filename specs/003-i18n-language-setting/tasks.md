---

description: "Task list for 003-i18n-language-setting"
---

# Tasks: Localized UI Text and Language Setting

**Input**: Design documents from `/specs/003-i18n-language-setting/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/language-selector.md, quickstart.md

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

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- Three failed rounds on the same problem: stop and report to the user.
- **Feature rule (allow list until US3)**: while `scripts/language_allowlist.txt` exists, a task that moves
  a tolerated Chinese line out of a file removes that line's entry in the same task (otherwise the entry
  is stale and the language check fails). Entries are only removed, never added or edited (Constitution III).
  Chinese text lands only in the string content of `lib/l10n/app_strings_zh_hant.dart`, which the check
  accepts from Phase 2 on (T006).

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Baseline for the wording comparison; no packages are added (plan Technical Context)

- [X] T001 Save the allow list baseline: `cp scripts/language_allowlist.txt .dev/003-allowlist-baseline.txt` and record the current test count from `.dev/logs/test-latest.log` (117) for SC-006 (quickstart "Prerequisites")
- [X] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The language scan (needed so the Chinese strings file can exist under the check), `AppLanguage` and the complete `AppStrings` layer that every story uses

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

**Ordering note**: The Dart-aware scanner and the text-resource rule (research Decisions 10, 12) are built here,
not in US3, because `lib/l10n/app_strings_zh_hant.dart` contains Chinese from its first line and the
check must accept it without a temporary exclusion. US3 then only deletes the allow list.

### Tests

- [X] T003 [P] Unit tests for the scanner in test/tool/language_scan_test.dart, per data-model.md "Language scan": `CjkKind` values `comment` / `text` / `code`; `CjkHit.line` (1-based, one hit per line and kind); `scanCjk()` on `//`, `///`, nested `/* /* */ */`, `'...'`, `"..."`, `'''...'''` and `"""..."""` spanning lines, raw `r'...'` (backslash and `$` are literal), escaped quotes `'\''`, `$name` and `${...}` with a nested string inside (CJK in the nested string is `text`, CJK in the expression is `code`), CJK in an identifier (`code`), unterminated string to end of file; build CJK characters in the test with `String.fromCharCode` so the test file contains no CJK; also the CLI: `--text-resource` allows `text` hits only in the named file, output format and exit codes 0 / 1 / 2 (run `main()` through a helper that captures output, or `Process.run('dart', ['tool/language_scan.dart', ...])` on temp files)
- [X] T004 [P] Unit tests for `AppLanguage` and `AppStrings` in test/l10n/app_strings_test.dart: data-model.md `AppLanguage.tag` (`zh-Hant`, `en`), `AppLanguage.fromTag` (exact match, `null` for `'zh'`, `'EN'`, `''`), `AppLanguage.defaultLanguage`; `appLocale()` (zh + script `Hant`, `en`); `AppStrings.forLanguage()` returns `AppStringsZhHant` / `AppStringsEn`; `paneName()` for every `ChartPane` and `cvdLabel()` for every `CvdReset` in both languages (English literals from the data-model text inventory; zh compared with the matching `AppStringsZhHant()` member); `errorText()` for `MarketDataException.network` / `.status` (detail and status appear in the text) and for another object (`toString()`); value placement for `symbolAlreadyInWatchlist`, `ohlcLegend`, `bandLegend`, `maPeriodError` (each value appears exactly once in both languages); every `languageName` is non-empty and differs between languages

### Implementation

- [X] T005 Implement the scanner in tool/language_scan.dart (pure `scanCjk()` plus a thin `main()`), per data-model.md "Language scan" (`CjkKind`, `CjkHit.line`, `CjkHit.kind`, `scanCjk(String source)`, CJK ranges as integer code points, text resource, output); the file itself contains no CJK
- [X] T006 Wire the scanner into scripts/check_language.sh: keep the `git grep` candidate search; send `.dart` candidates to `dart tool/language_scan.dart --text-resource lib/l10n/app_strings_zh_hant.dart <files>`; keep the allow list for now, applied to the scanner's reported lines (a reported line passes only when its path and trimmed content match an entry, as in 002) and to non-Dart files; update the success line toward contracts/language-selector.md (text resources named); write `.dev/logs/language-latest.log` as before
- [X] T007 Extend scripts/test_check_language.sh with the text-resource cases from contracts/language-selector.md "Language check" (resource string passes; resource comment fails with `CJK in comment`; resource `${}` fails with `CJK in code`; string in another `.dart` file fails with `CJK in text`); keep the existing allow list cases until US3
- [X] T008 [P] Create `AppLanguage` in lib/models/app_language.dart per data-model.md (`AppLanguage.tag`, `AppLanguage.defaultLanguage`, `AppLanguage.fromTag`); no Flutter import
- [X] T009 Create lib/l10n/app_strings.dart: abstract `AppStrings` with every member of the data-model.md "Text inventory", the concrete helpers `paneName()`, `cvdLabel()`, `errorText()`, `AppStrings.of(context)`, `AppStrings.forLanguage()`, `AppStrings.delegate` (`_AppStringsDelegate`: `isSupported` for the two `appLocale()` values by language code, `load` with `SynchronousFuture`, `shouldReload` false) and `appLocale(AppLanguage)` (research Decision 2). `errorText()` needs `MarketDataException` with `kind` / `detail` / `statusCode`, so this task also changes lib/data/market_repository.dart per data-model.md (`MarketDataException.kind`, `MarketDataException.detail`, `MarketDataException.statusCode`, constructors `.network` / `.status`, English `toString()`, `message` removed) and lib/data/binance_repository.dart to throw `MarketDataException.network(e.message)` and `MarketDataException.status(res.statusCode, res.body)`, removing those 2 allow list entries. Expected intermediate state: the screens still render `e.toString()` until T019 / T020, so a market data error shows the English developer text between this task and those tasks (no test covers it: `FakeRepository` does not throw); do not merge or demo in between
- [X] T010 [P] Create lib/l10n/app_strings_en.dart: `final class AppStringsEn extends AppStrings` with the English wording of the data-model.md text inventory
- [X] T011 [P] Create lib/l10n/app_strings_zh_hant.dart: `final class AppStringsZhHant extends AppStrings`; every Chinese text copied exactly from its current source line (`.dev/003-allowlist-baseline.txt`), `languageName` is the language's own name; comments in English only
- [X] T012 [P] Update test/data/binance_repository_test.dart: the non-200 test asserts `kind == MarketDataErrorKind.status`, `statusCode == 400` and the body as `detail`; add a test that a `ClientException` from `MockClient` gives `kind == MarketDataErrorKind.network` with its message as `detail`
- [X] T013 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready; `AppStrings` exists in both languages, the analyzer enforces parity, the check accepts Chinese only in the resource's strings

---

## Phase 3: User Story 1 - The app looks the same in Traditional Chinese (Priority: P1) 🎯 MVP

**Goal**: Every user-visible text comes from `AppStrings`, the app runs in `zh-Hant` with today's wording

**Independent Test**: Run the existing user-flow tests (Chinese expectations from `AppStringsZhHant()`); no tolerated line remains in `lib/` outside `lib/l10n/app_strings_zh_hant.dart`

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T014 [US1] Rewrite the Chinese assertions in test/widget/app_flow_test.dart to read the expected text from `AppStringsZhHant()` (for example `find.text(zh.watchlistTitle)`, `zh.paneOff(zh.paneMacd)`, `zh.bandLegend(...)` prefix, `zh.periodRangeError(...)`, `zh.macdError(...)`, `zh.bollingerError(...)`, `zh.cvdLabelDaily`), keeping each assertion's matcher (`findsOneWidget`, `findsNothing`, `startsWith`, `contains`); remove the 12 allow list entries of this file; add a test that `MaterialApp` resolves `Localizations.localeOf` to `zh-Hant` and that a Material text (for example the back button tooltip on the chart page) is `MaterialLocalizations` of `zh-Hant`; add a test that with the device locale set to English (`tester.platformDispatcher.localesTestValue = [Locale('en')]`, reset with `clearLocalesTestValue()`) the app still starts in `zh-Hant` (FR-007, US2 scenario 5). Only these two new tests are expected to fail first; the rewritten assertions pass immediately because the UI is unchanged
- [X] T015 [P] [US1] In test/state/app_state_test.dart replace the `state.cvd.label` assertions with assertions on `state.cvd.reset` (the persisted value); the label wording is covered by `cvdLabel()` in test/l10n/app_strings_test.dart (T004); remove the allow list entry of this file

### Implementation for User Story 1

- [X] T016 [US1] Wire localization into lib/app.dart: `localizationsDelegates` = `AppStrings.delegate` + `GlobalMaterialLocalizations.delegates`, `supportedLocales` from `AppLanguage.values`, `locale` = `appLocale(AppLanguage.defaultLanguage)` (fixed in this story; US2 makes it follow the state), per contracts/language-selector.md "Localization in FinChartApp"
- [X] T017 [P] [US1] Remove `ChartPane.label` in lib/models/pane_order.dart (data-model.md "Removed members") and its 3 allow list entries; update every use to `AppStrings.of(context).paneName(pane)`. The only use is the pane order row in lib/widgets/indicator_sheet.dart (lines 191–192): write it as `paneName(pane)` / `paneOff(paneName(pane))` and remove that line's allow list entry in this task (the edit makes it stale)
- [X] T018 [P] [US1] Remove `CvdConfig.label` in lib/models/cvd_config.dart (`toString()` uses `reset.name`) and its 2 allow list entries; lib/screens/chart_screen.dart passes `AppStrings.of(context).cvdLabel(cvd.reset)` as `cvdLabel`
- [X] T019 [US1] lib/screens/watchlist_screen.dart: all texts from `AppStrings` (`watchlistTitle`, `refresh`, `addSymbol`, `remove`, `retry`, `pricesError`, `emptyWatchlistHint`, `symbolAlreadyInWatchlist`); keep the caught error as `Object? _error` and render it with `errorText()` in `build` (research Decision 5); remove its 8 allow list entries
- [X] T020 [US1] lib/screens/chart_screen.dart: `indicators`, `refresh`, `retry` from `AppStrings`; keep the error as an object rendered with `errorText()`; remove its 3 allow list entries
- [X] T021 [P] [US1] lib/screens/symbol_search_screen.dart: `searchHint`, `searchNoMatch` from `AppStrings`; remove its 2 allow list entries
- [X] T022 [P] [US1] lib/widgets/candle_chart.dart: `noData`, `ohlcLegend(...)`, `bandLegend(...)` from `AppStrings` (values formatted by the caller with `formatPrice()` / `_valueText()`); the band legend key stays `ValueKey('band-legend-${band.label}')`; remove its 5 allow list entries
- [X] T023 [US1] lib/widgets/indicator_sheet.dart: every text from `AppStrings` (data-model.md text inventory, "indicator sheet" rows); validation errors stored as values and built in `build` with the config limits (research Decision 6: an enum for moving averages, booleans for volume, RSI, MACD, Bollinger Bands); pane order rows already use `paneName()` and `paneOff()` (T017); remove its remaining 39 allow list entries (40 before T017)
- [X] T024 [US1] Wording comparison (quickstart step 5): a throwaway script under `.dev/` checks that every Chinese fragment of `.dev/003-allowlist-baseline.txt` (string content only, ignoring Dart interpolation and code) appears in lib/l10n/app_strings_zh_hant.dart; fix any mismatch in the Chinese strings file; note the result for the session log (SC-002, FR-003; any intended wording change is listed in plan.md first)
- [X] T025 [US1] Confirm `scripts/language_allowlist.txt` has no entries left and `git grep -nP` finds CJK only in lib/l10n/app_strings_zh_hant.dart and the excluded paths
- [X] T026 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Story 1 is fully functional: same Chinese interface, texts from `AppStrings`

---

## Phase 4: User Story 2 - Switch the interface to English (Priority: P2)

**Goal**: The language is a stored setting chosen in the watchlist app bar menu; the whole app follows it immediately and after restarts

**Independent Test**: Choose English in the menu; watchlist, chart, indicator sheet and search are English; a rebuilt app with the same stored settings starts in English; choosing Traditional Chinese restores it

### Tests for User Story 2

- [X] T027 [P] [US2] State tests in test/state/app_state_test.dart (with `SharedPreferences.setMockInitialValues`): default `AppState.language` is `AppLanguage.defaultLanguage`; `setLanguage(AppLanguage.en)` notifies once, returns `true` and persists under `language` as the `AppLanguage.tag` (data-model.md "Language setting"); setting the same language again neither notifies nor writes; a new `AppState` loads the stored language; stored `'fr'`, `''` or a non-string value falls back to the default
- [X] T028 [P] [US2] Widget flow tests in test/widget/app_flow_test.dart per contracts/language-selector.md: tap `Key('app-menu')` → `Key('menu-language')` → `Key('language-dialog')` shows both options with their own names and a check on the current one; tap `Key('language-en')` → watchlist title is `Watchlist` without restarting; open a chart and the indicator sheet → English texts (for example `Indicators`, `Moving averages`); pump a new `FinChartApp` with a reloaded `AppState` → still English; with `language` stored as `en`, start from the chart URL (`ChartRoute` location, as in the existing start-URL test) → the chart page is English (SC-004, US2 scenario 3); switching keeps state (FR-005): after adding a symbol and with a prices error shown (add an optional, mutable `Object? pricesError` to `FakeRepository` that `fetchPrices()` throws when set; it has no error option today), switching to English keeps the added symbol in the list and shows the error in English, and the navigation stack is unchanged; on every English page of the walk (watchlist, search, chart, indicator sheet) no `Text` widget contains a CJK code point (checked with `String.runes` against the ranges in data-model.md "Language scan", so the test file contains no CJK; SC-005); switch back via `Key('language-zh-Hant')` → `AppStringsZhHant().watchlistTitle`; an English layout check at a 360 px wide surface (`tester.view.physicalSize`) finds no overflow errors on the chart page and the indicator sheet (SC-005)

### Implementation for User Story 2

- [X] T029 [US2] Add `loadLanguage()` / `saveLanguage()` with key `language` to lib/data/settings_store.dart per data-model.md "Language setting": `saveLanguage()` stores `AppLanguage.tag`; `loadLanguage()` parses with `AppLanguage.fromTag` and returns `null` for a missing key, a non-string value or an unknown tag
- [X] T030 [US2] Add `AppState.language` and `AppState.setLanguage()` to lib/state/app_state.dart per data-model.md "Language setting": `setLanguage()` always returns `true` (every `AppLanguage` is valid, unlike the other mutators); an unchanged value neither notifies nor writes; a changed value updates → `notifyListeners()` → `SettingsStore.saveLanguage()`; `load()` reads the language with fallback to `AppLanguage.defaultLanguage`
- [X] T031 [US2] lib/app.dart: wrap `MaterialApp` in `ListenableBuilder(listenable: state)` and set `locale` from `state.language` (research Decision 8)
- [X] T032 [US2] lib/screens/watchlist_screen.dart: app bar `PopupMenuButton` with the language entry and the language dialog, keys and behavior per contracts/language-selector.md "Watchlist app bar menu"; names from `AppStrings.forLanguage(lang).languageName`
- [X] T033 [US2] Fix any English layout overflow found by T028 (shorter English wording in lib/l10n/app_strings_en.dart, or wrapping in the widget) and update the matching English test literals
- [X] T034 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 both work; manual web check (quickstart step 4) can be done here

---

## Phase 5: User Story 3 - No Chinese text in code, no allow list (Priority: P3)

**Goal**: The allow list and its rules are gone; Chinese is accepted only in the string content of the text resource

**Independent Test**: The full check passes without `scripts/language_allowlist.txt`; a Chinese string in a screen fails; a Chinese comment in the resource fails; a Chinese string in the resource passes

### Tests for User Story 3

- [ ] T035 [US3] Rewrite scripts/test_check_language.sh for the final rules (contracts/language-selector.md "Language check"): remove the allow list cases; keep the text-resource cases from T007; add "CJK in a test file fails", "CJK in `lib/l10n/app_strings_en.dart` fails", "re-created `scripts/language_allowlist.txt` with CJK fails", "non-Dart file with CJK fails"; run it and confirm the new cases fail against the current script

### Implementation for User Story 3

- [ ] T036 [US3] Delete scripts/language_allowlist.txt and remove the allow list logic (validation, stale / malformed / duplicate rules, the `scripts/language_allowlist.txt` exclusion) from scripts/check_language.sh; the success line matches contracts/language-selector.md exactly
- [ ] T037 [US3] Verify quickstart steps 2 and 3: remove one member from lib/l10n/app_strings_en.dart with the Edit tool, confirm `scripts/analyze.sh` reports the missing implementation, restore it; run the `lib/language_probe.txt` probe and delete the probe
- [ ] T038 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [ ] T039 Update `specs/architecture.md` as listed in plan.md Design Delta: Design Principles (strings layer, text-resource rule), Component Diagram (`lib/l10n/`, `AppLanguage`, `tool/language_scan.dart`), Main Flows (startup loads the language; new "Changing the language" flow), Class Diagrams (`AppStrings` hierarchy, removed labels, `MarketDataException` fields), Stored Data (`language`), Decision Log
- [ ] T040 Transition period: update `format-comparison.md` with what the implementation actually changed (Implementation Scope "Actually changed" column, Effort, Verdict) and the `legacy-design.md` Decision Log
- [ ] T041 Update `CLAUDE.md`: "Response Language" (language check scope, text resource rule, no allow list), Common Commands (scanner tests), Architecture tree (`lib/l10n/`, `lib/models/app_language.dart`, `tool/`, `test/l10n/`, `test/tool/`), Implementation Conventions (how to add a user-visible text in both classes; tests read Chinese expectations from `AppStringsZhHant()`; `MarketDataException` kinds), Roadmap (003 done; note the possible later move to ARB once `gen-l10n` supports `material_ui`); update `specs/README.md` status of 003
- [ ] T042 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, including the wording comparison result (T024) and the test count before / after
- [ ] T043 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3)
  - US2 needs US1 (every text must come from `AppStrings` before switching makes sense)
  - US3 needs US1 (all allow list entries removed) and is independent of US2
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Story complete (checks pass) before moving to the next priority
- Phase 2: T005 before T006 and T007; T009 before T010 and T011 (they extend the abstract class); T011 needs T006 (otherwise the check rejects the Chinese file)

### Parallel Opportunities

- Tasks marked [P] touch different files and can be done in any order within their phase
- Phase 2: T003, T004, T008 together; T010, T011, T012 together after T009
- Phase 3: T017, T018 (different models), T021, T022 (different files) after T016; T019, T020, T023 are sequential only because they are large.
  T017 also edits lib/widgets/indicator_sheet.dart (do it before T023) and T018 also edits lib/screens/chart_screen.dart
  (do it before T020); neither may run at the same time as the task that shares its file
- Phase 4: T027 and T028 together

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
5. Each story adds value without breaking previous stories

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
- The scanner is built in Phase 2, not US3, because the Chinese strings file must pass the check from its
  creation; plan.md "Implementation Order" was updated together with this tasks.md
