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
| `lib/models/market_source.dart` (new) | yes | yes | |
| `lib/data/coin_icon_repository.dart` (new) | yes | yes | |
| `lib/data/settings_store.dart` | yes | yes | |
| `lib/state/coin_icon_feed.dart` (new) | yes | yes | |
| `lib/widgets/coin_avatar.dart` (new) | yes | yes | |
| `lib/app.dart` | yes | yes | |
| `lib/screens/watchlist_screen.dart`, `symbol_search_screen.dart`, `chart_screen.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `pubspec.yaml`, `assets/sources/` | yes | yes | |
| `lib/screens/alerts_screen.dart` | no | no (open item) | |
| `integration_test/src/` (group `icons`) | yes | yes | |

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

- Which document predicted the implementation better, and why: (after implementation)
- What the other format caught that this one missed: before implementation, the legacy document caught two failure
  paths the Spec Kit design missed (an SVG that does not render, a full web storage) and a screen reader duplication;
  folded into research D11–D13, the data model and the contract before `/speckit-tasks` (the alerts screen open item:
  D14, out of 017).
- Recommendation: (after implementation)
