# Quickstart: Icons for Coins and Market Sources (017)

Validation guide; details are in [data-model.md](data-model.md) and [contracts/coin-icons.md](contracts/coin-icons.md).

## Automated (every scenario)

1. `scripts/check.sh`: analyzer, all tests (feed, store, badge, widgets in both languages, 200-row timing), language
   check. Expected: exit 0, assertion report "none changed".
2. `scripts/integration_test.sh` (real services; the owner accepted the icon service on 2026-11-28, research D1, so it
   runs without asking again): group `icons` on the emulator and in headless
   Chrome. Expected: BTC downloads as SVG, an unknown ticker is a miss, the browser loads the icon cross-origin.

## By hand (supplement only)

1. `flutter run -d web-server --web-port 8080`, open the watchlist: BTCUSDT and ETHUSDT show their icons with the small
   Binance mark at the bottom-right; a coin without an icon shows a coloured letter badge.
2. Open BTCUSDT: the title shows the avatar, `BTCUSDT` and `Binance · <spot>` in the interface language; switch the
   language: only the market kind changes.
3. Reload with the network off (browser devtools): the icons seen before still show; prices fail as before.

## Not changed

Existing watchlists, setups, views, drawings and alerts are untouched (no key changes); existing tests need no
change except the chart title finders, if any test reads the title text directly.
