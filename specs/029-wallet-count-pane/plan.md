# Implementation Plan: Holder Supply Sub-pane ("wallet chart", BTC, ETH)

**Branch**: `029-wallet-count-pane` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/029-wallet-count-pane/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

A new sub-pane shows the coins held per group for BTC and ETH charts: by holding time (more / less than one year) and,
for BTC, by wallet balance (five bands). The values come from BGeometrics' keyless API (`api.bitcoin-data.com`), the only
keyless source found: BTC by holding time from `hodl-waves-supply`, BTC by balance from six `coins-addr-*` series, ETH by
holding time from `eth-active-1y` × `eth-supply` (seven days late on the free plan). No keyless source has ETH by
balance, so that form is offered for BTC only (research D4, owner's answer 2026-12-09). Because the source allows 15 requests a
day per address, an app-wide `HoldersFeed` loads a series only when it is shown, stores the days on the device,
refreshes incrementally and keeps an app-side budget (6 an hour, 12 a day). The sub-pane follows MVRV Z (012) and the
stablecoin flows (024): a per-symbol `HolderSupplyConfig` with a form switch, `ChartPane.holders`, `HoldersPane`
aligned by a pure function, loading / retry in the legend (research D1-D9).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`: `holders.<coin>.<form>` (versioned JSON days),
`holdersRequests` (request times), `holdersAttempts` (last try per series); `IndicatorSetup` gains `holders`

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (every check item); integration group `holders`
(web only)

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: the sub-pane adds at most 1 ms per paint on 1 000 daily or weekly candles (SC-003)

**Constraints**: keyless public source only; 10 requests an hour and 15 a day per address at the source; four years of
history; ETH seven days late

**Scale/Scope**: one new repository and feed, two new models, one pure alignment file, a new sub-pane in
`CandleChart`, the indicator sheet, `ChartScreen`, `FinChartApp`, `AppStrings` (both languages), `SettingsStore`,
`IndicatorSetup`, `ChartPane`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `NNN-slug`; Design Delta below is complete; design confirmed by the user before implementation | pass: spec on `029-wallet-count-pane` with three owner answers; Design Delta below; confirmation pending (step 5), including research D4 |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper … is listed with the `integration_test` group that covers it; … manual checks only supplement | pass: parsing, combining, alignment, storage and the budget are pure or fake-driven; widget tests cover every contract row; wrapper `BGeometricsRepository` → integration group `holders` (web only, one request per run, with a negative control); SC-003 by a timing test |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: existing tests stay; tests that enumerate `ChartPane` or `IndicatorSetup` JSON gain the new value without changing their assertions |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package |

Re-check after Phase 1: unchanged, pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram, "Painting the chart", "Changing indicator
settings", Class Diagrams, Stored Data, Decision Log), `specs/012-mvrv-zscore/` (on-chain sub-pane, `MvrvFeed`,
support by asset, alignment), `specs/024-stablecoin-supply-flows/` (form switch, feed with a kept series, legend states),
`specs/028-pane-height-resize/` (pane heights per kind), `specs/018-more-market-sources/` (listing keys, coin of a
listing), `specs/014-*` integration manifest, the abandoned 021 LTH / STH research (memory, not in `specs/`)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `OnChainRepository` (Coin Metrics) feeds `MvrvFeed` and `StablecoinFeed`, values for the run only | a second on-chain source: `HolderSupplyRepository` / `BGeometricsRepository` feeding an app-wide `HoldersFeed` that stores days on the device and keeps a request budget | new `lib/data/holder_supply_repository.dart`, `lib/data/bgeometrics_repository.dart`, `lib/state/holders_feed.dart`; `lib/app.dart` owns the feed (optional `holders` repository, as `onChain`) |
| Flows | the chart's sub-panes from `setupFor(symbol)`; on-chain panes ensured on open, interval switch, show | the same for `holders`: `_ensureHolders()` for the chart's coin and form; the legend's retry; the form switch in the sheet | `lib/screens/chart_screen.dart`, `lib/widgets/indicator_sheet.dart` |
| Classes | `ChartPane` ends with `stablecoins`; `IndicatorSetup` without holders; `SubPane` six kinds | `ChartPane.holders`; `HolderSupplyConfig` in `IndicatorSetup`; `HoldersPane`; models `HolderForm`, `HolderCoin`, `HolderGroup`, `HolderDay`, `HolderSeries`; `holderSupplyForCandles()`, `holderAxisRange()`; `AppStrings` texts; `AppState.setHolders()` | `lib/models/holder_supply.dart`, `lib/models/holder_supply_config.dart`, `lib/models/pane_order.dart`, `lib/models/indicator_setup.dart`, `lib/indicators/holder_supply.dart`, `lib/widgets/candle_chart.dart`, `lib/state/app_state.dart`, `lib/l10n/*` |
| Stored data | `setup.<SYMBOL>` without holders; nothing stored for on-chain values | `setup.<SYMBOL>` gains `"holders"` (default off) and `holders` in `paneOrder`; new keys `holders.<coin>.<form>`, `holdersRequests` and `holdersAttempts` | older setups read the default; older builds ignore the new keys |

**Conflicts with the current design**: one deliberate difference: on-chain values were kept for the run only (012,
024); these are stored on the device because the source's daily cap would be exhausted by a few app starts
(research D5). The architecture's on-chain flow gains this variant.

**`specs/architecture.md` update required**: yes: components (repository, feed), the flow "Changing indicator
settings" and a short flow for loading holders, classes, Stored Data (three keys), a Decision Log entry; `CLAUDE.md`
(layout, conventions for on-chain sub-panes, Market Data: BGeometrics), `README.md`.

## Project Structure

### Documentation (this feature)

```text
specs/029-wallet-count-pane/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/holders-pane.md
├── checklists/requirements.md
├── tasks.md             # /speckit-tasks
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── app.dart                         # owns HoldersFeed (optional repository, default BGeometricsRepository from main)
├── main.dart                        # BGeometricsRepository()
├── models/
│   ├── holder_supply.dart           # new: HolderForm, HolderCoin, HolderGroup, HolderDay, HolderSeries
│   ├── holder_supply_config.dart    # new
│   ├── indicator_setup.dart         # + holders
│   └── pane_order.dart              # + ChartPane.holders
├── indicators/holder_supply.dart    # new: holderSupplyForCandles(), holderAxisRange()
├── data/
│   ├── holder_supply_repository.dart  # new interface
│   ├── bgeometrics_repository.dart    # new: requests and pure parsers
│   └── settings_store.dart            # + holders.<coin>.<form>, holdersRequests, holdersAttempts
├── state/
│   ├── holders_feed.dart            # new
│   └── app_state.dart               # + setHolders()
├── l10n/app_strings*.dart           # + pane name, group labels, form names, notes, source, statuses
├── screens/chart_screen.dart        # + _ensureHolders(), HoldersPane in _subPane()
└── widgets/
    ├── candle_chart.dart            # + HoldersPane, _paintHolders(), legend, range and axis branches
    └── indicator_sheet.dart         # + holders-switch, form buttons

integration_test/src/                # + holders group (web), manifest entry

test/
├── data/bgeometrics_repository_test.dart + fixtures/bgeometrics_*.json
├── models/holder_supply_test.dart, holder_supply_config_test.dart
├── indicators/holder_supply_test.dart
├── state/holders_feed_test.dart
├── support/fake_holder_supply_repository.dart
└── widget/holders_pane_test.dart, holders_flow_test.dart, holders_perf_test.dart
```

**Structure Decision**: the 012 / 024 pattern for an on-chain sub-pane, with a repository and feed of its own because
the source, limits and storage differ from Coin Metrics.

## Test Plan

| Requirement / criterion | Contract | Test |
| --- | --- | --- |
| FR-002, SC-001 | V1, V3 | `bgeometrics_repository_test` (`parseHodlWaves()` and `combineEthHoldingTime()` on recorded answers: every recorded day equals the formula on the raw values) |
| FR-003 | V2, P3 | `bgeometrics_repository_test` (`combineBalanceBands()`), `holder_supply_test` (`supports()`), `holders_flow_test` (form buttons, ETH amount disabled) |
| FR-004 | A1-A3 | `indicators/holder_supply_test` (every interval, weekly newest day, gaps, local-time candles) |
| FR-005 | A4, V4, L5 | `holders_pane_test` (legend with and without the crosshair, daily note, source credit, both languages) |
| FR-001, FR-006, FR-007, SC-002, SC-004 | P1, P2, P4 | `holders_flow_test` (two taps, every market, other coins disabled, order, reset / default, heights), `holder_supply_config_test`, existing `IndicatorSetup` / `pane_order` tests gain the value |
| FR-008 | L1, L2 | `holders_pane_test`, `holders_flow_test` (loading with candles shown, failure and retry, a kept series on failure) |
| FR-009, SC-005 | L3, L4 | `holders_feed_test` (lazy, stored first, refresh rule for BTC and ETH, `startday`, shared loads, budget per hour and day across restarts, the last try per series across restarts (`holdersAttempts`), 429), `holders_flow_test` (several charts, one request per series) |
| FR-010 | — | `app_strings_test` (new texts in both languages) |
| FR-011, SC-003 | — | `holders_perf_test` |
| wrapper | — | integration group `holders` (web): one real request plus a negative control |

## Complexity Tracking

No violations.
