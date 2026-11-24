# Quickstart: Validating Per-Symbol Settings and Remembered Views

Feature: [spec.md](spec.md) · Interfaces: [contracts/per-symbol-settings.md](contracts/per-symbol-settings.md) · Data: [data-model.md](data-model.md)

## Prerequisites

- Branch `007-per-symbol-settings`, with `scripts/install_dev_config.sh` run once.
- Network access to `data-api.binance.vision` and `data-stream.binance.vision` (manual steps only).

## Automated checks

```bash
scripts/check.sh
```

Expected: the analyzer reports zero issues, and every test and the language check pass. The assertion report lists the test
calls that moved to the per-symbol API; check that none of their expectations became weaker.

| What | Where |
| --- | --- |
| `IndicatorSetup` JSON round trip, missing members, wrong version, invalid members | `test/models/indicator_setup_test.dart` |
| `RememberedView` / `ChartKey` JSON and key parsing | `test/models/remembered_view_test.dart` |
| `remember()` / `restore()`: at the newest candle, scrolled back, empty area, missing candle, round trip | `test/widget/chart_viewport_test.dart` |
| Isolated corrupt keys, legacy default, absent vs unreadable `defaultSetup` | `test/data/settings_store_test.dart` |
| Per-symbol isolation (SC-002), copy on open, reset, make default, 200 entries load (SC-003) | `test/state/app_state_test.dart` |
| US1–US3 flows, including a restart with the same mock preferences | `test/widget/app_flow_test.dart` |

## Manual validation (web)

Start the app with `flutter run -d web-server --web-port 8080`, or with the VS Code configuration "Web (no debugging,
reload-safe)", and open http://localhost:8080.

1. **View per chart (US1 scenarios 1 and 3)**
   1. Open BTCUSDT 4h, zoom to about 40 candles and drag about 100 candles back. Note the date of the last candle in view.
   2. Switch to 1d. Expected: the default view (or the 1d view if it was remembered).
   3. Switch back to 4h. Expected: the 40-candle view ending at the noted candle.
   4. Go back to the watchlist, open ETHUSDT, then open BTCUSDT 4h again. Expected: the same view.
2. **At the newest candle (US1 scenario 2)**: on BTCUSDT 15m, zoom to about 40 candles at the newest candle and leave. Wait
   until a new 15m candle has formed, then reopen. Expected: 40 candles ending at the new newest candle.
3. **Reload (US1 scenario 4, FR-009)**: with a scrolled-back view, reload the page with F5. Expected: the same chart and the
   same view.
4. **Indicators per symbol (US2)**
   1. On BTCUSDT add MA 60 and turn on Bollinger Bands. On ETHUSDT remove every MA and turn on RSI.
   2. Switch between them, and between 4h and 1d of BTCUSDT. Expected: each symbol keeps its own indicators, and both
      intervals of BTCUSDT show the same ones.
   3. Reload. Expected: unchanged.
5. **New symbol (US2 scenario 3)**: add a symbol never opened before, for example SOLUSDT, and open it. Expected: the
   default setup. Change it, then open another new symbol. Expected: the default setup again.
6. **Reset (US3 scenarios 1 and 2)**
   1. On BTCUSDT open the indicator sheet and tap "Reset this chart", then Cancel. Expected: nothing changes.
   2. Tap it again and confirm. Expected: the default setup, and the default view at the newest candle. The other
      intervals of BTCUSDT also open in the default view, and ETHUSDT is unchanged.
7. **Make default (US3 scenario 3)**
   1. On ETHUSDT (RSI only), tap "Make default" and confirm.
   2. Open a symbol never opened before. Expected: RSI only.
   3. BTCUSDT and SOLUSDT are unchanged.
8. **Many charts (SC-003)**: open and change charts until about 20 symbols and intervals are remembered (the 200-entry
   timing is covered by the automated test `load() with 200 entries` in `test/state/app_state_test.dart`). Reload.
   Expected: the watchlist and a chart open without a wait that differs from an empty storage.
9. **Language**: switch the language in the watchlist menu. Expected: the new buttons and dialogs appear in the chosen
   language, and the setups and views are unchanged.

## Update from an earlier version (FR-008, SC-004)

1. On `develop` (before this feature), run the app on the web and set a recognizable setup, for example MA 7 and MACD on.
2. Stop the app, check out `007-per-symbol-settings` and run it again on the same port. The same browser profile keeps the
   storage.
3. Expected: every chart opened shows MA 7 and MACD, which is the old setup used as the default.
4. Optional downgrade: check out `develop` again. Expected: it still shows its old setup, because the legacy keys were never
   changed.

## Android (optional)

Repeat steps 1, 4 and 6 on the emulator ("Android emulator (debug)") or a device. Also rotate the device on a remembered
view. Expected: the same number of candles is shown, not the same candle width.
