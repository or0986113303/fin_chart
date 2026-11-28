# Implementation Plan: Day Opens on the Web with an Unknown Symbol (bug fix)

**Branch**: `015-fix-web-day-opens` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `/specs/015-fix-web-day-opens/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.
It is the fin_chart override of the Spec Kit 1.4.3 built-in plan template
(adds the Design Delta and the project defaults). Merge upstream changes by hand after a Spec Kit upgrade.

## Summary

In the browser, Binance's 400 for a `ticker/tradingDay` chunk with an unknown symbol arrives without the cross-origin
header, so the app sees `MarketDataException.network` and never runs its per-symbol fallback. The fix stays inside
`BinanceRepository.fetchDayOpens()`: a new constructor flag `opaqueRejections` (default `kIsWeb`) marks that a
rejection may look like a network error. With it on, a chunk that fails with a network error before any request of
the fetch has succeeded is followed by `GET /api/v3/ping` (which carries the cross-origin header): a failing ping
means a real outage and the network error is thrown as today; a successful ping means the chunk was rejected, and it
is asked symbol by symbol, leaving out every symbol that still fails. Android (flag off) is unchanged. Research:
[research.md](research.md) D1–D5; rules: [contracts/day-opens.md](contracts/day-opens.md).

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable), see `pubspec.yaml`

**Primary Dependencies**: Flutter SDK, `material_ui`, `http`, `shared_preferences`; no new package (`kIsWeb` from
`package:flutter/foundation.dart`)

**Storage**: N/A (no new keys)

**Testing**: `flutter test` via `scripts/test.sh`; `scripts/check.sh` (analyzer + tests + language check); after the 014
merge, its web integration test of day opens

**Target Platform**: Android and Web

**Project Type**: mobile-app (Flutter, single project)

**Performance Goals**: no extra request with only known symbols (FR-003, SC-003); one extra request (the ping) in an
outage on the web

**Constraints**: public Binance market data only, no key; the missing cross-origin header on rejections is outside the
app's control

**Scale/Scope**: one method and the constructor of `BinanceRepository`; tests in `test/data/binance_repository_test.dart`;
no screen, widget or state change

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
| --- | --- | --- |
| I. Design First | Spec exists on branch `015-fix-web-day-opens`; Design Delta below is complete; design confirmed by the user before implementation | pass (confirmation pending, step 5) |
| II. Testability First | Every change has a planned verification; logic is testable without UI or network | pass: every scenario, edge case and SC has a unit test with a browser-like `MockClient` (quickstart step 1); the web default and the real browser client are covered by the 014 web integration test (D5); no new wrapper |
| III. Never Weaken Checks | No planned test removal, assertion loosening, `// ignore:`, analyzer or language-check relaxation | pass: the existing `fetchDayOpens` tests stay unchanged (Android mode is the default under `flutter test`); tests are only added |
| IV. Minimal Dependencies | Each new package has a stated reason; official packages preferred | N/A |

Post-design re-check (after Phase 1): unchanged, all pass.

## Design Delta

*GATE: Required. Compare this plan with the current design before Phase 0 and update after Phase 1.*

**Compared documents**: `specs/architecture.md` (watchlist component diagram, the day-open sequence, the
`MarketRepository` class diagram, the 008 section), `specs/008-watchlist-sort-groups/` (plan, research D on
`ticker/tradingDay`, `contracts/watchlist.md`), `specs/014-integration-tests/` (on its branch: the web integration test
that found the bug)

| Area | Current design | This plan | Implementation impact |
| --- | --- | --- | --- |
| Components | `BinanceRepository` asks `ticker/tradingDay` in chunks of 100; a chunk rejected with a status error is asked symbol by symbol | the same, plus: with `opaqueRejections`, a chunk's network error before anything succeeded is checked with `/api/v3/ping` | `lib/data/binance_repository.dart` changed |
| Flows | day-open sequence: `fetchDayOpens` → map or `MarketDataException`; `PriceFeed` retries after 2, 4, 8 s | unchanged for `PriceFeed` (its retries, midnight refetch and the not-live indication, which comes from the live stream, keep their existing tests); inside the repository a ping may follow a failed chunk on the web | none outside the repository |
| Classes | `BinanceRepository({client, baseUrl, streamBaseUrl, connect})` | new named parameter and final field `opaqueRejections` (default `kIsWeb`); private helper for the ping | `BinanceRepository` constructor, `fetchDayOpens()`, a private `_reachable()` |
| Stored data | — | — | none |

**Conflicts with the current design**: none. The 008 rule "a rejected chunk is asked again symbol by symbol" is kept;
this plan extends what counts as a rejection in the browser.

**`specs/architecture.md` update required**: yes: the day-open sequence note (`R-->>PF` line: a ping in the browser),
the 008 / day-opens paragraph (rejections without the cross-origin header, `opaqueRejections`), and a 015 entry in the
"Decision Log". `CLAUDE.md`: the `data/binance_repository.dart` line of "Architecture" and the "Market
Data" day-opens bullet (`GET /api/v3/ping`). `specs/README.md`: index entry for 015.

## Project Structure

### Documentation (this feature)

```text
specs/015-fix-web-day-opens/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/
│   └── day-opens.md     # fetchDayOpens() rules per mode, request counts
├── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
├── legacy-design.md     # Constitution "Dual Design Documents"
└── format-comparison.md # Constitution "Dual Design Documents"
```

### Source Code (repository root)

```text
lib/
└── data/
    └── binance_repository.dart   # opaqueRejections, ping check, per-symbol fallback on network errors (web)

test/
└── data/
    └── binance_repository_test.dart  # new browser-mode cases in the fetchDayOpens group
```

**Structure Decision**: one source file and one test file change; documents as listed in the Design Delta.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations.
