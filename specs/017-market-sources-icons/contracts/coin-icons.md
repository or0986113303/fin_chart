# Contract: Coin Icons and the Source Display (017)

## External service (the only new network access)

| Item | Value |
| --- | --- |
| Request | `GET https://cdn.jsdelivr.net/npm/@web3icons/core@4.0.61/dist/svgs/tokens/background/<COIN>.svg.js` |
| Auth | none |
| Response | ES module holding the SVG as a single-quoted string (`svgFromModule()`; another shape → miss) |
| Success | 200, module SVG text (`<svg` root) ≤ 32 KB that renders with `flutter_svg` → stored as `coinIcon.<COIN>` |
| No icon | 404 → miss (retry after 24 h) |
| Other errors | network error, other status, not SVG, > 32 KB, does not render → miss (retry after 24 h) |
| Store write fails | (web storage full) icon or miss kept in memory for this run only; no error shown |
| Parallel requests | at most 4; at most one per coin |
| Web | must load from the browser (cross-origin access); verified by integration group `icons` on the web |

## UI

| Place | Widget | Size | Keys / semantics |
| --- | --- | --- | --- |
| Watchlist row | `CoinAvatar` as `leading` | 40 px | `avatar-<SYMBOL>`; avatar semantics `"Binance"` only (the row title reads the symbol) |
| Search result | `CoinAvatar` as `leading` | 32 px | `search-avatar-<SYMBOL>`; avatar semantics `"Binance"` only |
| Chart page title | `CoinAvatar` + symbol + `chart-source` text | 28 px | `chart-source` text = `sourceAndKind("Binance", marketKind(spot))`; one merged semantics node `"<SYMBOL>, Binance, <kind>"` |

Badge letters and the coin picture are never in semantics (`ExcludeSemantics`); each row reads the symbol once.

`CoinAvatar` = the coin icon (`CoinIconReady`) or the fallback badge (any other state), clipped to a circle, plus the
source icon overlaid at the bottom-right corner at 40 % of the size with a ring of the scaffold background colour
(4 % of the size on each side, so the mark with its ring is 48 %, inside the avatar box; `showSource: true` in the
watchlist and search, off in the chart title; keys `coin-source`, `coin-source-icon`). Its size never changes when
the state changes.

Fallback badge: circle in `badgeColor(key)`, `badgeLetters(symbol)` in black or white by luminance, font scaled to the
size (3 letters fit).

## Texts

| Member | zh-Hant | en |
| --- | --- | --- |
| `marketKindSpot` | Traditional Chinese for "spot" | `Spot` |
| `marketKindPerpetual` | Traditional Chinese for "perpetual futures" | `Perpetual` |
| `sourceAndKind(source, kind)` | `<source> · <kind>` | `<source> · <kind>` |
| `chartTitleSemantics(symbol, source, kind)` (added in T026: the title's one semantics label) | `<symbol>`, `<source>`, `<kind>` joined by the full-width comma | `<symbol>, <source>, <kind>` |

The chart title keys: `chart-title` (the merged semantics node), `chart-avatar`, `chart-source` (the source line text),
`chart-source-icon` (14 px, clipped to a circle).

Source names (`Binance`) and symbols are never translated.
