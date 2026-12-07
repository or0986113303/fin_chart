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
| `lib/models/stablecoin.dart` | yes | yes ("model file(s)") | |
| `lib/models/stablecoin_config.dart` | yes | yes | |
| `lib/indicators/stablecoin_flows.dart` | yes | yes | |
| `lib/state/stablecoin_feed.dart` | yes | yes | |
| `lib/data/onchain_repository.dart`, `coin_metrics_repository.dart` | yes | yes | |
| `lib/models/indicator_setup.dart`, `pane_order.dart` | yes | yes | |
| `lib/state/app_state.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `lib/widgets/candle_chart.dart` | yes | yes | |
| `lib/widgets/indicator_sheet.dart`, `lib/screens/chart_screen.dart`, `lib/app.dart` | yes | yes | |
| `test/support/fake_onchain_repository.dart` | yes | yes | |
| `integration_test/src/onchain_groups.dart` | yes | yes | |

Diagrams: the legacy flow diagram shows the `ensure()` decisions in one picture, which the Spec Kit documents spread
over D4 and F1–F5; the Spec Kit contract names keys and exact values that the legacy diagrams leave out.

## Effort

- Time or size of each format: Spec Kit about 5 documents (~450 lines); legacy ~190 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: (after `/speckit-analyze`)

## Verdict

(after implementation)
