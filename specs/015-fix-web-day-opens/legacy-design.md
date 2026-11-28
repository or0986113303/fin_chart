# Day Opens on the Web with an Unknown Symbol (legacy design format)

- Date: 2026-11-28
- Branch: `015-fix-web-day-opens`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec, without copying from
> `plan.md`. Spec Kit artifacts remain authoritative for implementation. Short, as allowed for a bug fix.

## Background and Goals

The watchlist shows each symbol's change since 00:00 UTC. On the web all changes disappear as soon as one symbol in
the watchlist is unknown to the market service: the service rejects the batch request, but the rejection lacks the
cross-origin header, so the browser reports a failed fetch and the app's existing "ask each symbol alone" fallback
never runs. Goal: the web shows the same changes as Android; a real outage is still reported as one.

## Requirements and Constraints

- Known symbols get their day opens on the web despite unknown ones; unknown ones show no change.
- A real outage stays a network failure (existing retries and not-live indication unchanged).
- No extra requests with only known symbols; Android unchanged.
- Constraint: the service's headers cannot be changed; in the browser one failed request alone cannot say "rejected"
  or "unreachable". No backend, no API key, no new package.
- Every scenario verified automatically with a simulated browser failure.

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | On the web, treat a failed batch as a rejection and ask each symbol alone; if none of them succeeds, report a network failure | smallest change, reuses the fallback | an outage costs 1 + n failing requests per batch, again on each retry |
| B | On the web, after a failed batch first ask a request that cannot be rejected (a connectivity probe); only when it succeeds ask each symbol alone | an outage costs one extra request; known symbols cost nothing extra | one more endpoint to rely on; one more step to test |
| C | Before asking, drop symbols that the price list does not contain | avoids most rejections up front | a delisted pair still listed at price 0 is still rejected (spec edge case), so A or B is needed anyway; the repository would need the prices |
| D | Split a failed batch in halves until the bad symbols are isolated | fewer requests for one unknown symbol | many failing requests in an outage; harder to reason about |

**Choice**: Option B, because it is the only one that keeps an outage cheap and distinguishable (FR-002) while
needing no knowledge outside the repository. The web/Android difference is a setting of the repository, defaulting
to the platform, so tests can run the web path on the VM and Android keeps today's code path exactly.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph state
    PF["PriceFeed (unchanged)"]
  end
  subgraph data
    MR["MarketRepository (interface, unchanged)"]
    BR["BinanceRepository<br/>fetchDayOpens: probe on the web"]:::changed
  end
  subgraph Binance
    TD["ticker/tradingDay"]
    PG["ping (connectivity probe)"]:::new
  end
  PF --> MR
  MR <|.. BR
  BR --> TD
  BR --> PG
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["ask a batch of up to 100 symbols"] --> B{"answer?"}
  B -- "200" --> OK["keep the opens; service known reachable"]
  B -- "rejected (status)" --> E["ask each symbol alone"]
  B -- "failed fetch" --> W{"web setting on?"}
  W -- no --> T["report network failure (as today)"]
  W -- yes --> R{"service already known reachable?"}
  R -- yes --> E
  R -- no --> P{"probe succeeds?"}
  P -- no --> T
  P -- yes --> E
  E --> F["symbols that fail alone are left out<br/>(on Android only rejections; a failed fetch is reported)"]
  OK --> N{"more batches?"}
  F --> N
  N -- yes --> A
  N -- no --> Z{"anything fetched?"}
  Z -- yes --> RES["return the opens"]
  Z -- "no, something left out" --> ERR["report the last error"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class MarketRepository {
    <<abstract>>
    +fetchDayOpens(symbols) Future~Map~
  }
  class BinanceRepository {
    +bool opaqueRejections
    +fetchDayOpens(symbols) Future~Map~
    -reachable() Future~bool~
  }
  MarketRepository <|.. BinanceRepository
  BinanceRepository ..> MarketDataException : throws
  PriceFeed --> MarketRepository
```

### Data and persistence

None.

## Impact on Existing Code

- `lib/data/binance_repository.dart`: constructor setting, probe, wider fallback condition in `fetchDayOpens()`.
- `test/data/binance_repository_test.dart`: new web-mode cases with a mock client that reports non-200 answers as a
  failed fetch; existing cases untouched.
- Documents: `specs/architecture.md`, `CLAUDE.md`, `specs/README.md`.

## Test Plan

- Unit tests: web mode with one unknown symbol among 10 (10 opens); everything failing (network error, probe asked once);
  known symbols only (no probe, chunk count as today); unknown symbols in two batches; all unknown (error); a symbol
  failing alone; a later failed batch after a successful one (no probe); Android mode unchanged (existing tests).
- State / persistence: none (`PriceFeed` unchanged; it treats every error alike).
- Widget flows: none.
- Integration: the 014 web test of day opens in Chrome, after both branches are merged.

## Open Items

- None.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-11-28: no difference. The probe is `GET /api/v3/ping` (left open above), and "known reachable" is set only by a
  successful request (a chunk, a symbol or the probe), as in the flow diagram.
