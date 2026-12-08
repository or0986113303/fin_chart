# Format Comparison: Daily Stablecoin Issuance and Redemption

- Feature: `specs/024-stablecoin-supply-flows/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/stablecoin-pane.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Issued and redeemed per UTC day, two coins in two colours (FR-001) | found, colours fixed (D7, P4) | found, colours open | |
| Two forms, switchable and kept (FR-001a) | found (P2) | found | |
| Per symbol, pane order, reset / make default (FR-002) | found (D6, P6, P7) | found | |
| Day per candle, weekly sums (FR-003) | found (D5, A1, A2) | found (flow) | |
| Legend: crosshair day or latest (FR-004) | found, "latest common day" rule (D5, A3) | found, no rule for coins with different newest days | Spec Kit closes the case of one coin a day ahead |
| Never wait, loading / retry (FR-005) | found (F, L3, L4) | found (flow) | |
| One load per run, hourly while yesterday missing (FR-006) | found (F1–F3) | found (flow) | |
| Missing day ≠ zero (FR-007) | found (S2, A1) | found (tests) | |
| Keyless source and credit (FR-008, FR-008a) | found (D1, D8, L5, L5a) | found | |
| Both languages (FR-009) | found (D8, L6) | found | |
| 1 ms paint budget (FR-010, SC-003) | found, daily and weekly (M1) | found, interval not stated | |
| Redemption formula and its clamp | found (D2, S3) | found without the clamp ("rounding below zero" only in tests) | |
| Chain moves counted both ways (edge case) | found (spec, D1) | not stated | |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Data source | Coin Metrics `IssTotNtv` + `SplyCur` of `usdt`, `usdc` | same | no | both rest on the probe |
| Repository | `OnChainRepository.fetchStablecoinDays()` | same (Option A) | no | |
| Storage of days | memory only | memory only (Option B rejected) | no | legacy weighed on-device storage explicitly |
| Feed | new `StablecoinFeed` | same (Option C rejected) | no | |
| Bar layout | stacked, fixed (D7) | open item, leaning stacked | slightly | Spec Kit decides before tasks |
| Source credit text | `AppStrings.onChainSource` shared by both legends | not stated | yes | Spec Kit avoids a literal in widgets |
| Legend latest day | latest day both coins have | latest published day | yes | |

Alternatives considered: Spec Kit: 2–3 per decision in `research.md` (D1–D7) vs Legacy: 3 options for the overall
structure.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/stablecoin.dart` | yes | yes ("model file(s)") | yes (new: coins, rows, flows, `stablecoinFlows()`) |
| `lib/models/stablecoin_config.dart` | yes | yes | yes (new) |
| `lib/indicators/stablecoin_flows.dart` | yes | yes | yes (new: alignment, latest common day, bars, axis range) |
| `lib/state/stablecoin_feed.dart` | yes | yes | yes (new) |
| `lib/data/onchain_repository.dart`, `coin_metrics_repository.dart` | yes | yes | yes (paging and the history request shared with MVRV through `_pages()` / `_history()`) |
| `lib/models/indicator_setup.dart`, `pane_order.dart` | yes | yes | yes |
| `lib/state/app_state.dart` | yes | yes | yes (`setStablecoins()`) |
| `lib/l10n/app_strings*.dart` | yes | yes | yes (ten members, `paneName()` branch, the concrete `onChainSource`) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes: `StablecoinPane`, range, axis labels, `_paintStablecoins()`, legend with taps, MVRV credit |
| `lib/widgets/indicator_sheet.dart`, `lib/screens/chart_screen.dart`, `lib/app.dart` | yes | yes | yes |
| `test/support/fake_onchain_repository.dart` | yes | yes | yes (`stablecoinSeriesOf()`, gate, error, request count) |
| `integration_test/src/onchain_groups.dart` | yes | yes | yes (history plausibility, negative control) |
| `test/data/fixtures/coin_metrics_stablecoins.json` and tests `stablecoin_test`, `stablecoin_config_test`, `stablecoin_flows_test`, `stablecoin_feed_test`, `stablecoin_pane_test`, `stablecoin_flow_test`, `stablecoin_perf_test` (new); `coin_metrics_repository_test`, `indicator_setup_test`, `pane_order_test`, `app_state_test` | yes, each named | partly (kinds of tests, no files) | yes, as Spec Kit named them |
| `test/data/settings_store_test.dart`, `test/widget/app_flow_test.dart` | no (covered only as "pane order tests") | no | yes: one line each, a full pane order list gains `stablecoins` |
| `specs/architecture.md`, `CLAUDE.md`, `README.md`, `specs/README.md` | yes | no | yes |

19 code and test files changed and 12 added; the only files the Spec Kit documents did not name are the two one-line
pane order lists above. `lib/main.dart` stayed unchanged, as the plan predicted.

Diagrams: the legacy flow diagram shows the `ensure()` decisions in one picture, which the Spec Kit documents spread
over D4 and F1–F5; the Spec Kit contract names keys and exact values that the legacy diagrams leave out.

## Effort

- Time or size of each format: Spec Kit about 5 documents (~450 lines); legacy ~190 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch (round 1 of 2026-12-07: 1 critical,
  2 high, 2 medium, 4 low, coverage 100 %, all fixed in the documents; round 2: every earlier item resolved and one new
  low, T3, an example legend in research D8 starting with `Stablecoins` instead of `<stablecoinTitle>`, fixed during
  implementation):
  - C1 (critical: three acceptance scenarios without a test: bars kept on their day through pans, zooms and live candles;
    the chart unchanged when off; legend colours equal to the bars): the legacy test plan missed all three.
  - F1, F2 (high: tasks citing `StablecoinPane` / `StablecoinFeed` without their constrained fields), D1, U2 (low:
    duplicated text member, unnamed test file): Spec Kit format issues; not applicable to the legacy document.
  - T1, T2, T3 (low, terminology: the form named `flows` though it also covers the net, renamed `issuedRedeemed`; the
    spec's entity names against the data model's classes; the example legend title): the legacy document used the
    spec's words throughout, so it neither had nor caught them.
  - I1 (medium: the spec's "latest published day" against the research's "latest day both coins have"): the legacy
    document had the spec's wording and no rule for coins with different newest days, so it shared the gap.
  - U1 (medium: no test that a published zero day reads `+0 / -0` in the legend): the legacy test plan named "missing
    day ≠ zero" only for the parser, not for the legend.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents. The implementation followed the
  data model and the contract rules (S1–S4, F1–F5, A1–A3, P1–P8, L1–L6, M1) with the test files the tasks named; the
  scope table above has no file the plan missed apart from two one-line pane order lists. The two choices the legacy
  design left open (bar layout, colours) were fixed by research D7 before tasks and held; the legend rule of D5 (latest
  common day) and the clamp of D2 were needed by the real data (one coin a day ahead; one day of rounding noise) and are
  missing from the legacy design. The first timing run met M1 with little margin (about 0.84–0.9 ms of 1 ms when run
  alone), a risk neither format foresaw: the axis range was computed three times per paint, each time building the
  stacked segments of every visible candle. Summing the stacked extremes directly brought it to about 0.48–0.55 ms; the
  rest is mostly the bars (up to four rectangles per candle, four times the volume pane; an empty pane adds about
  0.12 ms).
- What the other format caught that this one missed: nothing the implementation needed. The legacy flow diagram of
  `ensure()` is the clearer single picture of the reload rules and matches what `architecture.md` now shows; its explicit
  weighing of on-device storage (option B) is the clearest record of why nothing is stored.
- Recommendation: keep both. As in 022 and 023, the Spec Kit contract with named test files predicted the scope almost
  exactly; the legacy document stays useful as the independent check, and this time it shared two of the gaps
  `/speckit-analyze` found (I1, C1), which shows the analysis step rather than the second format catching them.
