# Research: Icons for Coins and Market Sources (017)

All decisions below resolve the plan's open points. D1 and D2 add an external service and a package; the owner
accepted both on 2026-11-28 (project rule: new external connections are confirmed by the owner), knowing that the CDN
sees which coins are requested and that the MIT licence notice ships with the app.

## D1. Coin icon source: web3icons token SVGs through the jsDelivr CDN

- **Decision**: download coin icons as SVG files of the open source icon set **web3icons** (`@web3icons/core`, MIT
  licence, "branded" token variant, file name = upper-case ticker, e.g. `tokens/branded/BTC.svg`), served by the public
  jsDelivr CDN from the npm package at a **pinned version**:
  `https://cdn.jsdelivr.net/npm/@web3icons/core@<version>/dist/svgs/tokens/branded/<TICKER>.svg`. The exact version and
  path are fixed in T-setup after checking the package listing; the integration group `icons` keeps them honest.
- **Rationale**:
  - Licence: MIT, commercial use allowed, no visible credit required; the licence notice is shipped with the app
    (`LicenseRegistry`, shown by the Material licence page).
  - No key, no account; jsDelivr serves npm files with open cross-origin headers, so the web build can load them
    (the 015 lesson: a missing CORS header breaks the web build only).
  - Coverage: thousands of tokens, actively maintained, including newer coins such as KAS (the Kaspa token icon is
    listed by third-party mirrors of the set).
  - A pinned version never changes under the app; a later version is a deliberate update.
- **Alternatives considered**:
  - `cryptocurrency-icons` (spothq, CC0, PNG in 32 / 128 px via jsDelivr): no new package needed (PNG), but about 480
    coins, no new icons accepted for years, KAS not found. Rejected for coverage; kept as the fallback plan if the
    owner rejects a new package (D2).
  - CoinGecko image URLs: needs a coin-id mapping and, for its API, a key; terms restrict reuse. Rejected.
  - CoinCap asset URLs: the CoinCap API it belonged to was retired; terms unclear. Rejected.
  - Binance's own image CDN: undocumented, no terms for third-party use. Rejected.
  - Bundling icons in the app: rejected by the owner (clarification Q3).

## D2. Rendering SVG: add `flutter_svg`

- **Decision**: add the package `flutter_svg` (Constitution IV) to draw the downloaded SVG text
  (`SvgPicture.string`) and the bundled source icons (`SvgPicture.asset`).
- **Rationale**: Flutter cannot draw SVG by itself; `flutter_svg` is the de facto standard, pure Dart (no platform
  code, so `flutter test` reaches it and no new integration wrapper is needed), works on Android and the web, and
  parses into a cached picture, so 200 rows of the same coin parse once.
- **Alternatives considered**: PNG icons (D1 alternative, fewer coins); converting SVG to PNG on a server (no such
  public service without terms); writing an SVG subset parser (too large, error-prone).

## D3. Storing icons on the device: `SharedPreferences`

- **Decision**: keep each downloaded icon as text under the key `coinIcon.<COIN>` (`{"v":1,"svg":"..."}`) and the
  failed coins in one key `coinIconMisses` (`{"v":1,"<COIN>":<ms of the last failure>}`). An SVG larger than 32 KB is
  refused (treated as a miss), which bounds 200 coins to a few MB at most; typical icons are 1–5 KB.
- **Rationale**: works the same on Android and the web (localStorage), needs no file access package, follows the
  existing `SettingsStore` pattern (versioned JSON, unreadable → null).
- **Alternatives considered**: files via `path_provider` (another package, nothing on the web); the browser HTTP cache
  only (not under the app's control, gone in private windows, nothing on Android). Rejected.

## D4. `CoinIconFeed`: one app-wide loader, never awaited

- **Decision**: a `ChangeNotifier` owned by `FinChartApp` (like `MvrvFeed`): `stateOf(coin)` → sealed `CoinIconState`
  (`CoinIconLoading`, `CoinIconReady(svg)`, `CoinIconMissing`); `ensure(coin)` loads from the store, else downloads;
  one download per coin at a time, at most 4 in parallel; a miss is not retried before 24 h after it (spec FR-004);
  injectable `now` and repository for tests. Widgets call `ensure()` from `initState` / `didUpdateWidget` and never
  wait: they show the fallback badge until the state is ready.
- **Rationale**: SC-003 (each coin requested once) and FR-005 (no delay) need one shared owner; the `MvrvFeed` pattern
  is proven in this codebase.
- **Alternatives considered**: per-widget downloads (duplicate requests in a 200-row list); a global static cache
  (not injectable, hard to test).

## D5. Base coin of a symbol

- **Decision**: reuse `baseAssetOf(symbol)` (012) and upper-case it (`btcusdt` → `BTC`). A symbol without a known quote
  suffix has no coin: no download, the badge shows the symbol's first letters.
- **Rationale**: one rule for MVRV and icons; 018 will extend the quote list (USD, USDC, Hyperliquid names) in one
  place.
- **Alternatives considered**: a second suffix table for icons (two rules drifting apart).

## D6. Fallback badge

- **Decision**: a filled circle with up to 3 upper-case letters of the coin (or symbol), its colour chosen from
  `IndicatorConfig.palette` by a stable FNV-1a hash of the coin, the text black or white by luminance (the 013
  `labelTextOn()` rule moved to `textColorOn()` in `lib/util/contrast.dart`, which `labelTextOn()` then calls); the
  colour is the palette's ARGB `int`, so the model stays pure Dart. The badge is the loading, missing and error state alike.
- **Rationale**: FR-003 (same coin, same colour, readable on the dark theme); stable across runs, unlike
  `String.hashCode`.

## D7. Market source and market kind

- **Decision**: `lib/models/market_source.dart`: `enum MarketSource { binance }` (id, display name, asset path of its
  icon) and `enum MarketKind { spot, perpetual }`; `listingOf(symbol)` returns `(MarketSource.binance, MarketKind.spot)`
  for every symbol until 018 changes the symbol identity. Display texts: source names as is (`MarketSource.displayName`,
  not in `AppStrings`), market kinds via `AppStrings.marketKind(kind)` (`marketKindSpot`, `marketKindPerpetual`).
- **Rationale**: FR-006–FR-008 with one source; 018 adds enum values and changes only `listingOf()` and the stored
  identity.
- **Alternatives considered**: putting the source into `AppState` now (premature: storage keys change in 018).

## D8. Source icons shipped with the app

- **Decision**: `assets/sources/binance.svg` from web3icons' exchange icons (MIT, same licence notice), declared in
  `pubspec.yaml`. If the set lacks an exchange, a lettered badge in the exchange's colour is used instead.
- **Rationale**: few files, needed at first start (spec assumption); same licence and renderer as the coin icons.

## D9. Placement and size

- **Decision**: one widget `CoinAvatar(symbol, size)` used as the `leading` of watchlist rows (40 px) and search
  results (32 px) and in the chart page title (28 px). The source icon is overlaid on its bottom-right corner at 40 %
  of the size, with a ring of the scaffold background colour (clarification). The chart page title becomes the avatar,
  then a column of the symbol and `"<source> · <market kind>"` (key `chart-source`); semantics read
  `"<symbol>, <source>, <market kind>"`.
- **Rationale**: FR-001, FR-006, FR-007; a fixed size keeps rows from moving when the icon arrives (US1 scenario 4).

## D10. Tests and the new wrapper

- **Decision**: `CoinIconRepository` (interface) with `JsDelivrCoinIconRepository` (real HTTP) is the only new code
  `flutter test` cannot reach; it gets the integration group `icons` (device and web): BTC downloads and parses as
  SVG, an unknown ticker is a miss, the web run proves the cross-origin access. Everything else runs with
  `FakeCoinIconRepository` in unit and widget tests: feed (once per coin, 4 in parallel, 24 h retry, size limit,
  an SVG that does not render (D11), a failing store write (D12), store round trip, offline start), the default
  `canRender` (`flutter_svg` is pure Dart, so `flutter test` reaches it: a valid SVG passes, a malformed one fails),
  badge colour and letters, widget placement and semantics in both languages (each part read once, D13), the
  licence notice in `LicenseRegistry`, and the timing in `test/widget/watchlist_icons_perf_test.dart` (as 012 / 013
  did for paint cost): 200 rows, every row has an avatar; build and scroll with icons, build with stored icons and a
  failing service (SC-002, offline) and a round of 200 live price updates, each within 10 % of the same list without
  icons (SC-001, SC-002).

## D11. An icon is stored only when it renders (from the legacy design)

- **Decision**: a download is accepted only when it is SVG (`<svg` root), at most 32 KB **and** parses with the
  renderer. `CoinIconFeed` takes an injectable `Future<bool> Function(String svg) canRender`; the default compiles the
  text with `flutter_svg` (`vg.loadPicture(SvgStringLoader(svg), null)`, the picture disposed at once; any exception →
  false; the exact call is confirmed against the pinned `flutter_svg` version in the setup task). A download that does
  not render is a miss like any other failure (stored miss time, retried after 24 h). A stored icon that fails to draw
  later (`SvgPicture.errorBuilder`) shows the badge for that row and is not removed.
- **Rationale**: an SVG using features `flutter_svg` does not support would otherwise be stored and fail in every row on
  every run, with no retry path.
- **Alternatives considered**: checking element names against a hand-written allow list (drifts from the renderer);
  rendering once in the widget and deleting the stored value on failure (the store would be written from a build).

## D12. A storage write that fails (from the legacy design)

- **Decision**: `SettingsStore.saveCoinIcon()` and `saveCoinIconMisses()` catch every exception and return `false`
  (web localStorage is about 5 MB for the whole app and throws `QuotaExceededError` when full). The feed keeps the icon
  `CoinIconReady` in memory for this run (a miss: `CoinIconMissing` in memory); it never retries the write in the
  same run and never stops on it.
- **Rationale**: the app must keep working when the browser storage is full; other settings writes are unaffected
  because icons never replace them.
- **Alternatives considered**: evicting old icons to make room (needs usage tracking; 200 coins of typical 1–5 KB fit
  well below the limit); reporting the failure in the UI (nothing the user can act on).

## D13. Screen readers read each part once (from the legacy design)

- **Decision**: `CoinAvatar` excludes its picture and the badge letters from semantics (`ExcludeSemantics`) and
  exposes only the source name (`Semantics(label: source.displayName)`), because the row title already reads the symbol.
  In the chart page title, the avatar, the symbol and the `chart-source` line are merged into one node whose label is
  `"<SYMBOL>, <source>, <market kind>"`. A widget test asserts that the badge letters (e.g. `BTC`) never appear as a
  separate semantics label and that the symbol is read once per row.
- **Rationale**: spec US1 / US2 ask for the source name and kind to be read, not the badge; reading `BTC` and `BTCUSDT`
  one after the other is noise.

## D14. The alerts screen keeps its rows unchanged

- **Decision**: the alerts list (`AlertsScreen`) shows no avatar in 017.
- **Rationale**: the spec does not ask for it (open item of the legacy design); it can follow later as a small change.
