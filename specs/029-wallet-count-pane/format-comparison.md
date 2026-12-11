# Format Comparison: Holder Supply Sub-pane

- Feature: `specs/029-wallet-count-pane/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/holders-pane.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Holding-time groups at one year, from the source's bands | found (research D2, contract V1, V3) | found (flow, data) | same |
| BTC balance bands as unions of the source's bands | found (D3, V2) | missing (only "five bands") | Spec Kit names the series |
| ETH by balance has no source | found (D4: BTC only, owner's answer) | found (Open Items, two choices) | both left it to the owner |
| ETH a week late | found (D1, quickstart) | found (Open Items, asked as a question) | the legacy document asks whether it is acceptable; Spec Kit only states it |
| Request budget and storage | found (D5, L3, L4: 6 / hour, 12 / day) | found (option C, flow) | Spec Kit gives the numbers |
| Integration test of the wrapper | found (D9, one request, web) | found (one line) | same |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Source | BGeometrics without a token | the same (option C) | no | |
| Values kept | stored on the device, incremental | the same | no | both differ from 012 / 024 for the same reason |
| Display | lines on one shared axis (D6) | not decided | yes | the legacy document never chose an axis |
| Weekly candles | newest day of the week | last day of the week | no | |

Alternatives considered: Spec Kit: 2-4 per decision across D1-D9 vs Legacy: 3 options for the source and storage.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/data/bgeometrics_repository.dart`, `holder_supply_repository.dart` | yes | yes | yes; the interface gained `requestCount()` in US4, predicted by neither |
| `lib/state/holders_feed.dart` | yes | yes | yes |
| `lib/models/holder_supply.dart`, `holder_supply_config.dart` | yes | yes (classes) | yes |
| `lib/indicators/holder_supply.dart` | yes | yes ("alignment function") | yes |
| `lib/widgets/candle_chart.dart`, `indicator_sheet.dart`, `lib/screens/chart_screen.dart` | yes | yes | yes; `HoldersPane.dayNote` became the bool `intraday` |
| `lib/state/app_state.dart`, `lib/data/settings_store.dart`, `IndicatorSetup`, `ChartPane` | yes | yes | yes; five existing tests that list the whole pane order gained `holders` |
| `lib/app.dart`, `lib/main.dart`, `lib/l10n/*`, integration manifest | yes | yes | yes, plus `integration_test/src/holder_groups.dart`, `web_test.dart` and the 014 wrapper table |

Diagrams: the legacy flow diagram shows the refresh decision (memory, storage, expected day, hour, budget) as one
picture; the Spec Kit documents spread it over research D5, the feed table and contract L3-L4.

## Effort

- Spec Kit: plan, research (9 decisions, source checked with 5 real requests), data model, contract, quickstart;
  legacy: one document.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: three rounds before
  implementation, then clean (the findings were not recorded one by one). A round after implementation found eight
  issues, none critical or high: spec text left from before the plan decided storage and the axis, a stored data rule
  (the hour between tries lived in memory only, so a restart could ask again; fixed by storing the last try), an
  interface member added in code before the documents, and flow tests written after their implementation. The legacy
  document did not catch these either.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. They named every file that
  changed and the numbers the tests needed (the band unions V1-V3, the expected days, the one-hour rule, the budget of
  6 / 12, the overlap of 7 days); the contract rows L1-L4 and P1-P4 became the feed and flow tests. The legacy document
  predicted the same files and the same refresh decision, but left the display open.
- What the other format caught that this one missed: the legacy document asked the two owner questions (ETH by balance,
  ETH a week late) as open items before the plan settled them, and its single flow diagram of the refresh decision was
  the clearer picture when implementing US4. Neither predicted that the budget needs each load's request count.
- Recommendation: keep both. For features that depend on a rate-limited source, a plan should state the cost of each
  operation in requests, not only the limits.
