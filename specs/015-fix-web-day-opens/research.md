# Research: Day Opens on the Web with an Unknown Symbol

**Feature**: `015-fix-web-day-opens` | **Date**: 2026-11-28 | **Spec**: [spec.md](spec.md)

## Measurements (2026-11-28, `curl` with `Origin: http://localhost:8080`)

| Request on `https://data-api.binance.vision` | Status | `access-control-allow-origin` |
| --- | --- | --- |
| `/api/v3/ping` | 200, body `{}` (2 bytes) | `*` |
| `/api/v3/ticker/tradingDay?symbols=["BTCUSDT"]&type=MINI` | 200 | `*` |
| `/api/v3/ticker/tradingDay?symbols=["BTCUSDT","NOSUCHUSDT"]&type=MINI` | 400 | missing |

The browser hides a cross-origin response without the header; `package:http`'s browser client then throws
`ClientException('Failed to fetch')`, which `BinanceRepository._get()` turns into `MarketDataException.network`. The
existing fallback in `fetchDayOpens()` only runs on `MarketDataErrorKind.status`, so on the web it never runs and the
whole fetch fails. `PriceFeed._fetchDayOpens()` catches every error the same way (`catch (_)`), so the kind of the
error it receives does not change its retries.

## D1: How the app tells a rejected chunk from a lost connection in the browser

- **Decision**: when a chunk fails with a network error in the browser and no request of this fetch has succeeded yet,
  ask `GET /api/v3/ping`. The ping fails → the service is unreachable: the original network error is thrown, as today.
  The ping succeeds → the service is reachable, so the chunk was rejected: it is asked again symbol by symbol, as after
  a 400 today. Once any request of the fetch has succeeded (a chunk, a symbol or the ping), the ping is skipped.
- **Rationale**: one request answers the question that a single failed request cannot (spec Assumptions). `ping` is the
  cheapest endpoint (weight 1, 2-byte body), carries the cross-origin header and has no parameters that could be
  rejected. In an outage the fetch costs two requests instead of one; with only known symbols it costs none extra
  (FR-003), because the ping is only sent after a failure. Accepted cost: when the connection is lost in the middle
  of a fetch (after a chunk or the ping succeeded), the failing chunk is asked symbol by symbol without a ping, up to
  1 + 100 failing requests once per fetch; this is rare, the opens already fetched are kept, and the next fetch
  (`PriceFeed`'s retries) starts from "not reached" again, so a lasting outage costs two requests per fetch.
- **Alternatives considered**:
  - Always fall back symbol by symbol on a network error, throwing a network error when every symbol fails: in an
    outage that is up to 100 failing requests per chunk, repeated by every retry (2, 4, 8 s).
  - Split the failed chunk in halves recursively: fewer requests for one unknown symbol (about 2·log2(100) instead of
    100), but still many failing requests in an outage, and harder to test and to explain; per-symbol is the existing,
    tested fallback.
  - Leave out symbols that `fetchPrices()` does not list: misses a delisted pair that is still listed at price 0 (spec
    edge case), and the repository would need the price list in its interface.
  - A proxy that adds the missing header: needs a server; the app only uses public endpoints without a backend.

## D2: Where the browser behaviour is switched on

- **Decision**: a constructor parameter `BinanceRepository({bool? opaqueRejections})`, stored as a final field that
  defaults to `kIsWeb` (`package:flutter/foundation.dart`). Only when it is true is a network error of a chunk treated
  as a possible rejection (D1).
- **Rationale**: Android keeps exactly today's behaviour and request count (FR-004); the existing test "a network error
  throws without retrying" stays as it is and keeps guarding that. Tests switch the browser behaviour on explicitly,
  so the whole web path runs under `flutter test` on the VM.
- **Alternatives considered**:
  - `kIsWeb` read inside `fetchDayOpens()`: the web path would be unreachable by `flutter test`.
  - The same rule on every platform: an Android outage would send a ping too (a change on Android, against FR-004),
    and an existing assertion (`requests` has length 1) would have to change.

## D3: What counts as left out, and which error a fetch that got nothing throws

- **Decision**: in the browser mode, after the service has been found reachable, a symbol whose own request fails with
  either a status or a network error is left out, like a rejected symbol today. When no symbol of the whole fetch
  could be fetched, the last error is thrown (a network error in the browser, a status error on Android, as today).
- **Rationale**: in the browser the two cannot be told apart for a single symbol (spec edge case "a known symbol that
  fails alone"); the next fetch asks again. Throwing when nothing came back keeps "every symbol unknown → the fetch
  reports failure" (spec edge case) and, with every request failing, a network error (FR-002, SC-002).
- **Alternatives considered**: a ping before every per-symbol failure (one more request per unknown symbol, no gain:
  the service was just found reachable).

## D4: How the tests simulate the browser

- **Decision**: a `MockClient` in `test/data/binance_repository_test.dart` that turns every non-200 answer into
  `throw http.ClientException('Failed to fetch')`, the way the browser client reports a response without the
  cross-origin header, and answers `/api/v3/ping` with `{}` or a network failure. The repository is built with
  `opaqueRejections: true`.
- **Rationale**: FR-005 asks for tests that simulate the browser's way of reporting the rejection; the mock reproduces
  exactly what `BrowserClient` throws, without a browser.
- **Alternatives considered**: running the unit tests with `flutter test --platform chrome`: `scripts/check.sh` runs on
  the VM, and the real-browser path is covered by the 014 web integration test anyway (D5).

## D5: Wrappers and integration tests (Constitution II)

- **Decision**: no new wrapper. The code that `flutter test` cannot reach is the default `opaqueRejections: kIsWeb` and
  the real browser client: both are covered by the 014 web integration test "day opens skip an unknown symbol and start
  at 00:00 UTC" (`integration_test/src/market_groups.dart`, `BinanceRepository()` with its defaults in Chrome), which
  passes after both branches are merged (SC-004). Until then the transition clause of the constitution applies: no
  wrapper is added, so nothing new lacks an integration test. Known gap: the web part of 014's script
  (`scripts/integration_chrome.sh`, 014 tasks T032–T034) is not finished, so until it is, the `kIsWeb` default path has
  no automated run in a browser; the unit tests cover the same logic with the flag set explicitly.
