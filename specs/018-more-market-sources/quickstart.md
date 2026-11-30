# Quickstart: More Market Sources (018)

Validation guide; details are in [data-model.md](data-model.md) and [contracts/market-sources.md](contracts/market-sources.md).

## Automated (every scenario)

1. `scripts/check.sh`: analyzer, all tests (parsers on recorded fixtures of every source, listing keys and base coins on
   the recorded catalogs, `foldTrade`, `LiveConnection` subscribe / keep-alive, feeds per market, search, rows, chart,
   alerts in both languages, the 200-entry mixed watchlist timing), language check. Expected: exit 0; the assertion
   report lists only extended tests.
2. `scripts/integration_test.sh` (real services; the owner accepted Bybit, Hyperliquid and Coinbase on 2026-11-29):
   groups `bybit`, `hyperliquid`, `coinbase` on the emulator and in headless Chrome. Expected per source: catalog with
   prices (Bybit spot KASUSDT, Bybit perpetual BTCUSDT, Hyperliquid perpetual BTC, Hyperliquid spot HYPE/USDC, Coinbase
   BTC-USD), candles for all five intervals, a day open, a live price and a live candle within 60 s, and the negative
   control (an unknown symbol is left out and the good symbols still arrive); the browser reaches every service
   cross-origin. Owner data unchanged.

## By hand (supplement only)

1. `flutter run -d web-server --web-port 8080`, open the search, type `KAS`: Bybit spot KASUSDT and the Bybit perpetual
   show (the perpetual with its mark); choose Bybit spot: the row shows the KAS icon with the Bybit mark, a price and a
   change.
2. Add BTCUSDT from Bybit perpetual and BTC-USD from Coinbase next to Binance BTCUSDT: three rows with their own prices;
   a line drawn on one chart is absent on the others.
3. Open the Hyperliquid perpetual BTC chart, switch through all five intervals; turn on Delta: it shows "—".
4. Reload an old link `/#/chart/ETHUSDT?interval=4h`: the Binance spot chart opens.
5. Block `api.bybit.com` in the browser devtools: only Bybit rows show the not-live mark; the search names Bybit with a
   retry.

## Not changed

Stored keys and formats are unchanged; every entry of an earlier version is Binance spot. Binance's requests and
streams are unchanged.
