# Quickstart: Validating Live Updates

**Feature**: [spec.md](spec.md) | **Contract**: [contracts/live-updates.md](contracts/live-updates.md)

## Prerequisites

- On branch `005-live-updates`, dev config installed (`scripts/install_dev_config.sh`).
- `flutter pub get` has fetched `web_socket` (plan, Technical Context).

## 1. Automated checks (no network)

```bash
scripts/check.sh
```

Expected: zero analyzer issues; all tests pass, including the new groups:

| Test file | Covers |
| --- | --- |
| `test/data/candle_merge_test.dart` | replace / append / ignore older, buffer fold, new list identity (FR-002, FR-010) |
| `test/data/binance_stream_test.dart` | kline and miniTicker samples, malformed messages skipped |
| `test/data/live_connection_test.dart` | status sequence, backoff 1→30 s, reset after a message, silence retry without status, cancel closes (FR-008) |
| `test/state/candle_feed_test.dart` | buffer during load, stale interval dropped, catch-up keeps view counter, load failure (FR-001–FR-005, FR-009) |
| `test/state/price_feed_test.dart` | live prices, set changes, refresh keeps live, pause / resume catch-up (FR-006, FR-007) |
| `test/widget/chart_viewport_test.dart` | empty-area limit for pan and zoom, `indexAt` null in the empty area, `follow` rules (FR-004, FR-015, FR-017, FR-018) |
| `test/widget/app_flow_test.dart` | live candle and price shown, not-live indication appears and disappears, drag into the empty area, interval switch resets the view (US1–US4) |

The assertion report at the end must list no changed or removed assertions, except where the plan says
an existing test's expectation changes on purpose (none planned).

## 2. Web, live market (manual)

1. Start "Web (no debugging, reload-safe)" in VS Code (or `flutter run -d web-server --web-port 8080`) and
   open http://localhost:8080.
2. Watchlist: with BTCUSDT and ETHUSDT listed, the prices change by themselves within a few seconds.
3. Open BTCUSDT, choose `15m`: the newest candle and the last price label move; the MA / BB / RSI / MACD
   legends change with them.
4. Scroll back about 50 candles and wait for a price change: the candles in view do not jump. Hold the
   crosshair: it stays on its candle.
5. Drag to the right past the newest candle: an empty area opens on the right, at most half the chart
   width, with only grid lines; a long press in it shows the newest candle's values.
6. In the browser developer tools, switch the network to "Offline": within 10 seconds the not-live
   indication (`Key('live-offline')`) appears in the app bar; the chart stays. Switch back to "No throttling": within 30 seconds the indication
   disappears and the chart is complete (compare with the refresh button: no candle changes except the
   newest one).
7. Switch to another browser tab for at least one `15m` boundary, come back: the missed candle is there.
8. Switch the language to English: the not-live indication's tooltip reads in English.

## 3. Android (manual)

Without a device, use the Linux emulator (under WSL shown through WSLg): in VS Code choose
"fin_chart: Android emulator (debug)" and press F5; the pre-launch task `scripts/emulator.sh --wait`
starts `Pixel_API_36` unless an emulator runs and waits for the boot, then the app is debugged on it.
First time only: `scripts/emulator.sh --dry-run` lists what is missing (`libpulse0`, the `kvm` group, ...)
with the fixes.

With a phone: connect it to this shell's adb (wireless debugging: `scripts/android_device.sh pair
IP:PAIRING_PORT CODE`, then `scripts/android_device.sh connect IP:PORT`; or USB through usbipd-win:
`scripts/android_device.sh usb`), select it in the VS Code status bar and press F5 with
"fin_chart: Android device (debug; ...)".

Repeat steps 2–5 and step 7 (send the app to the background), then turn off the network (emulator:
extended controls > Cellular / Wi-Fi; phone: airplane mode, which also ends wireless debugging, so use
USB for this step) for step 6.

## 4. Optional long checks (manual)

- **Watchlist of 50 symbols** (SC-005): add symbols until the watchlist has 50 (the symbol search lists
  up to 100); all rows keep changing within a few seconds on one connection, and the not-live indication
  does not appear.
- **One-hour comparison** (SC-002): open BTCUSDT on `15m` and leave it open for an hour; then note the
  OHLC legend of the last few finished candles (long press), open a second browser tab with the same
  chart (a fresh load) and compare: same candles, no gap, no duplicate, same values for finished candles.
