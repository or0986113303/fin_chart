# Format Comparison: Icons for Coins and Market Sources

- Feature: `specs/017-market-sources-icons/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/coin-icons.md`, `quickstart.md`,
  `tasks.md` (not yet written)
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 coin icon in rows, search, chart page | found (D9, contract) | found | same places and sizes |
| FR-002 downloaded on demand, kept on the device | found (D1, D3) | found (option A) | same |
| FR-003 fallback badge, same colour per coin | found (D6, FNV-1a) | found ("stable across runs") | Spec Kit names the hash |
| FR-004 failure retried at most daily | found (D4) | found | same |
| FR-005 never delays prices or charts | found (D4) | found | same |
| FR-006 source icon overlaid, bundled | found (D7–D9) | found | same |
| FR-007 / FR-008 chart page source and translated kind | found (contract texts) | found | Spec Kit names the `AppStrings` members |
| FR-009 / SC-005 tests incl. integration | found (D10, group `icons`) | found | same |
| An SVG that downloads but does not render | missing: only "`<svg` root, ≤ 32 KB" | found: must also parse before it is stored | legacy is right: a stored SVG with unsupported features would fail in every row on every run |
| Web storage full (localStorage about 5 MB) | missing | found: write failure caught, icon kept for the run only | legacy is right; `SharedPreferences.setString` can throw on the web |
| Screen reader reads the badge letters and the symbol twice | missing | found (letters excluded from semantics) | legacy adds a test |
| Alerts screen avatars | not mentioned | open item | the spec does not ask; keep out of 017 |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Delivery | per coin on first show, stored | same (option A over index download and HTTP cache) | no | |
| Storage | `SharedPreferences` keys `coinIcon.<COIN>`, `coinIconMisses` | same, `coinIconFailures` | names only | Spec Kit names win |
| Loader | `CoinIconFeed` app-wide, 4 parallel | `IconLoader`, same rules | names only | |
| Repository | `CoinIconRepository` / `JsDelivrCoinIconRepository`, 404 → null | `IconService` / `CdnIconService` | names only | |
| Source and kind | `MarketSource`, `MarketKind`, `listingOf()` in one model file | `Source`, `MarketKind` | names only | |
| SVG validation | `<svg` root, ≤ 32 KB | + parses with the renderer | yes | take the legacy rule |
| Storage write failure | not handled | caught, run-only | yes | take the legacy rule |

Alternatives considered: Spec Kit: 14 alternatives over D1–D5 (icon sets and services, rendering, storage, loader
shape, suffix table) vs Legacy: 3 delivery options plus bundled vs downloaded source icons.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/market_source.dart` (new) | yes | yes | yes |
| `lib/data/coin_icon_repository.dart` (new) | yes | yes | yes, with `svgFromModule()` (neither predicted the module format) |
| `lib/data/settings_store.dart` | yes | yes | yes, plus an injectable preferences function for the failing-storage test |
| `lib/state/coin_icon_feed.dart` (new) | yes | yes | yes, plus the compiled SVG cache size |
| `lib/widgets/coin_avatar.dart` (new) | yes | yes | yes |
| `lib/app.dart`, `lib/main.dart` | `app.dart` only | `FinChartApp` only | both (`main.dart` passes the real repository, as for on-chain values) |
| `lib/screens/watchlist_screen.dart`, `symbol_search_screen.dart`, `chart_screen.dart` | yes | yes | yes |
| `lib/l10n/app_strings*.dart` | yes | yes | yes, plus `chartTitleSemantics()` (neither predicted it) |
| `lib/util/contrast.dart` (new), `lib/widgets/candle_chart.dart` | yes (after analysis F1) | no | yes |
| `pubspec.yaml`, `pubspec.lock`, `assets/sources/`, `assets/licenses/` | yes | yes (no licence file) | yes; `xml` moved down to 7.0.1 |
| `lib/screens/alerts_screen.dart` | no | no (open item) | no |
| `integration_test/src/` (group `icons`), `specs/014-integration-tests/data-model.md`, `test/tool/integration_manifest_test.dart` | group only | group only | all three (the manifest test counts the groups and wrappers) |

Diagrams: the legacy flow diagram made the steps after a download explicit (validate → store → may fail), which is
where the two gaps (an SVG that does not parse, a full web storage) surfaced; the Spec Kit data model described the
states but not the storage outcome. The Spec Kit contract is more precise on keys, sizes and texts.

## Effort

- Time or size of each format: Spec Kit about 330 lines over 5 files; legacy about 230 lines in one file with 3
  diagrams. Written in one session each.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 found 1 HIGH (implementing
  tasks cited data-model sections instead of fields), 4 MEDIUM (SC-002 offline timing and SC-001 live updates not
  measured, the default `canRender` tested only by the integration group, the contrast helper missing from the
  Design Delta) and 7 LOW; round 2 found 1 LOW (D6 still undecided between moving and reusing the contrast rule). The
  legacy document caught none of these (its own three gaps had already been folded in); it did not list the SC-001 /
  SC-002 measurements either.

## Verdict

- Which document predicted the implementation better, and why: the Spec Kit documents, by a small margin: their
  file list (after the analysis fixed F1) matched the changed files except `main.dart`, the manifest test and the
  014 table, while the legacy document missed the contrast helper and the licence file. Neither predicted the two
  largest surprises, both found only against the real service and the real renderer: the ES module format of the
  icons and the cost of drawing SVGs in a 200-row list.
- What the other format caught that this one missed: before implementation, the legacy document caught two failure
  paths the Spec Kit design missed (an SVG that does not render, a full web storage) and a screen reader duplication;
  folded into research D11–D13, the data model and the contract before `/speckit-tasks` (the alerts screen open item:
  D14, out of 017).
- Recommendation: keep both; the legacy document's flow diagram found failure paths (render check, full storage)
  before any code, the Spec Kit documents carried the precise keys, sizes and texts. For a feature behind a new
  external service, the setup task that checks the real service (T001 here) should come before the dual design
  documents are compared, since it changed the design more than either document did.
