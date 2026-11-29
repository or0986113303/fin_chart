# Format Comparison: More Market Sources (Bybit, Hyperliquid, Coinbase)

- Feature: `specs/018-more-market-sources/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/market-sources.md`,
  `quickstart.md`, `tasks.md` (not yet written)
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 six markets, public data | found (D3–D5, contract §3) | found | Spec Kit has the endpoints and measurements |
| FR-002 / FR-003 identity, legacy data as Binance spot | found (D1, listing key) | found (option A) | same rule |
| FR-004 search with filters | found (D11, contract keys) | found | |
| FR-005 rows, perpetual mark, no duplicates | found (D10, contract §5) | found | |
| FR-006 five intervals, live, catch-up | found (D3–D6) | found | Spec Kit has the 350-candle windows of Coinbase |
| FR-007 Delta "—", MVRV by coin | found (D8, data model) | found | |
| FR-008 alerts named by source | found (`listingTitle`) | found | |
| FR-009 failure per market | found (D10, D11) | found (option B rejected for it) | |
| FR-010 Android and web | found (CORS measured) | found (as a constraint) | |
| FR-011 tests incl. integration | found (D15) | found | |
| Day opens: partial answers and refetching all symbols | different: per market with `PriceFeed`'s retries; rows left out of a successful answer are "got on retries or the next refresh" | found (gap 1): retries only follow an exception, a refresh replaces known opens; keep today's opens, request the missing rows, merge | legacy is right: with more than about 50 Hyperliquid rows some changes would stay "—" |
| Search matching of mixed-case symbols | missing: "matches the query against the symbol and the coin", case not stated; the current screen upper-cases the query | found (gap 2) | legacy is right: `kPEPE` would never be found |
| Hyperliquid stream when the catalog cannot be loaded | partly: the catalog is retried "on the next call"; the stream's state is not stated | found (gap 3): report reconnecting, back off | legacy is right; Spec Kit should state the stream's behaviour |
| Size-prefixed symbols (`1000PEPEUSDT`, `kPEPE`) | found implicitly (base coin as the source names it) | open item | same result (badge); a later decision |
| Hyperliquid mid prices, Coinbase trade folding, Bybit one topic per subscribe | found (measured) | trade folding only | Spec Kit is right: these came from measuring the services |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Identity | listing key, bare symbol for Binance spot, `<market id>:<symbol>` | same (over migration and per-source stores) | no | |
| Markets | `Market` enum, `MarketHub` | `Market`, `MarketDirectory` | names only | Spec Kit names win |
| Feeds | `PriceFeed` / `AlertMonitor` per market, `CandleFeed` unchanged | same (over a composite repository) | no | |
| Day opens | per market, replaced per answer | per market, merged, missing rows only | yes | take the legacy rule |
| Search matching | symbol and coin | symbol and coin, ignoring case | yes | take the legacy rule |
| Coinbase live candles | trade folding with a refetch at period end | same (over polling) | no | |
| Routes | `/chart/<market id>/<encoded symbol>`, old form Binance spot | same | no | |

Alternatives considered: Spec Kit: about 15 alternatives over D1–D15 (key forms, Coinbase Exchange API, Hyperliquid
prices, per-message subscriptions, icon sources) vs Legacy: 3 identity options, 2 repository shapes, 2 Coinbase
candle approaches.

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/models/listing.dart`, `market.dart` (new), `market_source.dart` | yes | yes | |
| `lib/data/bybit_repository.dart`, `hyperliquid_repository.dart`, `coinbase_repository.dart` (new) | yes | yes | |
| `lib/data/market_hub.dart` (new) | yes | yes (`MarketDirectory`) | |
| `lib/data/live_connection.dart` | yes | yes | |
| `lib/state/price_feed.dart`, `alert_monitor.dart`, `mvrv_feed.dart` | yes | yes | |
| `lib/state/candle_feed.dart` | no | no | |
| `lib/screens/watchlist_screen.dart`, `symbol_search_screen.dart`, `chart_screen.dart`, `alerts_screen.dart` | yes | yes | |
| `lib/widgets/coin_avatar.dart` | yes (`listing:`) | no | |
| `lib/routing/app_routes.dart`, `lib/app.dart`, `lib/main.dart` | yes | yes | |
| `lib/l10n/app_strings*.dart` | yes | yes | |
| `assets/sources/` (three icons) | yes | yes | |
| `integration_test/src/` (groups `bybit`, `hyperliquid`, `coinbase`), `specs/014-integration-tests/data-model.md` | yes | groups only | |

Diagrams: the legacy flow diagram of the watchlist (fetch → opens known? → request the missing rows → merge) is where
gap 1 surfaced; the Spec Kit documents describe day opens per market but not what happens to a partial answer. The
Hyperliquid connect flow made the catalog-before-subscribe dependency an explicit failure path (gap 3). The Spec Kit
contract is more precise on endpoints, message forms, keys and texts.

## Effort

- Time or size of each format: Spec Kit about 560 lines over 6 files, most of it measured service facts; legacy about
  330 lines in one file with 5 diagrams. The Spec Kit research needed live requests to three services.
- Issues found by `/speckit-analyze` that the legacy document also / did not catch: round 1 found 2 HIGH (U1: feeds
  never stated that source symbols are translated to listing keys, so a Bybit perpetual `BTCUSDT` price would reach
  Binance `BTCUSDT` alerts; C1: four implementing tasks without explicit field citations), 1 MEDIUM (G1: SC-001's 5 s
  not measured) and 3 LOW (SC-003 threshold, open-ended fix tasks, the `MarketDirectory` / `MarketHub` names); the
  round-2 check of the fixes found 1 MEDIUM (the translation placed in Phase 2 ahead of its tests, and US2's alert flow
  depending on a US3 task), fixed by moving it to T034 / T044. The legacy document caught none of these; U1 is the
  same kind of gap as its own gap 1 (keys of one form, answers of another) and was missed by both formats until the
  analysis.

## Verdict

- Which document predicted the implementation better, and why: (filled in after implementation)
- What the other format caught that this one missed, before implementation: the legacy document caught three gaps
  (partial day-open answers, mixed-case search, the Hyperliquid stream without a catalog); the Spec Kit documents
  carried every service fact the legacy document only assumed (mid prices, one topic per subscribe, silent breakage by
  an unknown coin, 350-candle windows). The three gaps were folded into research D9 / D11 / D4, the data model (price
  feed) and the contract (§3 Hyperliquid, §4) on 2026-11-29, before `/speckit-tasks`.
- Recommendation: (filled in after implementation)
