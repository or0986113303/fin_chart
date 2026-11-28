# Feature Specification: Day Opens on the Web with an Unknown Symbol (bug fix)

**Feature Branch**: `015-fix-web-day-opens`

**Created**: 2026-11-27

**Status**: Implemented

**Input**: User description: "bug fix: on the web build the watchlist changes (day opens) are all missing when the
watchlist contains one unknown or delisted symbol. Binance answers a ticker/tradingDay chunk with an unknown symbol
with HTTP 400 without CORS headers (the 200 answers have access-control-allow-origin: *), so the browser reports a
network error instead of the 400, and the app's per-symbol retry (which only starts on a 400 rejection) never runs.
Android is not affected. Found by the 014 integration test "day opens skip an unknown symbol and start at 00:00 UTC"
in headless Chrome."

## Background

The watchlist shows each symbol's change since 00:00 UTC (008). The open prices of the day are asked for in chunks;
the market service rejects a whole chunk when one symbol in it is unknown, and the app then asks again symbol by
symbol, leaving out the symbols that still fail. That fallback is triggered by the rejection (an error status).

In a browser the rejection never arrives as such: the service sends it without the cross-origin headers its normal
answers carry, so the browser hides it and the app sees a network failure. The app treats a network failure as "the
service is unreachable": it gives up on the whole fetch and retries later, with the same result. Measured on
2026-11-27: an answer with only known symbols carries `access-control-allow-origin: *`, the rejection does not.

## Reproduction

1. Run the web build (`flutter run -d web-server`) with a watchlist of BTCUSDT, ETHUSDT and one symbol the market
   service does not know (for example a delisted pair or `NOSUCHUSDT` added through stored settings).
2. Wait for prices: BTCUSDT and ETHUSDT show prices but **no change %**, and the change never appears (the day-open
   retries after 2, 4 and 8 s fail the same way).
3. The same watchlist on Android shows the change % of BTCUSDT and ETHUSDT.
4. Automated: the 014 integration test "day opens skip an unknown symbol and start at 00:00 UTC" fails in Chrome with
   `network: Failed to fetch` and passes on the Android emulator.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Changes on the web despite an unknown symbol (Priority: P1)

The owner keeps a watchlist on the web that contains a symbol the market service no longer knows. Every other symbol
shows its change since 00:00 UTC, as on Android; the unknown symbol shows no change.

**Why this priority**: it is the bug; one stale symbol hides every change on the web.

**Independent Test**: with a market service that rejects a request containing an unknown symbol the way a browser
reports it (as a network failure), the day opens of the known symbols are still delivered and the unknown one is left
out.

**Acceptance Scenarios**:

1. **Given** a watchlist of known symbols and one unknown symbol on the web, **When** prices and day opens are
   loaded, **Then** every known symbol shows its change and the unknown symbol shows none.
2. **Given** the same watchlist on Android, **Then** the behaviour is unchanged (known symbols show their change).
3. **Given** the market service is really unreachable (every request fails), **Then** the fetch fails as a network
   failure as today, and the retries after 2, 4 and 8 s and the not-live indication behave as today.
4. **Given** a watchlist of known symbols only, **Then** the day opens are fetched in chunks as today, with no extra
   requests.

### Edge Cases

- Several unknown symbols in one chunk, or in several chunks: each is left out, all known symbols get their opens.
- Every symbol of the watchlist unknown: no changes are shown and the fetch reports failure, as today when nothing
  could be fetched.
- A delisted pair that the market service still lists in its prices (at price 0) but rejects for day opens: treated
  like an unknown symbol.
- A known symbol that fails alone while the others succeed: left out like an unknown one (it is indistinguishable in
  the browser), and asked for again with the next fetch.
- More than 100 symbols: the chunking and the fallback work per chunk as today.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: On the web, a chunk of day-open requests that fails because one of its symbols is rejected MUST lead to
  the same result as on Android: the known symbols' day opens are delivered and the rejected symbols are left out.
- **FR-002**: A failure that is a real loss of connection (no request of the fetch succeeds) MUST still be reported
  as a network failure, so the existing retries and indications apply unchanged.
- **FR-003**: Fetching day opens for a watchlist without unknown symbols MUST make no more requests than today.
- **FR-004**: Android behaviour MUST stay as it is.
- **FR-005**: Every acceptance scenario and edge case MUST be verified by an automated test that simulates the
  browser's way of reporting the rejection (Constitution II); after 014 is merged, its web integration test
  "day opens skip an unknown symbol and start at 00:00 UTC" passes in Chrome.

### Key Entities *(include if feature involves data)*

- **Day open**: the open price of a symbol at 00:00 UTC (unchanged).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On the web, with one unknown symbol among 10 known ones, 10 of 10 known symbols show their change.
- **SC-002**: With every request failing, the fetch is reported as a network failure in 100 % of the tested cases.
- **SC-003**: With only known symbols, the number of requests equals today's (one per chunk of up to 100 symbols).
- **SC-004**: The 014 web integration test of day opens passes after both branches are merged.

## Assumptions

- The market service's missing cross-origin headers on rejections are outside the app's control; the fix lives in the
  app.
- In the browser the app cannot tell a rejected request from an unreachable service for a single request; it can tell
  them apart across several requests (some succeed, some fail).
- This fix is merged before `014-integration-tests` (owner's decision, 2026-11-27), whose web integration test needs it.
