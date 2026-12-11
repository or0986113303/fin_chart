---

description: "Task list for 029-wallet-count-pane"
---

# Tasks: Holder Supply Sub-pane ("wallet chart", BTC, ETH)

**Input**: Design documents from `/specs/029-wallet-count-pane/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/holders-pane.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. The wrapper of this feature is `BGeometricsRepository` (group `holders`, web).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

**Template note**: fin_chart override of the Spec Kit 1.4.3 built-in tasks template. Merge upstream
changes by hand after a Spec Kit upgrade.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- Flutter single project: `lib/` and `test/` at repository root (see `plan.md` Project Structure)
- `.dart` files are changed only with the Edit/Write tools (Constitution, Development Workflow); one Edit or Write per
  Dart file per message, definitions before their uses (CLAUDE.md item 6)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.
- The source allows 15 requests a day per address (research D1): count every real request (fixtures, integration runs,
  walk-throughs); every `scripts/check.sh` run spends one through the `holders` group once T022 exists; stop and
  report when fewer than 3 remain for the day.

Contract ids (V, A, P, L) refer to [contracts/holders-pane.md](contracts/holders-pane.md); D ids to
[research.md](research.md).

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Recorded answers of the source, the base of every parser test

- [x] T001 First thing on a day with the quota unused (or on a day of its own), record answers of the source into
  test/data/fixtures/ with `curl` (9 requests, research D9), each with
  `?startday=` about 60 days back to keep them small: `bgeometrics_hodl_waves.json`, the six
  `bgeometrics_coins_addr_<band>.json` (`1`, `10-1`, `100-10`, `1K-100`, `10K-1K`, `10K`), `bgeometrics_eth_active_1y.json`,
  `bgeometrics_eth_supply.json`; note the date, the request count and the remaining quota in the session log draft
- [x] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Models, configuration, pane kind, alignment and the repository interface every story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T003 [P] Unit tests in test/models/holder_supply_test.dart: `HolderCoin.fromAsset()` and `supports()` (data-model.md
  `HolderCoin.supports`: ETH holding time only); `HolderGroup` lists per form; `HolderDay` validity (data-model.md
  `HolderDay.day`, `HolderDay.values`); `HolderSeries.merge()` (newer wins on a day, ascending, no duplicates),
  `latest`, JSON round trip and bad data (another version / coin / form, bad rows dropped)
- [X] T004 [P] Unit tests in test/models/holder_supply_config_test.dart and new cases in
  test/models/indicator_setup_test.dart and test/models/pane_order_test.dart: `HolderSupplyConfig` defaults, `copyWith`,
  `==`, JSON with an unknown form (data-model.md `HolderSupplyConfig.form`); `IndicatorSetup.holders` round trip and its
  default for older JSON; `ChartPane.holders` appended to older orders
- [X] T005 [P] Unit tests in test/indicators/holder_supply_test.dart: `holderSupplyForCandles()` for 15m / 1h / 4h / 1d
  (the candle's UTC day, A1), 1w (the newest day of the seven, A2), gaps and candles before the history (A3), local-time
  candle times; `holderAxisRange()` (visible values only, 8 % padding, null without values)
- [X] T006 Create lib/models/holder_supply.dart (data-model.md `HolderForm`, `HolderCoin`, `HolderGroup`;
  data-model.md `HolderDay.day`, `HolderDay.values`; data-model.md `HolderSeries.coin`, `HolderSeries.form`,
  `HolderSeries.days`); T003 passes
- [X] T007 Create lib/models/holder_supply_config.dart (data-model.md `HolderSupplyConfig.enabled`,
  `HolderSupplyConfig.form`), add `holders` to `IndicatorSetup` in lib/models/indicator_setup.dart and
  `ChartPane.holders` after `stablecoins` in lib/models/pane_order.dart; T004 passes; existing tests that enumerate panes
  or setup JSON gain the value without changing their assertions
- [X] T008 Create lib/indicators/holder_supply.dart (data-model.md "Alignment"); T005 passes
- [X] T009 Create lib/data/holder_supply_repository.dart (data-model.md `HolderSupplyRepository.fetchDays`) and
  test/support/fake_holder_supply_repository.dart (series per coin and form, errors, gates, request log with `from`)
- [X] T010 Add `AppState.setHolders(symbol, HolderSupplyConfig)` in lib/state/app_state.dart (the per-symbol mutator
  pattern), with tests in test/state/app_state_test.dart
- [X] T011 Add every new text to lib/l10n/app_strings.dart, app_strings_en.dart and app_strings_zh_hant.dart (pane name
  via `paneName()`, switch, form names, group labels, `holdersUnsupported`, `holdersBtcOnly`, loading / unavailable /
  retry, daily note, `holdersSource` "BGeometrics"), with cases in test/l10n/app_strings_test.dart
- [X] T012 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready; with the switch off every chart looks as before (SC-004)

---

## Phase 3: User Story 1 - See holders by holding time under a BTC or ETH chart (Priority: P1) 🎯 MVP

**Goal**: the sub-pane with the two holding-time lines for BTC and ETH, switched on in the indicator sheet

**Independent Test**: turn the sub-pane on for BTCUSDT and ETHUSDT with a fake repository; every day shows its values

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [X] T013 [P] [US1] Parser tests in test/data/bgeometrics_repository_test.dart on the T001 fixtures: `parseHodlWaves()`
  (every recorded day equals the sums of research D2 on the raw bands, SC-001, V1), `parseSingleSeries()` (decimal
  strings and numbers, `delayed` / `message` ignored), `combineEthHoldingTime()` (V3); requests with `MockClient`
  (paths, `startday`, no token), errors (network, 4xx, 429 as `MarketDataException.status`, a body that is not a list)
- [X] T014 [P] [US1] Feed tests in test/state/holders_feed_test.dart (memory only for now): `ensure()` loads once, a
  running load is shared, `stateOf()` loading / ready / failed, `retry()`, no repository = failed without requests
- [X] T015 [P] [US1] Pane tests in test/widget/holders_pane_test.dart: two lines in the group colours, broken at gaps,
  axis from `holderAxisRange()`, legend with and without the crosshair (A4, V4 `formatVolume()`), daily note (A1), the
  source credit (L5), both languages
- [X] T016 [P] [US1] Flow tests in test/widget/holders_flow_test.dart: `holders-switch` on BTCUSDT in two taps (SC-002,
  P1), values per candle on 1d / 1w / 1h, ETHUSDT and a BTC pair on another market (P2), several charts share one load
  (SC-005), switch off = nothing requested and the chart as before (SC-004)

### Implementation for User Story 1

- [X] T017 [US1] lib/data/bgeometrics_repository.dart: `BGeometricsRepository` (holding time for BTC and ETH, research
  D1, D2) and the pure parsers of data-model.md "Parsing" used so far; T013 passes
- [X] T018 [US1] lib/state/holders_feed.dart: `HoldersFeed` with `ensure()`, `retry()`, `stateOf()` (data-model.md
  `HoldersFeed.ensure`, `HoldersFeed.stateOf`), memory only; T014 passes
- [X] T019 [US1] `HoldersPane` (data-model.md `HoldersPane.values`, `HoldersPane.groups`, `HoldersPane.status`,
  `HoldersPane.latest`, `HoldersPane.dayNote` (implemented as the bool `intraday`, data-model.md), `HoldersPane.onRetry`), `SubPane.pane` → `ChartPane.holders`, `_paintHolders()`, and
  the `_range()`, `_drawAxisLabels()`, painting switch and `_SubPaneLegend` branches in lib/widgets/candle_chart.dart
  (one edit per message); T015 passes
- [X] T020 [US1] `FinChartApp` owns `HoldersFeed` (optional `holders` repository; lib/main.dart passes
  `BGeometricsRepository()`), `ChartScreen._ensureHolders()` at the moments of `_ensureMvrv()` and `HoldersPane` in
  `_subPane()` in lib/app.dart, lib/main.dart, lib/screens/chart_screen.dart
- [X] T021 [US1] `holders-switch` and the form buttons (`holders-form-time`, `holders-form-amount`) after the stablecoin
  switch in lib/widgets/indicator_sheet.dart; T016 passes
- [X] T022 [US1] Integration group `holders` (web only) in integration_test/src/holder_groups.dart and
  integration_test/src/manifest.dart: one real request through `BGeometricsRepository.fetchDays()` (BTC holding time
  from seven days back, every row with its 13 bands, a day within the last week, plausible sums) and a negative control
  on the same answer's recorded body (a band removed leaves no row); a 429 fails the case with "quota exhausted", the
  remaining count and the reset time (never a skip or a pass), research D9
- [X] T023 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: the holding-time form works for BTC and ETH

---

## Phase 4: User Story 2 - See holders by holding amount (Priority: P2)

**Goal**: the five balance bands for BTC; the form disabled on ETH

**Independent Test**: switch the form on BTCUSDT and ETHUSDT

### Tests for User Story 2

- [X] T024 [P] [US2] Parser tests in test/data/bgeometrics_repository_test.dart: `combineBalanceBands()` on the six
  fixtures (V2: days all six have, the last two summed), the six requests of a load
- [X] T025 [P] [US2] Flow tests in test/widget/holders_flow_test.dart: form switch redraws at once and is kept per symbol;
  five lines in their colours; on ETHUSDT `holders-form-amount` disabled with `holdersBtcOnly` while the time form
  works (P3, US2 s3)

### Implementation for User Story 2

- [X] T026 [US2] BTC balance form in lib/data/bgeometrics_repository.dart (research D3); T024 passes
- [X] T027 [US2] Five-group legend and colours in lib/widgets/candle_chart.dart and the ETH rule in
  lib/widgets/indicator_sheet.dart (data-model.md `HolderCoin.supports`); T025 passes
- [X] T028 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

---

## Phase 5: User Story 3 - Turn the sub-pane on and off and place it (Priority: P2)

**Goal**: unsupported coins, pane order, reset, make default and pane heights

### Tests for User Story 3

- [X] T029 [P] [US3] Flow tests in test/widget/holders_flow_test.dart: a SOL chart shows the switch disabled with
  `holdersUnsupported` (P2, FR-007); the pane moves in the pane order; reset and make default (FR-006); its height is
  resizable and kept per kind (028); a restart keeps the switch and form (P4)

### Implementation for User Story 3

- [X] T030 [US3] Disabled switch for unsupported coins in lib/widgets/indicator_sheet.dart, and whatever T029 shows
  missing; T029 passes
- [X] T031 [US3] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

---

## Phase 6: User Story 4 - Loading, failures and the source (Priority: P3)

**Goal**: stored days, incremental refresh, the request budget, failures and retry

### Tests for User Story 4

- [X] T032 [P] [US4] Store tests in test/data/settings_store_test.dart: `holders.<coin>.<form>` and `holdersRequests`
  round trips, unreadable values → null / empty
- [X] T033 [P] [US4] Feed tests in test/state/holders_feed_test.dart: stored series first without a request; a refresh
  only when the newest day is older than expected (BTC yesterday, ETH eight days ago) and the last try ≥ 1 h ago, from
  the newest stored day minus 7 (L3); the budget of 6 an hour and 12 a day across a restart (data-model.md
  `HoldersFeed` budget, L4); a 429; a failure keeps a stored series (L2)
- [X] T034 [P] [US4] Flow tests in test/widget/holders_flow_test.dart: candles shown while loading (L1), unavailable
  with `holders-retry` and a successful retry (L2), a restart shows the stored lines without a request; the amount form
  failing while the time form is ready affects the amount form only (spec Edge Cases)

### Implementation for User Story 4

- [X] T035 [US4] `loadHolderSeries()` / `saveHolderSeries()` / `loadHolderRequests()` / `saveHolderRequests()` in
  lib/data/settings_store.dart (data-model.md SettingsStore keys `holders.<coin>.<form>` and `holdersRequests`);
  T032 passes
- [X] T036 [US4] Storage, refresh rule and budget in lib/state/holders_feed.dart (data-model.md `HoldersFeed.ensure`,
  budget; data-model.md `HolderSupplyRepository.requestCount` for the cost of a load), `now` injectable; T033 and T034
  pass
- [X] T037 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

### Follow-up of the post-implementation `/speckit-analyze` (I2, owner's choice (b), 2026-12-11)

- [X] T045 [P] [US4] Store tests in test/data/settings_store_test.dart: `holdersAttempts` round trip (data-model.md
  SettingsStore key `holdersAttempts`), unreadable → empty, unknown series and non-integers left out, a failing storage
- [X] T046 [P] [US4] Feed tests in test/state/holders_feed_test.dart: a restart within an hour of the last try of a series
  whose newest day is missing makes no request; an hour after it, one; a budget refusal counts as a try; the try is
  stored per series (SC-005, L3); a series without stored days tried within the hour is unavailable with the retry
  (data-model.md `HoldersFeed.triedRecently`)
- [X] T047 [US4] `loadHolderAttempts()` / `saveHolderAttempts()` in lib/data/settings_store.dart and the stored last try
  in lib/state/holders_feed.dart (data-model.md `HoldersFeed.ensure`, `HoldersFeed.triedRecently`); T045 and T046 pass
- [X] T048 [US4] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until
  the analyzer reports zero issues and all tests and the language check pass

---

## Phase 7: Performance

- [X] T038 [P] Timing test test/widget/holders_perf_test.dart (SC-003): the sub-pane adds at most 1 ms per paint on
  1 000 daily and weekly candles, both forms, as test/widget/stablecoin_perf_test.dart measures
- [X] T039 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the
  analyzer reports zero issues and all tests and the language check pass

---

## Phase 8: Documentation and Handoff

**Purpose**: Keep the design documents true to `develop` (fixed tasks, keep them)

- [X] T040 Update `specs/architecture.md` as listed in plan.md Design Delta
- [X] T041 Dual design documents: fill the "Actually changed" column and the Verdict of `format-comparison.md`, the
  Decision Log of `legacy-design.md`; mark `spec.md` and `legacy-design.md` Implemented
- [X] T042 Update `CLAUDE.md` (layout, on-chain sub-pane conventions, Market Data: BGeometrics and its limits, Roadmap),
  `README.md` and the index in `specs/README.md`
- [X] T043 Add a `docs/SESSION_LOG.md` note (Done / Status / Next) on this branch, with the requests spent on the source
- [X] T044 Run `scripts/check.sh`

---

## Dependencies & Execution Order

- **Setup (Phase 1)** → **Foundational (Phase 2)** → **US1 (Phase 3)** → US2, US3, US4 (Phases 4-6, each after US1;
  US4 changes the feed, so it follows US2 and US3 to keep the feed's edits in one place) → Performance → Documentation
- T045-T048 continue US4 (added by the post-implementation `/speckit-analyze`); they change the store and the feed
  again, so they come after T037 and before T044
- Within each story: tests first and failing, models and pure functions before state, state before widgets
- lib/widgets/candle_chart.dart, lib/state/holders_feed.dart and lib/data/bgeometrics_repository.dart change in several
  tasks: one edit per message, in task order

### Parallel Opportunities

- Phase 2: T003, T004, T005 (different test files)
- US1: T013-T016; US4: T032-T034; US4 follow-up: T045-T046

## Parallel Example: Phase 2

```text
T003 test/models/holder_supply_test.dart
T004 test/models/holder_supply_config_test.dart (+ indicator_setup_test, pane_order_test)
T005 test/indicators/holder_supply_test.dart
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1 (fixtures) and Phase 2
2. Phase 3: holding time for BTC and ETH
3. **STOP and VALIDATE**: the MVP requests the source on every start until US4 stores the days; keep walk-throughs
   to a minimum until then

### Incremental Delivery

1. US1 → US2 (BTC balance) → US3 (placement) → US4 (storage and budget, required before merging: FR-009)
2. Performance → Documentation and Handoff

---

## Notes

- [P] tasks = different files, no dependencies
- Commit only when the user asks; the pre-commit hook runs `scripts/check.sh` and must never be bypassed
- Every real request to the source counts against 15 a day per address
