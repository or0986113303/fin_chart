# Format Comparison: MVRV Z-Score Sub-Pane

- Feature: `specs/012-mvrv-zscore/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/mvrv-pane.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.
> In this feature `tasks.md` was generated (owner's request) before the legacy document; the legacy document was still
> written from the spec without reading `plan.md` while writing it.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| Per-symbol switch, pane order, reset and default (FR-001, FR-002) | found | found | same |
| Z formula with the expanding window (FR-003) | found, measured (D2 table) | found | Spec Kit shows why the all-history window is wrong with data |
| Candle alignment by UTC day, weekly last day (FR-004) | found (D6) | found | same |
| Zones: 0 for all, 7 for BTC only (FR-005) | found | found | same |
| Unsupported assets: disabled switch, no request (FR-006) | found (catalog, D3) | found (flow diagram) | same |
| Late publication of the previous day (FR-007) | found: hourly refetch while yesterday is missing, spec reworded | found: stale while yesterday is missing, checked on the next open / switch | different trigger frequency |
| Failure with retry, candles never wait (FR-008, SC-003) | found | found | same |
| Values differ from other sites (data source) | found (D2, told to the owner) | missing | legacy names the difference only as a con of option A |
| SC-002 reference computation | found (fixture test T022) | missing | legacy test plan has hand-computed days only |
| SC-004 paint cost | found | found | same |
| CORS for the web build | found (measured) | missing | would surface only on the web |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Data source | Coin Metrics Community API, Z in the app (D1, D2) | same (option A) | no | |
| Interface | `OnChainRepository` / `CoinMetricsRepository` (D5) | `OnChainSource` / `CoinMetricsSource` | naming | same split; legacy rejects extending `MarketRepository` for the same reason |
| App-wide state | `MvrvFeed` (`ChangeNotifier`) with support, state, catalog (D4) | `MvrvCache` | naming | same role |
| Refetch while yesterday is missing | at most hourly, on ensure / resume / retry | on the next chart open or interval switch (open item: timer?) | partly | Spec Kit bounds requests explicitly |
| Base asset | suffix list matched against the catalog (D3) | open item (strip suffixes or ask the exchange) | yes | legacy leaves it open |
| Catalog failure | support "unknown", switch enabled | "unknown" path in the flow | no | |
| Mutator | `setMvrv(symbol, MvrvConfig)` (as `setDelta`) | "a mutator for the switch" | — | legacy does not name it |
| Persistence of values | memory only | memory only (option B rejected) | no | |

Alternatives considered: Spec Kit: 2–3 per decision in research.md (D1–D8) vs Legacy: 2 options for three decisions.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/mvrv_day.dart` (`MvrvDay`, `baseAssetOf`) | yes | no (base asset open) | yes |
| `lib/models/mvrv_config.dart` | yes | yes | yes |
| `lib/models/indicator_setup.dart` | yes | yes | yes |
| `lib/models/pane_order.dart` | yes | yes | yes |
| `lib/indicators/mvrv.dart` | yes | yes | yes (also `mvrvLatest()`, FR-011) |
| `lib/data/onchain_repository.dart` / `coin_metrics_repository.dart` | yes | yes (other names) | yes |
| `lib/state/mvrv_feed.dart` | yes | yes (`mvrv_cache.dart`) | yes |
| `lib/state/app_state.dart` | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes (5 members: `paneMvrv`, `mvrvLoading`, `mvrvUnavailable`, `mvrvUnsupported`, `mvrvLatest()`) |
| `lib/widgets/candle_chart.dart` | yes | yes | yes |
| `lib/widgets/indicator_sheet.dart` | yes | yes | yes |
| `lib/screens/chart_screen.dart` | yes | yes | yes |
| `lib/app.dart`, `lib/main.dart` | yes | yes | yes |
| `lib/util/format.dart` (`formatUtcDate()`) | no | no | yes (FR-011, added after the owner's report) |

Tests: new `test/data/coin_metrics_repository_test.dart`, `test/models/mvrv_day_test.dart`,
`test/state/mvrv_feed_test.dart`, `test/support/fake_onchain_repository.dart`, `test/indicators/mvrv_test.dart` with
the recorded fixture `test/indicators/fixtures/btc_mvrv_2010_2011.json`; extended `indicator_setup_test`,
`pane_order_test`, `app_state_test`, `settings_store_test`, `format_test`, `app_flow_test` (16 MVRV flows),
`candle_chart_paint_test`. 31 files under `lib/` and `test/`, +2 330 / −14 lines; 829 tests (697 before 011, 751 after
it).

Measurements: SC-004, 1 000 candles: 240 µs per paint without the sub-pane, 241 µs with it (+1 µs, limit 2 ms).

Diagrams: the legacy flow diagram puts support, freshness, loading and failure in one picture, which the Spec Kit
documents spread over research D3/D4 and the contract table; the legacy component diagram shows the new objects in
their layers at a glance. The Spec Kit documents carry the measured facts (sizes, CORS, rate limit, sample values) that
the legacy document does not.

## Effort

- Time or size of each format: Spec Kit about 715 lines over six documents (spec 180, research 176, data model 112,
  contract 51, quickstart 43, plan 153) plus tasks (305); legacy about 190 lines.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 (2026-11-26): 0 CRITICAL,
  2 HIGH, 4 MEDIUM, 6 LOW, all fixed. E1/E2 (constrained fields of `MvrvDay` and `MvrvConfig` cited only by test tasks)
  are a Spec Kit task format matter with no legacy counterpart. F1 (the fake and the tests needed `MvrvDay` and the
  repository interface before they existed, which the post-edit hook would block): neither format ordered it. B1 (catalog
  retry rule worded two ways): legacy leaves the retry of a failed catalog open altogether. E3 (SC-005 live updates
  during a failure) and E4 (axis range rules untested, now the pure `mvrvAxisRange()`): the legacy test plan misses both
  too. C1–C4, F2, F3: wording, counts and markers.

- Implementation: tasks.md grew from 48 to 50 tasks (T033a, T035a for FR-011, from the owner's report on 15m after
  Phase 3). Analyzer errors right after an edit (010 SC-001): all expected (tests before their code) except three uses
  sent before their definition in a later message (`_afterDay`, the `MvrvFeed` import, the local `mvrvUnsupported`),
  each fixed by the next edit; the same-message guard was never triggered. One new flow test failed first on an
  invalid lifecycle transition (`hidden` → `resumed`) and was fixed in the test itself.

## Verdict

- Which document predicted the implementation better, and why: Spec Kit. It predicted every changed file but one
  (`lib/util/format.dart`, from a requirement added after Phase 3) and named the functions, keys and texts that were
  built; the legacy document missed `mvrv_day.dart` (base asset left open) and both open items had to be settled from
  research D3 / D4.
- What the other format caught that this one missed: the legacy flow diagram checks the catalog when a chart opens.
  Research D3 said the same, but the Spec Kit tasks (T029) only called `ensure()`, so until Phase 5 a copied default on
  an unsupported asset made a values request; a single picture of the whole path kept that step visible. Neither format
  foresaw that the source's one-day publication lag empties the pane on short intervals (FR-011); it came from manual
  use with real data.
- Recommendation: keep both; when a tasks list splits one flow over several phases, check each task against the flow
  diagram, and validate with real data right after the MVP phase (it found FR-011).
- Manual validation (T046): done by the owner on 2026-11-27 (quickstart.md steps 1–8); passed.
