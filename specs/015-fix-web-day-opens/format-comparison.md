# Format Comparison: Day Opens on the Web with an Unknown Symbol

- Feature: `specs/015-fix-web-day-opens/`
- Spec Kit documents: `spec.md`, `plan.md`, `research.md`, `data-model.md`, `contracts/day-opens.md`, `tasks.md`
- Legacy document: `legacy-design.md`
- Required by the Constitution "Dual Design Documents" (every feature)

> Written after both formats are complete and before `/speckit-implement`; the
> "Implementation Scope" actual column and the Verdict are filled in after implementation.
> Caveat: both were written by the same author in one session, the legacy one after `research.md`, so they are not
> fully independent; differences are smaller than in a feature with real design freedom.

## Requirements

| Item | Spec Kit | Legacy | Note |
| --- | --- | --- | --- |
| FR-001 known symbols delivered on the web | found (contract tables) | found (flow) | same |
| FR-002 real outage stays a network failure | found, with request count 2 | found, "probe asked once" | same |
| FR-003 no extra requests with known symbols | found (SC-003 row of the contract) | found | same |
| FR-004 Android unchanged | found (D2, existing tests untouched) | found (setting defaults to the platform) | same |
| FR-005 / SC-004 browser simulation and 014 integration test | found (D4, D5) | found (test plan) | same |
| Edge: a failed batch after a successful one skips the probe | found (contract "reached") | found (flow "already known reachable") | same |
| Edge: delisted pair listed at price 0 | used to reject option "filter by price list" | same | same |
| Exact request counts per situation | found (contract table) | missing | Spec Kit more precise |

## Decisions

| Decision | Spec Kit choice | Legacy choice | Differs? | Note |
| --- | --- | --- | --- | --- |
| Telling rejection from outage | `GET /api/v3/ping` after a failed chunk, only before anything succeeded | connectivity probe, same condition | no | the legacy document leaves the endpoint open |
| Where the web behaviour is switched | constructor flag `opaqueRejections`, default `kIsWeb` | repository setting defaulting to the platform | no | |
| Per-symbol network failure on the web | left out | left out | no | |
| Error when nothing was fetched | last error of a left-out symbol | last error | no | |

Alternatives considered: Spec Kit: 4 for D1 (per-symbol always, halving, price-list filter, proxy) plus 2 for D2 vs
Legacy: 4 options (A–D, without the proxy).

## Implementation Scope

| File / class | Predicted by Spec Kit | Predicted by legacy | Actually changed |
| --- | --- | --- | --- |
| `lib/data/binance_repository.dart` (`BinanceRepository`) | yes | yes | |
| `test/data/binance_repository_test.dart` | yes | yes | |
| `specs/architecture.md` | yes (sections named) | yes | |
| `CLAUDE.md` | yes | yes | |
| `specs/README.md` | yes | yes | |

Diagrams: the legacy flow diagram shows the whole decision path of one fetch in one picture, which the Spec Kit
contract spreads over two tables; the contract instead gives exact request counts.

## Effort

- Time or size of each format: Spec Kit about 4 short files (~200 lines); legacy one file (~150 lines).
- Issues found by `/speckit-analyze` (round 1, 2026-11-28: 4 MEDIUM, 2 LOW, all fixed) that the legacy document
  also / did not catch: the cost of a connection lost in the middle of a fetch (U1) is missing in both; the legacy
  flow diagram shows the path but not its request count. The others (a guard test that passes before the fix, SC-004
  tracking, the browser-script gap, the not-live wording, the spec status) concern Spec Kit artifacts only.

## Verdict

- Which document predicted the implementation better, and why: (after implementation)
- What the other format caught that this one missed: (after implementation)
- Recommendation: (after implementation)
