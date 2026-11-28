# Quickstart: MVRV Z-Score Sub-Pane

**Feature**: [spec.md](spec.md) | **Contract**: [contracts/mvrv-pane.md](contracts/mvrv-pane.md)

## Prerequisites

- Branch `012-mvrv-zscore`, `scripts/install_dev_config.sh` run (hooks).
- Web: `flutter run -d web-server --web-port 8080`, opened in a Windows browser. Android: "Android emulator (debug)" or
  "Android device (debug)" in VS Code. Both need internet access to `community-api.coinmetrics.io`.

## Automated checks

```bash
scripts/check.sh                        # analyzer, all tests, language check, reports
scripts/test.sh test/indicators         # mvrvZScore, mvrvForCandles
scripts/test.sh test/data               # parsers, CoinMetricsRepository with MockClient
scripts/test.sh test/state              # MvrvFeed freshness, AppState.setMvrv
scripts/test.sh test/widget             # sheet switch, sub-pane, retry, paint cost
```

Expected: zero analyzer issues, all tests pass; the assertion report lists no changed or removed existing assertion;
the lock file report shows no change (no new package).

## Manual validation

Supplement only (Constitution II): every step is covered by automated tests: `test/indicators/mvrv_test.dart`
(Z-Score, alignment, recorded BTC days), `test/state/mvrv_feed_test.dart`, `test/data/coin_metrics_repository_test.dart`
and `test/widget/app_flow_test.dart`; the real Coin Metrics service (catalog, BTC history and plausible recent
Z-Scores, step 3) runs in the `onchain` group of `scripts/integration_test.sh` (014).

Run on the web and on Android.

1. Open BTCUSDT 1d, open the indicator settings: an "MVRV Z" switch (Traditional Chinese texts around it; English after
   switching the language). Turn it on and close: the sub-pane appears below the others with "MVRV Z" and a value
   within 5 seconds (SC-003); the candles appeared without waiting for it.
2. The BTC sub-pane shows the zero line, a green zone below 0 and, when values near 7 are in view (zoom out to 2017), a
   red zone above 7. Long-press a candle: the legend shows that day's value.
3. Compare one day with a direct calculation: fetch the values request of the contract for `btc`, compute
   `(mc − mc / mvrv) / σ` for a day (σ over all days up to it); the legend shows the same value to two decimals.
4. Switch to 1h: candles of one UTC day share a value, the line steps at 00:00 UTC; switch to 1w: one value per week.
   The newest day (today, UTC) shows "—".
5. Move the pane up and down in the pane order; restart (reload the web page): the setting and order are kept; ETHUSDT
   has MVRV Z off.
6. Turn it on for ETHUSDT: ETH values, the zero line and the lower zone, no zone at 7.
7. Open a symbol whose asset has no data (for example one whose base asset is missing from the catalog): the switch is
   disabled with "Not available for this asset" (or the Traditional Chinese text).
8. Turn off the network, open a chart with MVRV Z on for an asset not loaded yet: the sub-pane says the values are
   unavailable; the candles and other indicators still work. Turn the network on and tap the message: the values appear.
