---

description: "Task list for 012-mvrv-zscore"
---

# Tasks: MVRV Z-Score Sub-Pane

**Input**: Design documents from `/specs/012-mvrv-zscore/`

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
- No test reaches the network: widget tests pass `FinChartApp(onChain: FakeOnChainRepository(...))` or none.

---

## Phase 1: Setup (Design Gate)

**Purpose**: The dual design documents and the owner's confirmation (CLAUDE.md workflow steps 4–5); no code before
T003

- [X] T001 [P] Write specs/012-mvrv-zscore/legacy-design.md from `.specify/templates/overrides/legacy-design-template.md`,
  from spec.md without copying plan.md (background, at least two options for the data source, the Z-Score window and
  the loading policy, component / flow / class Mermaid diagrams)
- [X] T002 Write specs/012-mvrv-zscore/format-comparison.md from `format-comparison-template.md` (requirements,
  decisions, predicted implementation scope of both formats)
- [X] T003 Summarize the design to the owner (data source, the lower level of this source's values than other sites,
  the hourly refetch of FR-007, `setMvrv`) and wait for confirmation; record the date in plan.md Constitution Check
- [X] T004 Run `scripts/check.sh` (baseline before code; no package change, research.md D9)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Models, the Z-Score, the on-chain repository, the feed and the setting that every user story needs

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

**Execution order** (CLAUDE.md item 6, the post-edit hook blocks on errors): first T012 (`MvrvDay`, needed by the fake
and the tests) and the `OnChainRepository` interface of T017 (lib/data/onchain_repository.dart only); then the tests
T005–T011, which then fail on missing behaviour rather than on missing types; then the remaining implementation.

### Tests

- [X] T005 [P] Fake on-chain repository in test/support/fake_onchain_repository.dart: settable asset set and day lists
  per asset, errors, gates (completers) and a request log (data-model.md `OnChainRepository`)
- [X] T006 [P] Model tests in test/models/mvrv_day_test.dart: `MvrvDay.realizedValue` (data-model.md
  `MvrvDay.realizedValue`), `baseAssetOf()` for `BTCUSDT`, `ETHBTC`, `BTCFDUSD`, `WBTCBTC`, `USDT`, lower case input and
  an unknown suffix (data-model.md `baseAssetOf`, `mvrvQuoteSuffixes`)
- [X] T007 [P] Z-Score tests in test/indicators/mvrv_test.dart: three hand-computed days, the first day and a constant
  series left out (σ = 0), and 6 000 synthetic days compared with a two-pass computation to 1e-9 relative
  (data-model.md `mvrvZScore`)
- [X] T008 [P] Repository tests in test/data/coin_metrics_repository_test.dart with `http` `MockClient`: request paths
  and query parameters of both calls (contracts/mvrv-pane.md "External service"), `parseMvrvAssets()` keeps only assets
  with daily `CapMVRVCur`, `parseMvrvDays()` parses decimal strings, sorts ascending and skips unreadable or
  non-positive rows (data-model.md `MvrvDay.marketValue`, `MvrvDay.mvrv`), a malformed body, a 403 body →
  `MarketDataException.status`, a transport error → `.network`, `next_page_url` followed and capped at 10 pages
- [X] T009 [P] Setup tests in test/models/indicator_setup_test.dart and test/models/pane_order_test.dart: `MvrvConfig`
  JSON and default (data-model.md `MvrvConfig.enabled`), `IndicatorSetup.mvrv` round trip, a stored setup without
  `mvrv` reads with the default, `ChartPane.mvrv` last in `defaultOrder` and appended to an older saved order
- [X] T010 [P] Feed tests in test/state/mvrv_feed_test.dart with the fake and an injected clock (data-model.md
  `MvrvFeed`): `ensure()` loads once; the same day with yesterday present → no request; yesterday missing → no request
  within the hour, one after it; one request in flight shared by two callers; `retry()` requests at once and also
  retries a failed catalog; after a catalog failure `ensureCatalog()` tries again only when the failure is at least one
  hour old (data-model.md `MvrvFeed.ensureCatalog`); a failure keeps an older series; `support()` supported / unsupported / unknown and
  unsupported without a repository; results after `dispose()` dropped
- [X] T011 Moved to Phase 2b (a separate session, see below)

### Implementation

- [X] T012 [P] `MvrvDay`, `baseAssetOf()`, `mvrvQuoteSuffixes`, `mvrvUpperZoneAsset` in lib/models/mvrv_day.dart
  (data-model.md `MvrvDay.day`, `MvrvDay.marketValue`, `MvrvDay.mvrv`, `MvrvDay.realizedValue`; data-model.md
  `baseAssetOf`)
- [X] T013 [P] `mvrvZScore()` with Welford's method in lib/indicators/mvrv.dart (data-model.md `mvrvZScore`;
  research.md D2)
- [X] T014 [P] `MvrvConfig` in lib/models/mvrv_config.dart (data-model.md `MvrvConfig.enabled`, `MvrvConfig.label`,
  `MvrvConfig.isValid`)
- [X] T015 `IndicatorSetup.mvrv` (constructor, `copyWith`, `==`, `hashCode`, JSON key `mvrv`) in
  lib/models/indicator_setup.dart (data-model.md `IndicatorSetup.mvrv`)
- [X] T016 `ChartPane.mvrv` appended to `defaultOrder` in lib/models/pane_order.dart, and its `paneName()` branch
  (`MVRV Z`) in lib/l10n/app_strings.dart (data-model.md "ChartPane")
- [X] T017 [P] `OnChainRepository` in lib/data/onchain_repository.dart; `CoinMetricsRepository`, `parseMvrvAssets()`,
  `parseMvrvDays()` in lib/data/coin_metrics_repository.dart; `parseMvrvDays()` skips rows that break data-model.md
  `MvrvDay.day`, `MvrvDay.marketValue` or `MvrvDay.mvrv` (data-model.md "OnChainRepository", "CoinMetricsRepository";
  research.md D1, D5)
- [X] T018 `MvrvFeed`, `MvrvSupport`, sealed `MvrvState` in lib/state/mvrv_feed.dart (data-model.md "MvrvFeed";
  research.md D3, D4)
- [X] T019 `AppState.setMvrv()` in lib/state/app_state.dart (data-model.md "AppState")
- [X] T020 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 2b: State tests of `setMvrv()` (separate session)

**Why separate** (owner's decision, 2026-11-26): in the session that built Phase 2 the response writing these tests was
stopped by a safety classifier before its edit ran, and that session may not produce that content again. `setMvrv()`
(T019) is implemented and `scripts/check.sh` passed (788 tests) without these tests. Do this phase in a new Claude Code
session; it does not block Phase 3.

- [X] T011 [P] State tests in test/state/app_state_test.dart (a new group; add the import of
  `package:fin_chart/models/mvrv_config.dart` in its own edit first): `setMvrv()` writes only `setup.<SYMBOL>`, an
  unchanged value neither notifies nor writes, "Reset this chart" and "Make default" carry it (data-model.md
  "AppState"); follow the existing "Delta and CVD settings" group
- [X] T011a Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 3: User Story 1 - See the MVRV Z-Score of BTC under the daily chart (Priority: P1) 🎯 MVP

**Goal**: On BTCUSDT 1d the "MVRV Z" switch adds a sub-pane with the line, the zero line, both BTC zones, axis labels
and a legend; loading never delays the candles; a failure offers a retry

**Independent Test**: on BTCUSDT 1d turn on MVRV Z: a chosen day's value equals the reference computation; long-press
shows that day's value; restart keeps it on for BTCUSDT only (spec.md US1)

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T021 [P] [US1] Alignment tests for daily candles in test/indicators/mvrv_test.dart: `mvrvForCandles()` with the
  1-day interval: a candle's own UTC day, days before the series and a gap → null, and the newest day without a
  published value → null (FR-009, no estimate) (data-model.md `mvrvForCandles`); `mvrvAxisRange()`: always includes 0,
  widens to extreme values (10, −1), is not raised to 7 when the values stay low (data-model.md `mvrvAxisRange`)
- [X] T022 [US1] SC-002 test (same file as T021, written after it) in test/indicators/mvrv_test.dart: a recorded BTC fixture (a few hundred days in
  test/indicators/fixtures/, taken from the real response shape) and five sampled days computed with an independent
  two-pass formula match `mvrvZScore()` to two decimals
- [X] T023 [US1] Widget flows in test/widget/app_flow_test.dart with `FakeOnChainRepository`: `mvrv-switch` on BTCUSDT 1d
  adds the sub-pane and the legend `MVRV Z <value>` in three taps from the chart (indicators button, switch, close;
  SC-001); the candles show while the fake's values are gated (SC-003); long-press shows that day's value; the newest
  day without a value shows `MVRV Z —` (FR-009); pane order up / down and off; restart keeps it for BTCUSDT and not
  ETHUSDT; a failure shows `mvrv-retry`, a live candle pushed meanwhile still updates the chart (SC-005), and tapping
  the retry loads the values; Traditional Chinese and English texts (contracts/mvrv-pane.md "Chart sub-pane",
  "IndicatorSheet")
- [X] T024 [P] [US1] SC-004: a case with the MVRV pane on 1 000 candles in test/widget/candle_chart_paint_test.dart,
  same 2 ms limit

### Implementation for User Story 1

- [X] T025 [US1] `mvrvForCandles()` for intervals of one day or less and `mvrvAxisRange()` in lib/indicators/mvrv.dart
  (data-model.md `mvrvForCandles`, `mvrvAxisRange`; research.md D6, D7)
- [X] T026 [US1] Add `mvrvLoading` and `mvrvUnavailable` to lib/l10n/app_strings.dart, then
  lib/l10n/app_strings_zh_hant.dart and lib/l10n/app_strings_en.dart (contracts/mvrv-pane.md "AppStrings")
- [X] T027 [US1] `MvrvPane` and `MvrvPaneStatus` in lib/widgets/candle_chart.dart (data-model.md "MvrvPane"), then the
  painter branches `_range()` (through `mvrvAxisRange()`), `_drawAxisLabels()`, the paint `switch`
  (zones, zero line, line with breaks) and `_SubPaneLegend` (two decimals, `—`, status texts, `mvrv-retry` not under
  `IgnorePointer`) (research.md D7)
- [X] T028 [US1] `FinChartApp.onChain` and the app-owned `MvrvFeed` in lib/app.dart, passed to `ChartScreen` and the
  indicator sheet; `CoinMetricsRepository()` in lib/main.dart (research.md D5)
- [X] T029 [US1] In lib/screens/chart_screen.dart: `_subPane(ChartPane.mvrv, …)` builds `MvrvPane` from the feed
  (`stateOf()`, `mvrvForCandles()`, upper zone for `mvrvUpperZoneAsset`), listens to the feed, calls `ensure()` on open
  without waiting (data-model.md "ChartScreen / IndicatorSheet")
- [X] T030 [US1] `mvrv-switch` (title `MVRV Z`, `setMvrv()`) in lib/widgets/indicator_sheet.dart
  (contracts/mvrv-pane.md "IndicatorSheet")
- [X] T031 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - The same values on every interval (Priority: P2)

**Goal**: Intraday candles show their UTC day's value as steps; weekly candles the last published day of the week

**Independent Test**: for a day D the 1h candles of D, the 1d candle of D and (weekly) the last published day of D's
week show the same values (spec.md US2)

### Tests for User Story 2

- [X] T032 [P] [US2] Alignment tests in test/indicators/mvrv_test.dart: 1h and 15m candles of one UTC day share the
  value and change at 00:00 UTC; weekly candles take the latest day of `[start, start + 7 days)`, a week without values
  → null, the current week before its last day is published (data-model.md `mvrvForCandles`)
- [X] T033 [US2] Widget flows in test/widget/app_flow_test.dart: switching 1d → 1h → 1w keeps the sub-pane and shows the
  expected legend values; a live 1h candle of a new UTC day shows `—`; `ensure()` is called again on an interval switch
  and on resume (fake request log, no request when fresh)
- [X] T033a [US2] FR-011 tests (owner report 2026-11-27: on 15m the pane stayed empty): `mvrvLatest()` in
  test/indicators/mvrv_test.dart, `formatUtcDate()` in test/util/, and a widget flow in test/widget/app_flow_test.dart:
  15m candles all after the latest published day show `Key('mvrv-legend-latest')` with its value and date, in both
  languages; a candle inside a gap still shows `—`

### Implementation for User Story 2

- [X] T034 [US2] Weekly alignment in `mvrvForCandles()` in lib/indicators/mvrv.dart (research.md D6)
- [X] T035 [US2] In lib/screens/chart_screen.dart: pass the interval length to `mvrvForCandles()`, call `ensure()` on
  interval switch and in the lifecycle `onShow`
- [X] T035a [US2] FR-011: `mvrvLatest()` in lib/indicators/mvrv.dart, `formatUtcDate()` in lib/util/format.dart,
  `mvrvLatest(value, date)` in `AppStrings` (both languages), `MvrvPane.latest` and the legend branch in
  lib/widgets/candle_chart.dart, set from the ready series in lib/screens/chart_screen.dart
- [X] T036 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Other assets with on-chain data (Priority: P3)

**Goal**: Any symbol whose base asset is in the catalog gets the sub-pane (lower zone only); unsupported assets show a
disabled switch with a reason and cause no request

**Independent Test**: ETHUSDT shows ETH values without the upper zone; a symbol whose asset is not in the catalog has a
disabled switch with the reason (spec.md US3)

### Tests for User Story 3

- [X] T037 [US3] Widget flows in test/widget/app_flow_test.dart: ETHUSDT with MVRV Z on shows ETH's values and the
  painter's `MvrvPane.upperZone` is false; a symbol outside the fake catalog has `mvrv-switch` disabled with
  `mvrvUnsupported` and the request log has no values request for it; "Make default" with MVRV Z on, then a first
  opening of an unsupported symbol shows `MVRV Z` + `mvrvUnsupported` in the sub-pane; the catalog request happens once
  when the sheet opens; while the catalog fails the switch stays enabled; the reason in Traditional Chinese
  (`AppStringsZhHant().mvrvUnsupported`) and in English (`Not available for this asset`) (FR-010)

### Implementation for User Story 3

- [X] T038 [US3] Add `mvrvUnsupported` to lib/l10n/app_strings.dart, then lib/l10n/app_strings_zh_hant.dart and
  lib/l10n/app_strings_en.dart (contracts/mvrv-pane.md "AppStrings")
- [X] T039 [US3] In lib/widgets/indicator_sheet.dart: `ensureCatalog()` when the sheet opens; `mvrv-switch` disabled
  with subtitle `mvrvUnsupported` for `MvrvSupport.unsupported` (data-model.md `MvrvFeed.support`); the sheet gets the
  `MvrvFeed` here (T028 passed it to `ChartScreen` only, the sheet had no use for it before this task)
- [X] T040 [US3] In lib/screens/chart_screen.dart: `MvrvPaneStatus.unsupported` for an unsupported asset (no `ensure()`
  call), `upperZone` only for `mvrvUpperZoneAsset`; `ensureCatalog()` before `ensure()` when a chart opens with MVRV Z
  on (research.md D3), and the reason in the sub-pane legend
- [X] T041 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories work independently

---

## Phase 6: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T042 Update `specs/architecture.md` as listed in plan.md Design Delta: component diagram (on-chain repository,
  `MvrvFeed`), "Opening a chart" (non-blocking `ensure()`), "Painting the chart" (`MvrvPane`), class diagrams, Stored
  Data (`mvrv` in setups), Decision Log (repository interfaces beyond `MarketRepository`)
- [X] T043 [P] Add the 012 row to the index in specs/README.md
- [X] T044 Dual design documents: update `format-comparison.md` (Implementation Scope actual column, measurements,
  Effort, `/speckit-analyze` findings, Verdict) and the Decision Log of `legacy-design.md`
- [X] T045 Update `CLAUDE.md`: tree entries of the new and changed files and tests, "Market Data" (the Coin Metrics
  Community API requests), the screens-through-a-repository principle, wiring of the new sub-pane, Roadmap
- [ ] T046 Manual validation: the owner runs quickstart.md steps 1–8 on the web and on Android; record the result in
  format-comparison.md
- [X] T047 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch
- [ ] T048 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: the design gate; T003 (owner confirmation) blocks every code task
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3+)**: All depend on Foundational phase completion; proceed in priority order (P1 → P2 → P3)
- **Documentation and Handoff (Final Phase)**: Depends on all desired user stories being complete

### Within Each User Story

- Tests MUST be written and FAIL before implementation
- Models and pure functions before state, state before screens and widgets
- Strings (`AppStrings`, then both languages) before the widgets that read them
- `MvrvPane` (T027) before `ChartScreen` builds it (T029); the app wiring (T028) before the screen and sheet use the feed
- Story complete (checks pass) before moving to the next priority

### Parallel Opportunities

- Phase 2 tests T005–T011 touch different files; implementation T012, T013, T014 and T017 are independent new files
- US1: T021, T022 (same file, write together) and T024 in parallel with T023
- US2 and US3 change the same screen and sheet files, so they run one after the other

### Parallel Example: Phase 2

```text
T006 test/models/mvrv_day_test.dart      T012 lib/models/mvrv_day.dart
T007 test/indicators/mvrv_test.dart      T013 lib/indicators/mvrv.dart
T008 test/data/coin_metrics_repository_test.dart   T017 lib/data/*.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: design gate (owner confirmation)
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1
4. **STOP and VALIDATE**: BTCUSDT 1d with real data (quickstart steps 1–3), report to the user

### Incremental Delivery

1. Setup + Foundational → Foundation ready
2. User Story 1 → test independently → report
3. User Story 2 → test independently → report
4. User Story 3 → test independently → report

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- Verify tests fail before implementing
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
