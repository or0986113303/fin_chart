# Data Model: Icons for Coins and Market Sources (017)

## Market source and market kind (new, `lib/models/market_source.dart`, pure)

- `enum MarketSource { binance }`
  - `id` (String, stable, `binance`), `displayName` (String, shown as is in every language: `Binance`),
    `iconAsset` (String, `assets/sources/binance.svg`).
- `enum MarketKind { spot, perpetual }`; Binance symbols are `spot`. `perpetual` exists for 018 and the texts.
- `({MarketSource source, MarketKind kind}) listingOf(String symbol)` → `(binance, spot)` for every symbol in 017
  (research D7). 018 replaces it when the stored identity gains source and market.

## Coin of a symbol (pure)

- `String? coinOf(String symbol)` = `baseAssetOf(symbol)?.toUpperCase()` (research D5): `BTCUSDT` → `BTC`,
  `1000PEPEUSDT` → `1000PEPE`, `ABC` (no quote suffix) → null.
- `badgeLetters(String symbol)` → the coin, or the symbol when there is no coin, cut to its first 3 user-perceived
  characters, upper case.
- `int badgeColor(String key)` (ARGB) → `IndicatorConfig.palette[fnv1a32(key) % palette.length]`; `key` is the coin, or the
  symbol without a coin. Same key, same colour, on every run and platform.

## Coin icon state (new, `lib/state/coin_icon_feed.dart`)

- `sealed class CoinIconState`: `CoinIconLoading`, `CoinIconReady(String svg)`, `CoinIconMissing`.
- `CoinIconFeed` (ChangeNotifier, app-wide, owned by `FinChartApp`):
  - `CoinIconState stateOf(String coin)` (synchronous; `CoinIconLoading` before the first `ensure`).
  - `void ensure(String coin)`: never awaited by widgets.
    1. ready in memory → nothing;
    2. stored icon (`loadCoinIcon`) → ready, notify;
    3. stored miss younger than 24 h → missing, notify;
    4. otherwise queue a download (at most 4 running; one per coin): success with an SVG ≤ 32 KB that renders
       (`canRender`, research D11) → store, ready; not found, error, not SVG, too large or not rendering → store the
       miss time, missing; notify once per change.
    5. a store write that returns `false` (web storage full, research D12) leaves the in-memory state as decided in
       step 4: the icon is ready (or the coin missing) for this run only.
  - Injectable `CoinIconRepository`, `DateTime Function() now` and `Future<bool> Function(String svg) canRender`
    (default: compile with `flutter_svg`, exception → false).
- State transitions: Loading → Ready | Missing; Missing → Loading again only after 24 h (next `ensure`); Ready is
  final for the run.

## Coin icon repository (new, `lib/data/coin_icon_repository.dart`)

- `abstract class CoinIconRepository { Future<String?> fetchIcon(String coin); }` → the SVG text, or null when the
  service has no icon for the coin (HTTP 404) or the file is not an icon module; throws `MarketDataException` for
  network and other status errors.
- `JsDelivrCoinIconRepository({http.Client? client})`: GET of the pinned web3icons module URL (research D1), then
  `svgFromModule()`; the only new wrapper, covered by the integration group `icons`.
- `String? svgFromModule(String js)` (pure, top-level): the file must be `var <NAME> = '<literal>'` followed by
  `export { <NAME> as default }` and optionally a `//` comment line, nothing else; returns the single-quoted literal
  with the escapes `\n`, `\r`, `\t`, `\'`, `\"`, `\\`, `\/`, `\xHH`, `\uHHHH` and `\u{H...}` decoded; any other
  shape, an unknown escape or an unterminated literal → null.
- `isSvg(String text)`: the text contains an `<svg` root element (checked before storing).

## Stored data (new keys, `SettingsStore`)

| Key | Value | Rules |
| --- | --- | --- |
| `coinIcon.<COIN>` | JSON string `{"v":1,"svg":"<svg ...>"}` | written once per coin after a valid download; unreadable, wrong version or not SVG → treated as absent (downloaded again) |
| `coinIconMisses` | JSON string `{"v":1,"<COIN>":<ms since epoch>}` | the last failure per coin; a success removes the coin; unreadable → empty |

`saveCoinIcon()` / `saveCoinIconMisses()` return `Future<bool>`: `false` when the write throws (caught; research D12).

Nothing else changes: watchlist, groups, setups, views and drawings stay keyed by symbol as before (identity changes
belong to 018).

## Texts (new `AppStrings` members)

- `marketKindSpot`, `marketKindPerpetual` (and the helper `marketKind(MarketKind)` in `AppStrings`).
- `sourceAndKind(String source, String kind)` → `"<source> · <kind>"` placement per language.
- No text for the badge (letters are data) or the source name (shown as is).
