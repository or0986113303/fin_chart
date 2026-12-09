# Data Model: Adjustable Pane Heights

**Feature**: `028-pane-height-resize` | **Date**: 2026-12-09

## PaneHeights (new, `lib/models/pane_heights.dart`, pure)

The app-wide heights chosen by the user (research D1).

| Field | Type | Rule |
| --- | --- | --- |
| `shares` | `Map<ChartPane, double>` (unmodifiable) | only sub-pane kinds (never `ChartPane.price`); each value in [`subMin`, `subMax`]; absent kind = default share (D2) |

- `PaneHeights.empty`: nothing resized (today's layout).
- Constants: `priceMin = 0.30`, `priceMax = 0.90`, `subMin = 0.08`, `subMax = 0.50` (owner's answer, FR-002).
- `isValid`: no `price` key, every value finite and within [`subMin`, `subMax`].
- `withShown(List<ChartPane> kinds, List<double> shares)` → copy with those kinds set to those shares (D5).
- Value equality (`==`, `hashCode`) over the map.
- JSON: `{"v": 1, "shares": {"rsi": 0.22, "volume": 0.12}}`. `fromJson` returns null when `v` is not 1 or `shares` is
  not a map; an entry with an unknown kind, the `price` kind, a non-number or a value out of range is left out (the other
  entries are kept).

## Pure functions (same file)

| Function | Result | Rule |
| --- | --- | --- |
| `defaultSubShare(int n)` | share of one sub-pane when `n` are shown and none resized | `subPaneShare(n) / n` of today (D2); 0 for `n = 0` |
| `resolveSubShares(List<ChartPane> kinds, PaneHeights h)` | `List<double>` in the order of `kinds` | D3: stored or default, clamped to [8 %, 50 %]; sum > 70 % → the part above 8 % of each scaled so the sum is 70 %; sum < 10 % → raised to 10 % |
| `resizeBorder(List<double> shares, List<bool> isPrice, int border, double delta)` | new `List<double>` | D4: panes `border` and `border + 1` change by `+delta` / `−delta`, `delta` clamped so both stay within their limits; others unchanged; sum unchanged |

`subPaneShare()` moves from `CandleChartPainter` to this file (the painter keeps calling it), so the default rule has one
home.

## PaneLayout (changed, `lib/widgets/candle_chart.dart`)

| Member | Before | After |
| --- | --- | --- |
| constructor | `plotHeight`, `subPaneCount`, `pricePaneIndex` | same plus optional `List<double>? subShares` (length `subPaneCount`; null = defaults) |
| `priceHeight` | `plotHeight × (1 − subPaneShare(n))` | `plotHeight × (1 − sum(subShares))` (equal with defaults) |
| `subHeight` | one height for every sub-pane | removed |
| `subPaneHeight(k)` | — | `plotHeight × subShares[k]` |
| `subPaneTop(k)` | `k × subHeight` above the price pane, after it `priceBottom + …` | prefix sums of the sub-pane heights in the same arrangement |
| `separators` | tops of all panes but the first | unchanged definition |
| `borderAt(double y, {Set<int> upperOnly})` | — | index into `separators` of the separator whose zone (± `borderZone` = 12 px) holds `y`, else null (D6); for an index in `upperOnly` only the 12 px above count (D12: the pane below shows a legend that takes taps) |

## SubPane (changed)

Each subclass names its kind: `SubPane.pane` → `ChartPane` (`VolumePane` → `volume`, `DeltaPane` → `delta`, `RsiPane` →
`rsi`, `MacdPane` → `macd`, `MvrvPane` → `mvrv`, `StablecoinPane` → `stablecoins`).

## CandleChart / CandleChartPainter (changed)

| Member | Purpose |
| --- | --- |
| `CandleChart.paneHeights` (`PaneHeights?`, null = `PaneHeights.empty`) | the app-wide heights (nullable because `PaneHeights.empty` is a `static final`, not a constant usable as a parameter default; changed during implementation) |
| `CandleChart.onPaneHeightsChanged` (`ValueChanged<PaneHeights>?`) | called once when a border drag ends and on a double tap |
| `_CandleChartState._resize` | the running resize: pointer id, border index, press y, shares at the press |
| `_CandleChartState._resizeShares` | the sub-pane shares during the drag (null when none) |
| `_CandleChartState._lastBorderTap` | time and place of the last border tap (D7) |
| `_CandleChartState._hoverBorder` | whether a mouse hovers a border zone (cursor, D8) |
| `CandleChartPainter.subShares` (`List<double>?`) | passed into `PaneLayout` by `frame()` and `paint()` |
| `CandleChartPainter.activeBorder` (`int?`) | the separator painted in `accentColor`, 2 px |
| `CandleChartPainter.accentColor` (`Color`) | the theme's primary colour, for the active border |
| `CandleChartPainter.subPaneShare()` / `mainPaneHeight()` / `subPaneHeight()` (static) | removed: the default rule is `subPaneShare()` / `defaultSubShare()` in `pane_heights.dart` |

## AppState / SettingsStore (changed)

| Member | Rule |
| --- | --- |
| `AppState.paneHeights` | `PaneHeights`, loaded at start (null or unreadable → `empty`) |
| `AppState.setPaneHeights(PaneHeights h)` | invalid → `false`, nothing changes; unchanged → `true`, no notify or write; else update → notify → save |
| `SettingsStore.loadPaneHeights()` / `savePaneHeights()` | key `paneHeights`, versioned JSON above; load returns null when missing or unreadable |

`IndicatorSetup`, `resetSymbol()` and `makeDefault()` do not change (US2 s5).

## Stored data

| Key | Value | Compatibility |
| --- | --- | --- |
| `paneHeights` (new) | `{"v": 1, "shares": {...}}` | missing (earlier versions) → today's layout; earlier versions ignore the key |
