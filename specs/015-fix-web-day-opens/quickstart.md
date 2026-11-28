# Quickstart: Day Opens on the Web with an Unknown Symbol

**Feature**: `015-fix-web-day-opens`

## Automated verification (the proof, Constitution II)

1. `scripts/test.sh test/data/binance_repository_test.dart`: the `fetchDayOpens` group passes, including the browser
   cases (a `MockClient` that turns every non-200 answer into `ClientException('Failed to fetch')`, repository built with
   `opaqueRejections: true`):
   - one unknown symbol among 10 known ones → 10 of 10 opens, the unknown left out (US1 scenario 1, SC-001);
   - every request failing (ping included) → network error, 2 requests (scenario 3, FR-002, SC-002);
   - known symbols only, 150 symbols → requests `[100, 50]`, no ping (scenario 4, FR-003, SC-003);
   - several unknown symbols in two chunks; every symbol unknown → error; a delisted symbol rejected for day opens;
     a known symbol failing alone; an earlier successful chunk skips the ping (edge cases);
   - the existing Android-mode cases unchanged (scenario 2, FR-004).
2. `scripts/check.sh`: analyzer zero issues, every test and the language check pass; the assertion report lists no
   changed or removed assertion (only additions).
3. After 014 is merged: its web integration test "day opens skip an unknown symbol and start at 00:00 UTC" passes in
   Chrome (`scripts/integration_test.sh`, web part) (SC-004).

## Optional manual look (supplement only)

1. `flutter run -d web-server --web-port 8080`, open http://localhost:8080 in a Windows browser.
2. Add BTCUSDT and ETHUSDT; add an unknown symbol through stored settings (browser DevTools → Application → Local
   Storage, key `flutter.watchlist`) and reload.
3. Expected: BTCUSDT and ETHUSDT show a change %, the unknown symbol shows none; DevTools → Network shows one failed
   `tradingDay?symbols=` request, one `ping` and one `tradingDay?symbol=` per symbol.
