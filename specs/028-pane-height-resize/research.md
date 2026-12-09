# Research: Adjustable Pane Heights

**Feature**: `028-pane-height-resize` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md)

No `NEEDS CLARIFICATION` remained in the Technical Context; the decisions below settle the open design questions.

## D1. What is stored: a share per sub-pane kind

- **Decision**: one app-wide `PaneHeights` value: a map from sub-pane kind (`ChartPane` other than `price`) to its share
  of the plot height, holding only kinds the user resized. The price pane is never stored; it takes `1 − sum` of the
  shown sub-panes.
- **Rationale**: the owner chose app-wide heights (Clarifications). Charts show different sets of sub-panes in different
  orders, so a per-position list cannot be shared; a share per kind applies to any chart. Shares, not pixels, keep the
  proportions on every screen height (FR-005).
- **Alternatives considered**: one share for "all sub-panes" plus equal splits (cannot give RSI more room than volume,
  which is the point of the request); pixels (break on rotation); storing the price pane too (over-determined: the
  shares would have to sum to one on every chart).

## D2. Default share of a kind never resized

- **Decision**: a kind without a stored share takes today's equal share for the number of sub-panes shown,
  `subPaneShare(n) / n` (30 % for one, 25 % each for two, 50 % / n from two on).
- **Rationale**: FR-010 / SC-004: with nothing stored, every chart is exactly today's layout, so the existing layout
  tests stay valid unchanged.
- **Alternatives considered**: a fixed default per kind (for example 15 %): changes today's layout for every user.

## D3. Resolving the shares of one chart (limits and scaling)

- **Decision**: a pure `resolveSubShares(kinds, heights)` gives the shown sub-panes' shares in display order:
  1. each kind its stored share or the D2 default, clamped to [8 %, 50 %];
  2. if the sum exceeds 70 % (the price pane would fall under 30 %), the part of each share above 8 % is scaled by the
     same factor `(0.70 − n × 0.08) / (sum − n × 0.08)`, so the sum is exactly 70 % and no share goes below 8 % (six
     sub-panes at 8 % take only 48 %, so the factor is always positive);
  3. if the sum is under 10 % (one sub-pane at 8 %: the price pane would exceed 90 %), it is raised to 10 %.
  The stored value is never changed by resolving (FR-011).
  (Corrected during implementation, before any code: the first draft scaled whole shares by `0.70 / sum`, which takes
  a share of 8 % below its limit when another share is large, for example 50 %, 50 %, 8 %.)
- **Rationale**: limits of the owner's answer; proportional scaling keeps the user's relative choice when another
  chart shows more enlarged sub-panes than fit.
- **Alternatives considered**: refusing to show a sub-pane that does not fit (surprising); clamping the last pane only
  (punishes whichever pane comes last).

## D4. A border drag is a pure function of the starting shares

- **Decision**: `resizeBorder(shares, border, delta)` takes the shares of every shown pane in display order (price pane
  included), the border index (between pane `border` and `border + 1`) and the vertical movement as a share of the plot
  height since the press; it moves the border by `delta` clamped so that both neighbours stay within their limits
  (price 30 %–90 %, sub-pane 8 %–50 %) and returns the new shares. It always starts from the shares at the press, so
  a fast drag lands where the finger is (edge case) and the sum stays exactly one (SC-002).
- **Rationale**: testable without widgets (Constitution II); only the two neighbours change (FR-001).
- **Alternatives considered**: applying per-frame deltas (rounding drifts, and limits would lose the finger's position).

## D5. What is saved after a drag

- **Decision**: when the finger lifts, the shown sub-panes' shares as displayed become their kinds' stored shares
  (`PaneHeights.withShown(kinds, shares)`), so the chart keeps exactly what the user sees; kinds not shown keep theirs.
  Nothing is written during the drag.
- **Rationale**: if a chart was scaled (D3 step 2), saving only the two dragged panes would let the untouched panes jump
  after the lift. One write per drag, like the view (`onViewChanged`) of 007.
- **Alternatives considered**: saving every frame (needless writes); saving only the two neighbours (the jump above).

## D6. The gesture: pointer events, not the scale recognizer

- **Decision**: the border zone is 12 px above and below each separator, across the full width (price axis included).
  `_CandleChartState._onPointerDown` decides it: a first pointer going down in a zone starts a resize owned by that
  pointer id; `onPointerMove` of that pointer drives `resizeBorder()`; up or cancel ends it and reports the shares. While
  a resize runs (and for the press that started it), the tap, scale (pan, zoom, price range move, drawing move) and long
  press handlers return at once. A second pointer is ignored by the resize and, as its gesture belongs to the resize,
  starts no zoom.
- **Rationale**: the chart's single `GestureDetector` would otherwise have to win an arena against itself; the
  `Listener` already sees every pointer first (022 tracks pointers the same way). Following one pointer id gives the
  "first finger only" edge case for free. 24 px meets FR-003.
- **Alternatives considered**: a separate draggable widget per border in the `Stack` (its own arena entry: a vertical
  drag recognizer would compete with the chart's scale recognizer and lose horizontal slop cases; legends over borders
  complicate it); a larger zone (eats into short sub-panes: 8 % of a 500 px plot is 40 px).

## D7. Double tap to reset without delaying single taps

- **Decision**: detected from pointer events: a press in a border zone that lifts without leaving the touch slop counts
  as a border tap; a second border tap within `kDoubleTapTimeout` (300 ms) and `kDoubleTapSlop` (100 px) of the first
  resets the heights (`PaneHeights.empty`). No `onDoubleTap` on the chart's `GestureDetector`. The interval is measured
  between the two lifts with the pointer events' `timeStamp`, so no timer is needed. To tell a tap from a drag, the
  border starts following the pointer only once it has moved more than `kTouchSlop` from the press, and then by the
  whole distance from the press (as 022's `PricePan`); a finger that jitters on a tap changes no height. (Added during
  implementation of US3: the first version followed the pointer from the first pixel.)
- **Rationale**: `onDoubleTap` on the chart would make every single tap (drawing tools, selection) wait 300 ms.
- **Alternatives considered**: a menu item in the indicator sheet (owner asked for no settings sheet in scope; can be
  added later).

## D8. Feedback while resizing

- **Decision**: the pressed border is painted in the theme's primary colour, 2 px wide (`CandleChartPainter.activeBorder`);
  with a mouse, hovering a zone shows `SystemMouseCursors.resizeRow` (a `MouseRegion` around the chart whose cursor
  follows the hover position already tracked by `onPointerHover`). No new text: the chart canvas has no semantics nodes
  today, so FR-012 adds nothing.
- **Rationale**: FR-003 asks for a visible change while pressed and a resize cursor with a mouse.
- **Alternatives considered**: a permanent grip mark on every border (clutter on every chart).

## D9. Where the heights live

- **Decision**: `AppState.paneHeights` / `setPaneHeights()` (key `paneHeights`, versioned JSON), passed by
  `ChartScreen._buildChart()` as `CandleChart.paneHeights` with `onPaneHeightsChanged`. Each `SubPane` subclass names
  its kind (`SubPane.pane`), so `CandleChart` knows which shares to use. `IndicatorSetup` is unchanged, so "Reset this
  chart" and "Make default" leave the heights (US2 s5).
- **Rationale**: the app-wide pattern of 023 / 025 (`moonPhases`, `dateLines`).
- **Alternatives considered**: a list of kinds passed next to `subPanes` (two lists that must agree).

## D10. Layout with unequal sub-panes

- **Decision**: `PaneLayout` takes the resolved sub-pane shares (optional; absent = D2 defaults) and gives
  `subPaneHeight(k)`, `subPaneTop(k)` by prefix sums, `priceHeight = plotHeight × (1 − sum)`; `separators` as today.
  The painter's per-sub-pane loop uses `subPaneHeight(k)`. The `subHeight` getter (one height for all) is removed; its
  two uses in `price_pan_flow_test.dart` (a gesture position, not an assertion) move to `subPaneHeight(0)`, the same
  value with equal shares.
- **Rationale**: one layout object for legends, painting and gestures (architecture "Layout separate from painting").

## D11. Performance

- **Decision**: a resize frame rebuilds the chart as a pan frame does (setState with new shares); the painter repaints.
  `pane_resize_perf_test.dart` compares a border-drag frame with a horizontal-pan frame on 1 000 candles, indicators,
  two sub-panes and 50 drawings: at most 1.1× (SC-003), run alone like the other timing tests.

## D12. A tappable legend inside a border zone

- **Decision**: when the pane below a separator is a sub-pane whose legend takes taps (MVRV or stablecoin retry, 012 /
  024 `legendTakesTaps`), that separator's zone is only the 12 px above it; the legend at the top of the pane keeps its
  taps, and a double tap on the retry never resets the heights.
- **Rationale**: the legend starts 2 px below the separator, inside the lower half of the zone; the state is rare (data
  unavailable) and the upper half still gives a 12 px target for that border. Found by the legacy design (Open Items).
- **Alternatives considered**: moving the legend down (changes 012 / 024 layouts and their tests); letting the border
  win (the retry becomes unreachable with a finger).
