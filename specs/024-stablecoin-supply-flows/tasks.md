---

description: "Task list for 024 daily stablecoin issuance and redemption"
---

# Tasks: Daily Stablecoin Issuance and Redemption

**Input**: Design documents from `/specs/024-stablecoin-supply-flows/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/stablecoin-pane.md, quickstart.md

**Tests**: REQUIRED (Constitution II, Testability First). Every phase that adds or changes logic
starts with its test tasks. Code that `flutter test` cannot reach goes into a thin wrapper whose
integration test (a group under `integration_test/`) is a task of the same phase; a manual check
is never the only verification of a task. No new wrapper: `CoinMetricsRepository HTTP` stays covered by the `onchain`
group, which gains stablecoin cases (research D10).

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
  Dart file per message, a definition before its use in a later message (CLAUDE.md item 6)
- Contract rule ids (S, F, A, P, L, M) refer to [contracts/stablecoin-pane.md](contracts/stablecoin-pane.md)

## Phase Rules (apply to every phase)

- Test tasks come before the implementation tasks they cover; run them and confirm they fail first.
- The last task of every phase is: "Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`,
  explain the root cause and fix until the analyzer reports zero issues and all tests and the
  language check pass."
- `scripts/check.sh` includes the integration tests (emulator and headless Chrome), and the pre-commit
  hook runs it for every commit; its per-item results are reported to GitHub on push and are required
  for every pull request into `develop` and `main`.
- Three failed rounds on the same problem: stop and report to the user.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: The recorded sample SC-001 is tested against (no new package, research D11)

- [ ] T001 Cut `test/data/fixtures/coin_metrics_stablecoins.json` from `.dev/024-sources/cm-usdt.json` and `.dev/024-sources/cm-usdc.json`: a Coin Metrics answer (`{"data": [...]}`, rows `asset`, `time`, `IssTotNtv`, `SplyCur` as strings, assets interleaved by day as the service sends them) with the rows of both coins from 2026-08-01 to 2026-12-06 (128 days each, so 2026-08-02 onward has a previous day; the USDT batch days 2026-08-10 and 2026-08-21 of research D1 inside); values copied unchanged (research D9)
- [ ] T002 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Models, flows, the repository method, the feed and the setting that every user story depends on

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

### Tests for the foundation

- [ ] T003 [P] Unit tests in `test/models/stablecoin_test.dart`: `Stablecoin` order, `asset`, `symbol`, `color` and `fromAsset()` (data-model.md `Stablecoin`); `StablecoinFlow` equality, `net`, `+` (data-model.md `StablecoinFlow.issued`, `.redeemed`, `.net`); `stablecoinFlows()` (contract S3, research D2): first row and a row after a gap give no flow, `redeemed = max(0, issued − Δsupply)` incl. a clamped day, `net = issued − redeemed`, unmodifiable result
- [ ] T004 [P] Unit tests in `test/models/stablecoin_config_test.dart`: defaults, `copyWith()`, equality, JSON round trip, unknown `form` → `issuedRedeemed`, non-bool `enabled` unreadable (data-model.md `StablecoinConfig.enabled`, `StablecoinConfig.form`); additions to `test/models/indicator_setup_test.dart` (the `stablecoins` field in `copyWith()`, `==`, JSON; a setup without it reads the default) and to `test/models/pane_order_test.dart` (`ChartPane.stablecoins` last in `defaultOrder`, stored orders without it get it appended, contract P6)
- [ ] T005 [P] Tests in `test/data/coin_metrics_repository_test.dart` (additions) for contract S1–S4: the request URL and parameters with `MockClient`, paging on the same service only and at most 10 pages, `parseStablecoinDays()` on the T001 fixture (both coins, ascending, interleaved rows grouped) and on bad rows (unreadable day, missing / non-finite / negative values, unknown asset), errors as `MarketDataException.status` / `.network`; SC-001: on every fixture day the flows equal the D2 formulas evaluated in the test from the raw strings, plus three days checked by hand (one USDT batch day, one USDC day with redemption larger than issuance, one USDT day without issuance)
- [ ] T006 [P] Tests in `test/state/stablecoin_feed_test.dart` for contract F1–F5 with `FakeOnChainRepository` and an injectable clock: one shared load, no request when every coin has yesterday, hourly reload while a coin lacks yesterday, failure without a series → `StablecoinFailed`, failure with a series keeps it ready, `retry()`, no repository → loading and no request, no notification after `dispose()`

### Implementation for the foundation

- [ ] T007 [P] Create `lib/models/stablecoin.dart`: `Stablecoin`, `StablecoinSupplyRow`, `StablecoinFlow`, `StablecoinSeries` and pure `stablecoinFlows()` as in data-model.md (`Stablecoin.asset`, `.symbol`, `.color`; `StablecoinSupplyRow.day`, `.issued`, `.supply`; `StablecoinFlow.issued`, `.redeemed`, `.net`)
- [ ] T008 [P] Create `lib/models/stablecoin_config.dart`: `StablecoinForm`, `StablecoinConfig` (data-model.md `StablecoinConfig.enabled`, `StablecoinConfig.form`)
- [ ] T009 Add `stablecoins` to `lib/models/indicator_setup.dart` (data-model.md `IndicatorSetup`) and `ChartPane.stablecoins` to `lib/models/pane_order.dart` (data-model.md `ChartPane`); add the `ChartPane.stablecoins` branch to every exhaustive switch the analyzer reports (`AppStrings.paneName()` with `stablecoinTitle` in `lib/l10n/app_strings.dart`, `app_strings_en.dart` "Stablecoin issuance / redemption", `app_strings_zh_hant.dart`; `ChartScreen._subPane()` returning no pane for now; `IndicatorSheet`'s enabled switch)
- [ ] T010 Add `fetchStablecoinDays()` to `lib/data/onchain_repository.dart`; implement it with top-level `parseStablecoinDays()` in `lib/data/coin_metrics_repository.dart` (research D1, D3, contract S1–S4); add `fetchStablecoinDays()` with `stablecoinSeries`, `stablecoinGate`, `stablecoinError` and a request count to `test/support/fake_onchain_repository.dart`
- [ ] T011 Create `lib/state/stablecoin_feed.dart`: `StablecoinFeed`, `StablecoinState` and its three classes (data-model.md `StablecoinFeed.retryAfter` (one hour), `StablecoinFeed.ensure()`, `StablecoinFeed.retry()`, `StablecoinFeed.state`; data-model.md `StablecoinState`; research D4)
- [ ] T012 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: Foundation ready - user story implementation can now begin

---

## Phase 3: User Story 1 - See daily issuance and redemption under the chart (Priority: P1) 🎯 MVP

**Goal**: With the stablecoin config enabled for a symbol, its chart shows the stacked USDT / USDC bars per candle in
the chosen form, with the axis and the legend.

**Independent Test**: a chart whose setup has `stablecoins.enabled` (set through `IndicatorSetup` in the test) and a
fake series shows one bar stack per candle with a flow, at the fixture's values, and the legend names the latest common
day (contract A1, P3, L2).

### Tests for User Story 1

> **NOTE: Write these tests FIRST, ensure they FAIL before implementation**

- [ ] T013 [P] [US1] Unit tests in `test/indicators/stablecoin_flows_test.dart` for contract A1–A3: 15m / 1h / 4h / 1d candles get their UTC day's flow, null without one; weekly candles sum the published days of `[start, start + 7 days)`, null when none, a partial current week; `stablecoinLatest()` with both coins on the same day and with one coin a day ahead; `stablecoinAxisRange()` for both forms (stacked extremes, 0 included, 8 % padding, `(-1, 1)` without values)
- [ ] T014 [P] [US1] Painter tests in `test/widget/stablecoin_pane_test.dart` with `TestRecordingCanvas` for contract P3–P5: issued / redeemed form stacks issuance upward (USDT, then USDC) and redemption downward (USDT nearest zero); net form puts positive nets up and negative down; bar width `barW`; zero line; colours `0xFF4CAF50` / `0xFF2196F3`; candles without a flow draw no bar; axis labels in the short volume form
- [ ] T015 [P] [US1] Legend tests in `test/widget/stablecoin_pane_test.dart` (same file as T014, after it) for contract L1, L2, L5, L6: crosshair on a daily candle → `stablecoin-legend-day` with `stablecoinDay(date)` and `stablecoin-legend-usdt` / `-usdc` `+issued / −redeemed`; net form → signed nets; `1h` → `stablecoinDaily(date)`; `1w` → `stablecoinWeek(Monday)`; no crosshair or a candle without a flow → `stablecoinLatest(date)` and the latest common day's amounts; `stablecoin-legend-source` reads `Coin Metrics`; the text of `stablecoin-legend-usdt` is drawn in `0xFF4CAF50` and of `stablecoin-legend-usdc` in `0xFF2196F3`, the bar colours (contract P4, spec US1 scenario 8); a published zero day (issued and redeemed 0) under the crosshair names that day with `+0 / −0` (net form `0`), while a candle without a flow falls back to the latest day (FR-007); both languages

### Implementation for User Story 1

- [ ] T016 [US1] Create `lib/indicators/stablecoin_flows.dart`: `stablecoinForCandles()`, `stablecoinLatest()`, `stablecoinAxisRange()` (data-model.md "Aligned values", research D5)
- [ ] T017 [US1] Add the texts to `lib/l10n/app_strings.dart` (the abstract members of research D8 except `stablecoinTitle`, already added by T009, and the concrete getter `onChainSource` returning `Coin Metrics`), then `lib/l10n/app_strings_en.dart` and `lib/l10n/app_strings_zh_hant.dart`
- [ ] T018 [US1] Add `StablecoinPane`, `StablecoinPaneStatus` and `StablecoinDayNote` to `lib/widgets/candle_chart.dart` (data-model.md `StablecoinPane.values`, `StablecoinPane.form`, `StablecoinPane.status` (`StablecoinPaneStatus { ready, loading, unavailable }`), `StablecoinPane.latest`, `StablecoinPane.dayNote` (`StablecoinDayNote { daily, intraday, weekly }`), `StablecoinPane.onRetry`, `StablecoinPane.legendTakesTaps` (unavailable with a retry only)), then the painter branches `_range()`, `_drawAxisLabels()`, the paint switch (`_paintStablecoins()`, research D7) and the `_SubPaneLegend` branch (research D8), one Edit per message
- [ ] T019 [US1] Wire `lib/screens/chart_screen.dart`: `widget.stablecoins` (`StablecoinFeed?`), `_ensureStablecoins()` on open, interval switch, `onShow` and when the config turns on (never awaited); `_subPane()` builds `StablecoinPane` from the feed state with `stablecoinForCandles()` and the day note of the interval; `_buildChart()` listens to the feed; then `lib/app.dart` owns `StablecoinFeed(repository: widget.onChain)`, disposes it and passes it to `ChartScreen`
- [ ] T020 [US1] Widget flow test in `test/widget/stablecoin_flow_test.dart`: an app with `FakeOnChainRepository` (series from the fixture) and a symbol whose setup has the pane on shows the bars and the legend (Independent Test above); the pane on a chart of every market (contract P8); spec US1 scenario 2: after a pan, a pinch zoom and a pushed live candle (`FakeRepository.enableLive()`), the bar of each candle still has its own day's values (the painter's aligned lists follow the candles) and the axis fits the visible candles; spec US1 scenario 6: with the config off the chart has no `StablecoinPane`, its other sub-panes and `pricePaneIndex` are unchanged, and no stablecoin request is made
- [ ] T021 [US1] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Story 1 is functional and testable independently

---

## Phase 4: User Story 2 - Turn the sub-pane on and off and place it (Priority: P1)

**Goal**: The indicator sheet turns the pane on and off per symbol, chooses the form, moves it in the pane order; the
choice is kept and follows reset / make default.

**Independent Test**: turn the pane on for BTCUSDT and move it above RSI; a new `AppState` on the same store still has it
on and in place for BTCUSDT and off for ETHUSDT; make default turns it on for a symbol opened for the first time
(spec US2).

### Tests for User Story 2

- [ ] T022 [P] [US2] Tests in `test/state/app_state_test.dart` (additions): `setStablecoins(symbol, config)` changes only that symbol's setup, unchanged value returns true without notifying or writing, persisted in `setup.<SYMBOL>`; reset and make default carry it (contract P7)
- [ ] T023 [P] [US2] Widget tests in `test/widget/stablecoin_flow_test.dart` (additions) for contract P1, P2, P6, SC-002: two taps turn the pane on (`indicators-button`, `stablecoin-switch`; scrolling is not a tap) and it appears at once; `stablecoin-form-issued-redeemed` / `stablecoin-form-net` shown while on, switch the form at once and are stored; the pane moves in the pane order; the interval switch keeps it on; switch row texts in both languages; restart keeps it per symbol

### Implementation for User Story 2

- [ ] T024 [US2] Add `setStablecoins()` to `lib/state/app_state.dart` (CLAUDE.md "AppState mutators")
- [ ] T025 [US2] Add the switch row (`stablecoin-switch`, `stablecoinTitle`, `stablecoinHint`) and, while on, the form choice (`stablecoin-form-issued-redeemed`, `stablecoin-form-net`) to `lib/widgets/indicator_sheet.dart`, after the MVRV Z row
- [ ] T026 [US2] Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: User Stories 1 and 2 work independently

---

## Phase 5: User Story 3 - Loading, delays and failures (Priority: P2)

**Goal**: The chart never waits for the flows; the pane shows loading, unavailable with a retry, and the latest day while
the newest candles have none; the real service is covered by the integration group.

**Independent Test**: with the fake's stablecoin load held by its gate the candles show and the pane says loading; with
an error the pane offers `stablecoin-retry`; a tap loads again and the bars show (spec US3).

### Tests for User Story 3

- [ ] T027 [P] [US3] Widget tests in `test/widget/stablecoin_flow_test.dart` (additions) for contract L3, L4 and SC-004: loading (gate held) with the candles shown at once; failure → `stablecoin-retry` with `stablecoinUnavailable`, a tap calls `retry()` and the bars appear; a second chart opened in the same run makes no new request; candles newer than the latest day show no bar and the legend names the latest common day (spec US3 scenario 4)
- [ ] T028 [P] [US3] Integration cases in `integration_test/src/onchain_groups.dart` (research D10): the real stablecoin history (both coins ≥ 2 500 days, ascending, a day within the last 3 days, last 30 days' issued and redeemed in `[0, 100e9]`) and the negative control (a real answer with `SplyCur` removed from every row gives no flows); the manifest entry `CoinMetricsRepository HTTP` stays the covered wrapper

### Implementation for User Story 3

- [ ] T029 [US3] Complete the loading / unavailable branches of `_SubPaneLegend` in `lib/widgets/candle_chart.dart` (`stablecoin-legend-status`, `stablecoin-retry`) and let the legend take taps through `IgnorePointer` when `StablecoinPane.legendTakesTaps` (as `MvrvPane`); pass `onRetry: feed.retry` from `lib/screens/chart_screen.dart`
- [ ] T030 [US3] Run `scripts/check.sh` (includes the integration tests of T028); on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

**Checkpoint**: All user stories are independently functional

---

## Phase 6: Polish & Cross-Cutting Concerns

- [ ] T031 [P] MVRV Z credit (FR-008a, contract L5a): test in `test/widget/stablecoin_pane_test.dart` that the MVRV legend shows `mvrv-legend-source` reading `Coin Metrics` in the ready, loading, unavailable and unsupported states; then add it to the `MvrvPane` branch of `_SubPaneLegend` in `lib/widgets/candle_chart.dart` with `AppStrings.onChainSource`
- [ ] T032 [P] Timing test `test/widget/stablecoin_perf_test.dart` for contract M1 / SC-003: one paint of 1 000 daily and of 1 000 weekly candles with the pane (fixture-like flows on every candle) at most 1 ms more than without it (median of 101 after a warm-up, as `moon_phase_perf_test.dart`)
- [ ] T033 Update `specs/architecture.md` (Component Diagram, "Opening a chart and loading candles", "Changing indicator settings", "Painting the chart", Class Diagrams, Stored Data, Decision Log), `CLAUDE.md` (Architecture layout and tests, the `MvrvPane` convention paragraph extended to `StablecoinPane`, Market Data: the stablecoin request, Roadmap "Done: 024"), `README.md` (feature list), `specs/README.md` (024 Implemented)
- [ ] T034 Fill the "Actually changed" column and the Verdict of `specs/024-stablecoin-supply-flows/format-comparison.md`; set the Status of `spec.md` and `legacy-design.md` to Implemented and record any divergence in the legacy Decision Log
- [ ] T035 Walk through `specs/024-stablecoin-supply-flows/quickstart.md` "Automated" commands
- [ ] T036 Run `scripts/check.sh`; on failure read `.dev/logs/*-latest.log`, explain the root cause and fix until the analyzer reports zero issues and all tests and the language check pass

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies
- **Foundational (Phase 2)**: after Setup (T005 reads the T001 fixture); blocks every user story
- **US1 (Phase 3)**: after Foundational
- **US2 (Phase 4)**: after Foundational; its widget tests use the pane of US1, so in practice after US1
- **US3 (Phase 5)**: after US1 (the legend and the screen wiring it completes)
- **Polish (Phase 6)**: after the stories; T031 needs `onChainSource` (T017)

### Within Each Phase

- Tests before implementation; models (T007, T008) before the setup and repository (T009, T010) before the feed (T011)
- T016 before T018 (the painter calls the axis range); T017 before T018 and T019 (texts); T018 before T019
- Same-file tasks are sequential: `candle_chart.dart` (T018, T029, T031), `chart_screen.dart` (T009, T019, T029),
  `stablecoin_flow_test.dart` (T020, T023, T027), `stablecoin_pane_test.dart` (T014, T015, T031)

### Parallel Opportunities

- Phase 2 tests T003–T006 together; T007 and T008 together
- Phase 3 tests T013–T014; Phase 4 tests T022–T023; Phase 5 tests T027–T028
- Polish T031 and T032

## Parallel Example: Foundation

```text
Task: "Unit tests in test/models/stablecoin_test.dart (T003)"
Task: "Unit tests in test/models/stablecoin_config_test.dart (T004)"
Task: "Repository tests in test/data/coin_metrics_repository_test.dart (T005)"
Task: "Feed tests in test/state/stablecoin_feed_test.dart (T006)"
```

## Implementation Strategy

### MVP First (User Story 1)

1. Phases 1–2: fixture, models, repository, feed, setting
2. Phase 3: the pane on a chart whose setup enables it
3. **Stop and validate** with the US1 Independent Test

### Incremental Delivery

1. US1 → the bars and legend
2. US2 → the switch, the form and the pane order (the feature is usable by people from here)
3. US3 → loading, failure, retry and the real-service integration cases
4. Polish → MVRV credit, timing, documents
