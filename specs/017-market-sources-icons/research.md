# Research: Icons for Coins and Market Sources (017)

All decisions below resolve the plan's open points. D1 and D2 add an external service and a package; the owner
accepted both on 2026-11-28 (project rule: new external connections are confirmed by the owner), knowing that the CDN
sees which coins are requested and that the MIT licence notice ships with the app.

## D1. Coin icon source: web3icons token SVGs through the jsDelivr CDN

- **Decision**: download coin icons of the open source icon set **web3icons** (`@web3icons/core`, MIT licence,
  "background" token variant, file name = upper-case ticker), served by the public jsDelivr CDN from the npm package
  at the **pinned version 4.0.61**:
  `https://cdn.jsdelivr.net/npm/@web3icons/core@4.0.61/dist/svgs/tokens/background/<TICKER>.svg.js`.
- **Variant (changed during T015, 2026-11-29)**: the plan said "branded", which is the coin's mark in its brand colour
  on a transparent ground (Bitcoin: an orange ₿ only). The owner's example and spec US1 show Bitcoin's white "B" on an
  orange circle, which is the "background" variant (the white mark on an orange square, clipped to a circle by the
  avatar). Same 1790 tokens, median about 1.2 KB, 19 above 32 KB. The source icon uses the exchange "background"
  variant for the same reason (`assets/sources/binance.svg`: the yellow mark on black, 646 bytes).
- **Verified in T001 (2026-11-29)**: the npm package ships no plain `.svg` files (`.../BTC.svg` answers 404); each icon
  is an ES module `var <NAME> =\n  '<svg ...>'\n\nexport { <NAME> as default }` (plus a source map comment), so the
  app takes the SVG out of the single-quoted string literal with the pure function `svgFromModule()` (JavaScript
  string escapes decoded; anything else in the file → null, a miss). The GitHub mirror (`cdn.jsdelivr.net/gh/...`)
  with plain SVGs was rejected: the repository exceeds jsDelivr's 50 MB limit for GitHub packages (listing answers
  403), and npm versions are immutable while tags are not. Responses carry `access-control-allow-origin: *` and
  `cache-control: ... immutable`; an unknown ticker answers 404. 1790 branded tokens, median about 1.1 KB, 19 above
  32 KB; `BTC`, `ETH`, `KAS`, `PEPE`, `SOL`, `DOGE`, `USDT` exist (`1000PEPE` does not: a badge). Licence: MIT,
  `Copyright (c) 2024 0xa3k5` (repository file `LICENCE`, shipped as `assets/licenses/web3icons.txt`). The
  integration group `icons` keeps the URL and the module format honest.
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
- **Verified in T002**: `flutter_svg` 2.5.1 locks `vector_graphics` 1.3.1, `vector_graphics_codec` 1.2.0,
  `vector_graphics_compiler` 1.3.7, `path_parsing` 1.1.0 and `cli_util` 0.6.1, and moves the transitive `xml` from
  7.1.0 down to 7.0.1 (the compiler allows `xml <= 7.0.1`; nothing in the project imports `xml` directly). It
  re-exports `vg` and `SvgStringLoader`, and `SvgPicture` has `errorBuilder` (D11).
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
  Verified in T001: `dist/svgs/exchanges/background/binance.svg.js` exists in 4.0.61; its SVG (646 bytes) was taken
  out of the module once and committed as `assets/sources/binance.svg` (the background variant, see D1).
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
  did for paint cost): 200 rows, every row has an avatar; build and scroll with stored icons, also with a service that
  fails every request (SC-002, offline), and five rounds of 200 live price updates, each against the same list
  without a feed (badges only), medians of 9 alternating rounds after a warm-up.
- **Budget (changed in T015 with the owner's approval, 2026-11-29)**: building and scrolling may cost at most 1 ms
  more per row shown (rows on screen after the build; the 200 rows the scroll passes), live updates at most 10 %
  more. A relative 10 % for building and scrolling failed when the timing test ran beside the other test files
  (ratios 1.05–1.10 alone, up to 1.11 in the full run). Findings that led there: replacing the icons with an empty
  box gave ratios 0.95–1.01, so the cost is `flutter_svg` drawing the icons, not the feed; raising the compiled SVG
  cache to 256 entries (`CoinIconFeed.compiledCacheSize`, 200 coins no longer evict each other; on the web the
  compile runs on the UI thread) lowered the ratios from about 1.15 to about 1.07; avatars rebuild only when their
  own coin changes. Measured after the change, full run: about 0.33–0.38 ms per row built, 0.26–0.41 ms per row
  scrolled, live 0.99–1.02. The raster rendering strategy was not used: it rasterizes through an engine future that
  the widget test clock does not complete, so the test would time an empty avatar.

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
