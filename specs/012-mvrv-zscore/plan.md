# Implementation Plan: MVRV Z-Score Sub-Pane

**Branch**: `012-mvrv-zscore` | **Date**: 2026-11-26 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/012-mvrv-zscore/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

A new chart sub-pane "MVRV Z" per symbol, like RSI and MACD, for every symbol whose base asset has daily on-chain MVRV
data. The values come from a second, key-free data source (Coin Metrics Community API, D1): daily market value and the
MVRV ratio, from which the realized value follows; the Z-Score is computed in the app with the standard deviation of the
market value over every day up to each day (D2).

- **Model and indicator** (D2, D6, D8): `MvrvDay`, `baseAssetOf()`, pure `mvrvZScore()` (Welford) and
  `mvrvForCandles()` (UTC day per candle, last published day per week); `MvrvConfig` in `IndicatorSetup`;
  `ChartPane.mvrv` appended.
- **Data** (D1, D5): a new `OnChainRepository` interface with `CoinMetricsRepository` (catalog of supported assets,
  whole history per asset in one request); errors as `MarketDataException`.
- **State** (D3, D4): an app-wide `MvrvFeed` owned by `FinChartApp`: catalog once per run, one series per asset shared
  by all charts, refetched hourly only while yesterday's value is missing, retry.
- **Chart and sheet** (D7): `MvrvPane` (zero line, lower zone for every asset, upper zone at 7 for BTC only, legend with
  two decimals, retry in the legend); "MVRV Z" switch in the indicator sheet, disabled with a reason for unsupported
  assets.
- **Spec refinement**: FR-007 now states the hourly refetch while the previous day is missing (D4).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`, `web_socket`,
`flutter_local_notifications`, `characters`; no new package (D9)

**Storage**: `SharedPreferences` through `lib/data/settings_store.dart`; no new key: `setup.<SYMBOL>` / `defaultSetup`
gain `mvrv` and the pane `mvrv` (D8); on-chain values are kept in memory only (D4)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check); real data by
hand (quickstart)

**Target Platform**: Android and Web (the source sends `access-control-allow-origin: *`, D1)

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: candles never wait for on-chain values (SC-003); the Z-Score is computed once per load
(about 6 000 days); the sub-pane adds at most 2 ms per paint on 1 000 candles (SC-004)

**Constraints**: public data without a key: Binance for candles and prices, Coin Metrics Community API for on-chain
values (about 0.8 MB per asset per load, limit 6 000 requests per 20 s)

**Scale/Scope**: 1 new sub-pane, 1 sheet switch, 6 new files in `lib/` (model ×2, indicator, repository ×2, feed), 11
changed files (`indicator_setup.dart`, `pane_order.dart`, `app_state.dart`, `app_strings*.dart` ×3,
`candle_chart.dart`, `chart_screen.dart`, `indicator_sheet.dart`, `app.dart`, `main.dart`)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `012-mvrv-zscore`; Design Delta below is complete; design confirmed by the user before implementation | pass (scope questions and the zones answered by the owner on 2026-11-26; design summary confirmed by the owner on 2026-11-26 together with the `/speckit-analyze` remediation, "ok, keep going") |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: Z-Score, alignment, base asset and parsers are pure; the repository is behind an interface with a fake; `MvrvFeed` has an injectable clock (D10) |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: new tests only; the new sheet switch may need existing sheet tests to scroll (helpers exist), not assertion changes |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A: no new package (D9) |

Post-design re-check (after Phase 1): unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (component diagram, "Opening a chart and loading candles", "Changing
indicator settings", "Painting the chart", class diagrams, Stored Data, Decision Log), `specs/007-per-symbol-settings/`
(per-symbol `IndicatorSetup`, reset and default), `specs/005-live-updates/` (feeds, pause on hide),
`specs/008-watchlist-sort-groups/` (UTC day handling of day opens)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | one data source (`MarketRepository` / `BinanceRepository`); feeds per screen (`CandleFeed`, `PriceFeed`) and the app-wide `AlertMonitor`; sub-panes volume, Delta/CVD, RSI, MACD | a second data source (`OnChainRepository` / `CoinMetricsRepository`) and an app-wide `MvrvFeed`, both owned by `FinChartApp` and passed down; a fifth sub-pane `MvrvPane` | new `lib/data/onchain_repository.dart`, `lib/data/coin_metrics_repository.dart`, `lib/state/mvrv_feed.dart`; `lib/app.dart`, `lib/main.dart` changed |
| Flows | "Opening a chart": stream + fetch candles, indicators computed from closes; "Changing indicator settings": sheet → `AppState` mutator → rebuild | opening a chart with MVRV Z on also calls `MvrvFeed.ensure(asset)` without waiting; the sub-pane fills when the feed notifies; sheet → `setMvrv()`; the sheet asks `ensureCatalog()` to decide support; retry from the sub-pane legend | `ChartScreen._subPane()`, `_buildChart()` listen to `MvrvFeed`; `IndicatorSheet` switch |
| Classes | `IndicatorSetup` (moving averages, Bollinger, volume, Delta, CVD, RSI, MACD, pane order); `ChartPane { price, volume, delta, rsi, macd }`; `SubPane` ← `VolumePane`, `DeltaPane`, `RsiPane`, `MacdPane` | `IndicatorSetup.mvrv` (`MvrvConfig`); `ChartPane.mvrv`; `SubPane` ← `MvrvPane`; new `MvrvDay`, `OnChainRepository`, `CoinMetricsRepository`, `MvrvFeed`, `MvrvSupport`, `MvrvState`; functions `mvrvZScore()`, `mvrvForCandles()`, `mvrvAxisRange()`, `baseAssetOf()`, `parseMvrvAssets()`, `parseMvrvDays()`; `AppState.setMvrv()`; `FinChartApp.onChain` | new `lib/models/mvrv_day.dart`, `lib/models/mvrv_config.dart`, `lib/indicators/mvrv.dart`; painter branches `_range()`, `_drawAxisLabels()`, paint switch, `_SubPaneLegend`; `AppStrings` (3 members, `paneName()` branch) |
| Stored data | `setup.<SYMBOL>` / `defaultSetup` `"v": 1` with the seven configs and `paneOrder` | same keys and version; `mvrv: {enabled}` and `"mvrv"` in `paneOrder`; nothing on-chain stored | `IndicatorSetup` JSON; older setups read with the default; a downgrade to an older build does not know the pane name `mvrv` and treats such a setup as unreadable (falls back to the default), the same accepted cost as earlier sub-pane additions |

**Conflicts with the current design**: none. The principle "screens never call HTTP directly; always through
`MarketRepository`" is extended to "through a repository interface" (`OnChainRepository` for on-chain values), recorded
in the Decision Log.

**`specs/architecture.md` update required**: yes — component diagram (on-chain repository, `MvrvFeed`), "Opening a
chart" (the non-blocking `ensure()`), "Painting the chart" (`MvrvPane`), class diagrams (`IndicatorSetup`, `ChartPane`,
`SubPane`, the new classes), Stored Data (`mvrv` in setups), Market Data section of `CLAUDE.md` (the second service),
Decision Log.

## Project Structure

### Documentation (this feature)

```text
specs/012-mvrv-zscore/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/           # Phase 1 output (/speckit-plan command)
│   └── mvrv-pane.md
├── checklists/
│   └── requirements.md
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
├── main.dart                       # changed: passes CoinMetricsRepository()
├── app.dart                        # changed: onChain, owns MvrvFeed, passes it to ChartScreen
├── models/
│   ├── mvrv_day.dart               # new: MvrvDay, baseAssetOf(), mvrvQuoteSuffixes
│   ├── mvrv_config.dart            # new: MvrvConfig
│   ├── indicator_setup.dart        # changed: mvrv
│   └── pane_order.dart             # changed: ChartPane.mvrv
├── indicators/
│   └── mvrv.dart                   # new: mvrvZScore(), mvrvForCandles()
├── data/
│   ├── onchain_repository.dart     # new: OnChainRepository
│   └── coin_metrics_repository.dart # new: CoinMetricsRepository, parseMvrvAssets(), parseMvrvDays()
├── state/
│   ├── app_state.dart              # changed: setMvrv()
│   └── mvrv_feed.dart              # new: MvrvFeed, MvrvSupport, MvrvState
├── l10n/app_strings*.dart          # changed: 3 members, paneName(mvrv)
├── screens/chart_screen.dart       # changed: MvrvPane in _subPane(), ensure() calls
└── widgets/
    ├── candle_chart.dart           # changed: MvrvPane, painter and legend branches
    └── indicator_sheet.dart        # changed: mvrv-switch

test/
├── indicators/mvrv_test.dart                 # new
├── models/mvrv_day_test.dart, mvrv_config_test.dart (or indicator_setup_test.dart additions)
├── data/coin_metrics_repository_test.dart    # new (MockClient, fixtures)
├── state/mvrv_feed_test.dart                 # new; app_state_test.dart additions
├── support/fake_onchain_repository.dart      # new
└── widget/app_flow_test.dart, candle_chart_paint_test.dart  # additions
```

**Structure Decision**: single Flutter project as before; the second data source follows the repository pattern of
`lib/data/`, the feed the app-wide pattern of `AlertMonitor`.

## Complexity Tracking

No violations.
