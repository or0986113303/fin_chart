# Implementation Plan: Daily Stablecoin Issuance and Redemption

**Branch**: `024-stablecoin-supply-flows` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/024-stablecoin-supply-flows/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

A new chart sub-pane "Stablecoin issuance / redemption" per symbol, like MVRV Z (012), showing for every UTC day the
USDT and USDC coins created and destroyed, as stacked bars in two colours; a second form shows the net change.

- **Source** (D1, D2): the Coin Metrics Community API, already used for MVRV, gives `IssTotNtv` (coins created per
  day, never negative) and `SplyCur` (supply) for the multi-chain totals `usdt` and `usdc`, from 2014 and 2018, in one
  request of about 1 MB; redemption = `max(0, issued − supply change)`, net = issued − redeemed. Probed with the
  owner's approval; DefiLlama (net only) is the fallback.
- **Data** (D3): `OnChainRepository.fetchStablecoinDays()` in `CoinMetricsRepository` with pure `parseStablecoinDays()`
  and `stablecoinFlows()`.
- **State** (D4): an app-wide `StablecoinFeed` (one series for the app, hourly refetch while yesterday is missing, retry),
  owned by `FinChartApp` next to `MvrvFeed`.
- **Chart and sheet** (D5–D8): pure `stablecoinForCandles()` (day per candle, weekly sums), `StablecoinPane` with stacked
  bars, a zero line, the short volume axis, and a legend with the day, both coins' amounts, retry and the "Coin Metrics"
  credit; `StablecoinConfig { enabled, form }` in `IndicatorSetup`; `ChartPane.stablecoins`; a switch and a form choice
  in the indicator sheet.
- **MVRV Z credit** (FR-008a, owner's request): the MVRV Z legend gains the same `Coin Metrics` credit.
- **Spec refinements**: issuance means coins minted on chain (Tether mints into its treasury first) and moves between
  chains count both ways (Assumptions and Edge Cases, from D1).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`,
`flutter_local_notifications`, `characters`, `flutter_svg`; no new package (D11)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; no new key: `setup.<SYMBOL>` / `defaultSetup`
gain `stablecoins` and the pane `stablecoins` (D6); flows are kept in memory only (D4)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh`; the real service through the `onchain`
integration group on the emulator and in headless Chrome (D10)

**Target Platform**: Android and Web (the source sends `access-control-allow-origin: *`, D1)

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: candles never wait for the flows (SC-004); flows computed once per load (about 7 500 rows); the
sub-pane adds at most 1 ms per paint on 1 000 candles (SC-003)

**Constraints**: public data without a key (FR-008); Coin Metrics Community limit 6 000 requests per 20 s, of which this
feature uses one per run plus at most one per hour while yesterday is missing

**Scale/Scope**: 1 new sub-pane, 1 sheet switch with a form choice; 4 new files in `lib/` (`models/stablecoin.dart`,
`models/stablecoin_config.dart`, `indicators/stablecoin_flows.dart`, `state/stablecoin_feed.dart`); 12 changed files
(`onchain_repository.dart`, `coin_metrics_repository.dart`, `indicator_setup.dart`, `pane_order.dart`, `app_state.dart`,
`app_strings*.dart` ×3, `candle_chart.dart`, `chart_screen.dart`, `indicator_sheet.dart`, `app.dart`); the existing
`formatVolume()`, `formatSignedVolume()` and `formatUtcDate()` cover the texts

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `024-stablecoin-supply-flows`; Design Delta below is complete; design confirmed by the user before implementation | pass (scope answered by the owner on 2026-12-07; the data-source probe approved; design summary confirmed by the owner on 2026-12-07 with "go ahead then /speckit-tasks", adding the MVRV Z credit FR-008a) |
| II. Testability First | Every requirement, scenario and success criterion has a planned automated test; logic is testable without UI or network; every thin wrapper is listed with its integration group | pass: parsing, flows, alignment, axis range and config JSON are pure; the feed has an injectable clock and runs on `FakeOnChainRepository`; widgets and painter tested with fakes and `TestRecordingCanvas`; SC-001 on a recorded fixture, SC-003 / SC-004 automated (D9). Wrappers: no new wrapper; `CoinMetricsRepository HTTP` → group `onchain`, which gains stablecoin cases and a negative control (D10) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: new tests only; `FakeOnChainRepository` gains a method; sheet tests that look for later switches may need to scroll (existing helpers), no assertion changes |
| IV. Minimal Dependencies | Each new package has a stated reason | N/A: no new package (D11) |

Post-design re-check (after Phase 1): unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (Component Diagram, "Opening a chart and loading candles", "Changing
indicator settings", "Resetting a chart and making a setup the default", "Painting the chart", Class Diagrams, Stored
Data, Decision Log), `specs/012-mvrv-zscore/` (on-chain repository, `MvrvFeed`, `MvrvPane`, daily alignment),
`specs/007-per-symbol-settings/` (per-symbol `IndicatorSetup`), `specs/014-integration-tests/` (wrapper groups),
`specs/018-more-market-sources/` (every market offers the indicators), `specs/023-moon-phase-marks/` (the app-wide
alternative, rejected here)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `OnChainRepository` / `CoinMetricsRepository` for MVRV; app-wide `MvrvFeed` owned by `FinChartApp`; sub-panes volume, Delta/CVD, RSI, MACD, MVRV Z | the same repository also serves stablecoin days; a second app-wide feed `StablecoinFeed` from the same repository, passed to `ChartScreen`; a sixth sub-pane `StablecoinPane` | new `lib/state/stablecoin_feed.dart`; `lib/data/onchain_repository.dart`, `lib/data/coin_metrics_repository.dart`, `lib/app.dart` changed; `lib/main.dart` unchanged (`onChain` already given) |
| Flows | "Opening a chart": MVRV on → `MvrvFeed.ensure(asset)` without waiting; "Changing indicator settings": sheet → `AppState` mutator → rebuild | with the stablecoin pane on, opening a chart, switching the interval, `onShow` and turning the switch on call `StablecoinFeed.ensure()` without waiting; the pane fills when the feed notifies; sheet → `setStablecoins()`; retry from the legend | `ChartScreen` (`_ensureStablecoins()`, `_subPane()`, `_buildChart()` listens to the feed); `IndicatorSheet` (switch, form choice) |
| Classes | `IndicatorSetup` with `mvrv`; `ChartPane` ends with `mvrv`; `SubPane` ← … `MvrvPane`; `OnChainRepository` with two methods | `IndicatorSetup.stablecoins` (`StablecoinConfig`, `StablecoinForm`); `ChartPane.stablecoins`; `SubPane` ← `StablecoinPane` (`StablecoinPaneStatus`, `StablecoinDayNote`); `OnChainRepository.fetchStablecoinDays()`; new `Stablecoin`, `StablecoinSupplyRow`, `StablecoinFlow`, `StablecoinSeries`, `StablecoinFeed`, `StablecoinState`; functions `parseStablecoinDays()`, `stablecoinFlows()`, `stablecoinForCandles()`, `stablecoinLatest()`, `stablecoinAxisRange()`; `AppState.setStablecoins()`; `FinChartApp` owns the feed | new `lib/models/stablecoin.dart`, `lib/models/stablecoin_config.dart`, `lib/indicators/stablecoin_flows.dart`; painter branches `_range()`, `_drawAxisLabels()`, the paint switch, `_SubPaneLegend`, the legend tap pass-through; `AppStrings` (10 members, `paneName()` branch, the concrete `onChainSource` also used by the MVRV Z legend); `FakeOnChainRepository` gains the method |
| Stored data | `setup.<SYMBOL>` / `defaultSetup` `"v": 1` with eight configs and `paneOrder` | same keys and version; `"stablecoins": {"enabled", "form"}` and `"stablecoins"` in `paneOrder`; nothing on-chain stored | `IndicatorSetup` JSON; older setups read with the default; a downgrade treats a setup naming the new pane as unreadable (the accepted cost of 012) |

**Conflicts with the current design**: none. The sub-pane is fed from outside the candles like `MvrvPane`, and its
data is the same for every symbol, yet its switch stays per symbol (owner's model for sub-panes, D6); the moon phase
pattern (023, app-wide) is for overlays without a pane. Recorded in the Decision Log.

**`specs/architecture.md` update required**: yes — Component Diagram (`StablecoinFeed`), "Opening a chart" (the
non-blocking `ensure()`), "Changing indicator settings" (switch and form), "Painting the chart" (`StablecoinPane`), Class
Diagrams (`IndicatorSetup`, `ChartPane`, `SubPane`, `OnChainRepository`, the new classes), Stored Data (`stablecoins` in
setups), Decision Log; `CLAUDE.md` Architecture, Market Data (the stablecoin request) and Roadmap; `README.md` feature
list.

## Project Structure

### Documentation (this feature)

```text
specs/024-stablecoin-supply-flows/
├── spec.md
├── plan.md              # This file
├── research.md          # Phase 0 (D1-D11)
├── data-model.md        # Phase 1
├── quickstart.md        # Phase 1
├── contracts/
│   └── stablecoin-pane.md
├── checklists/
│   └── requirements.md
├── tasks.md             # Phase 2 (/speckit-tasks)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── app.dart                        # changed: owns StablecoinFeed, passes it to ChartScreen
├── models/
│   ├── stablecoin.dart             # new: Stablecoin, StablecoinSupplyRow, StablecoinFlow, StablecoinSeries
│   ├── stablecoin_config.dart      # new: StablecoinForm, StablecoinConfig
│   ├── indicator_setup.dart        # changed: stablecoins
│   └── pane_order.dart             # changed: ChartPane.stablecoins
├── indicators/
│   └── stablecoin_flows.dart       # new: stablecoinFlows(), stablecoinForCandles(), stablecoinLatest(), stablecoinAxisRange()
├── data/
│   ├── onchain_repository.dart     # changed: fetchStablecoinDays()
│   └── coin_metrics_repository.dart # changed: fetchStablecoinDays(), parseStablecoinDays()
├── state/
│   ├── app_state.dart              # changed: setStablecoins()
│   └── stablecoin_feed.dart        # new: StablecoinFeed, StablecoinState
├── l10n/app_strings*.dart          # changed: 10 members, paneName(stablecoins)
├── screens/chart_screen.dart       # changed: StablecoinPane in _subPane(), ensure() calls
└── widgets/
    ├── candle_chart.dart           # changed: StablecoinPane, painter and legend branches
    └── indicator_sheet.dart        # changed: stablecoin-switch, form choice

test/
├── models/stablecoin_test.dart, stablecoin_config_test.dart (+ indicator_setup / pane_order additions)
├── indicators/stablecoin_flows_test.dart
├── data/coin_metrics_repository_test.dart (additions) + fixtures/coin_metrics_stablecoins.json
├── state/stablecoin_feed_test.dart; app_state_test.dart (additions)
├── support/fake_onchain_repository.dart (fetchStablecoinDays, gate, error, request log)
└── widget/stablecoin_pane_test.dart, stablecoin_flow_test.dart, stablecoin_perf_test.dart
integration_test/src/onchain_groups.dart   # changed: stablecoin history and negative control
```

**Structure Decision**: single Flutter project as before; the data follows 012's repository and app-wide feed pattern,
the setting the per-symbol sub-pane pattern.

## Complexity Tracking

No violations.
