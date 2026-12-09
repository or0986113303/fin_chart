# Quickstart: Daily Stablecoin Issuance and Redemption

Supplements the automated tests (contract `contracts/stablecoin-pane.md`); nothing here is the only verification.

## Automated

```bash
scripts/test.sh test/models test/indicators test/data test/state   # S, F, A rules
scripts/test.sh test/widget                                         # P, L rules, SC-004 (the timing test may fail here: it runs beside the others)
scripts/test.sh --timing-only                                       # SC-003: the timing tests alone, the run that decides the budget
scripts/integration_test.sh                                         # onchain group: the real service (D10)
scripts/check.sh                                                    # everything
```

## By hand (web build)

1. Start "Web (no debugging, reload-safe)" and open BTCUSDT on `1d`.
2. Indicators → turn on "Stablecoin issuance / redemption": a sub-pane with green (USDT) and blue (USDC) bars appears
   under the chart; the legend names the latest day published for both coins and credits Coin Metrics.
3. Long-press a recent candle: the legend gives that day's `+issued / −redeemed` per coin. Compare one day with the
   Coin Metrics answer saved in `.dev/024-sources/cm-usdc.json`.
4. Switch the form to net change: one signed bar per coin and day.
5. Switch to `1w` (weekly sums), then `1h` (the legend says the values are daily).
6. Open ETHUSDT: off (per symbol). Make default on BTCUSDT, open a new symbol: on.
7. Block `community-api.coinmetrics.io` in DevTools and reload: the candles show, the sub-pane offers a retry; unblock,
   tap retry: the bars show.
