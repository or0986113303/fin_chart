# Quickstart: Holder Supply Sub-pane

**Feature**: `029-wallet-count-pane` | **Date**: 2026-12-09

Every behaviour is covered by automated tests on recorded answers; the walk-through only supplements them. Mind the
source's limit of 15 requests a day per address.

## Automated verification

```bash
scripts/test.sh test/data/bgeometrics_repository_test.dart   # parsing on recorded answers (V1-V3), requests, errors, 429
scripts/test.sh test/models/holder_supply_test.dart          # HolderSeries JSON, merge, HolderCoin support
scripts/test.sh test/indicators/holder_supply_test.dart      # alignment (A1-A3), axis range
scripts/test.sh test/state/holders_feed_test.dart            # lazy loads, storage, refresh rule, budget (L3, L4)
scripts/test.sh test/widget/holders_pane_test.dart           # painting and legend (V4, A4, L1, L2, L5)
scripts/test.sh test/widget/holders_flow_test.dart           # switch, forms, coins, markets, order (P1-P4)
scripts/integration_test.sh --web-only                       # group holders: one real request (research D9)
scripts/check.sh
```

## Walk-through (web)

1. Open BTCUSDT, indicators → turn on the holder switch: two lines (more / less than one year) and the BGeometrics
   credit; the legend names yesterday.
2. Switch the form to holding amount: five lines.
3. Open ETHUSDT with the switch on: two lines, the legend names a day about a week ago; the amount form is disabled.
4. Open a SOL chart: the switch is disabled with the note.
5. Restart: the lines appear without a new request while the stored days are current or within an hour of the last
   try (the browser's network panel shows none); when the source is late, one request at most an hour after it.
