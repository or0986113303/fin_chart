# Contract: `BinanceRepository.fetchDayOpens()` (015)

Extends the 008 behaviour (`specs/008-watchlist-sort-groups/contracts/watchlist.md`). The `MarketRepository` interface
does not change; `FakeRepository` and every caller stay as they are.

## Constructor

`BinanceRepository({..., bool? opaqueRejections})`: `opaqueRejections` defaults to `kIsWeb`. True means "a rejected
request may arrive as a network error" (the browser hides a 400 without the cross-origin header).

## Requests

Symbols are asked in chunks of `dayOpenChunk` (100): `GET /api/v3/ticker/tradingDay?symbols=[...]&type=MINI`.
"Reached" means: a request of this fetch has succeeded (a chunk, a symbol or the ping).

| Chunk result | `opaqueRejections` false (Android, today) | `opaqueRejections` true (web) |
| --- | --- | --- |
| 200 | opens added | opens added |
| status error | asked symbol by symbol | asked symbol by symbol |
| network error, reached | thrown | asked symbol by symbol |
| network error, not reached | thrown | `GET /api/v3/ping`: fails → the chunk's network error is thrown; succeeds → asked symbol by symbol |
| other error (e.g. unreadable body) | thrown | thrown |

Symbol by symbol: `GET /api/v3/ticker/tradingDay?symbol=<S>&type=MINI`.

| Symbol result | `opaqueRejections` false | `opaqueRejections` true |
| --- | --- | --- |
| 200 | opens added | opens added |
| status error | left out | left out |
| network error | thrown | left out |

## Result

- The opens of every symbol that was fetched (symbols in upper case, as `parseDayOpens()` gives them).
- Nothing fetched and at least one symbol left out → the last error of a left-out symbol is thrown
  (`MarketDataErrorKind.status` or `.network`).
- An empty set sends no request and returns an empty map.

## Request counts

| Situation | Requests |
| --- | --- |
| n known symbols | ceil(n / 100), both modes (FR-003, SC-003) |
| Unreachable, Android | 1 |
| Unreachable, web | 2 (chunk + ping) |
| One unknown among n ≤ 100, Android | 1 + n |
| One unknown among n ≤ 100, web, first chunk | 2 + n (chunk + ping + n); without the ping when an earlier request succeeded |
| Connection lost in the middle of a fetch, web (a chunk failed after an earlier request succeeded) | up to 1 + n for that chunk (no ping: the service was already reached); its symbols are left out, the opens fetched before are kept |
