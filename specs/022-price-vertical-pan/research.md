# Research: Vertical Movement of the Price Pane

**Feature**: `022-price-vertical-pan` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

No `NEEDS CLARIFICATION` remained after the owner's answers of 2026-12-07 (spec "Clarifications"). The decisions below
settle the design questions found while reading the current chart code.

## Current behaviour (read from `develop` at `c33bdd2`)

- `ChartFrame._priceRange()` (`lib/widgets/chart_frame.dart`) fits the price range to the visible candles, overlay
  lines and band edges with 6 % padding, lazily once per frame. `yOf()` / `priceAt()` use it; painting, hit tests,
  placing and moving drawings all go through `CandleChartPainter.frame(size)` (009 research D3).
- `_CandleChartState._onScaleUpdate()` (`lib/widgets/candle_chart.dart`) pans only with `focalPointDelta.dx`; a pinch
  zooms. A drag that starts on the selected drawing moves the drawing instead (`_move`). The `Listener` records
  `_down`, the position where the pointer went down, before the touch slop moves the focal point.
- The price pane is clipped (`canvas.clipRect` over the pane); alert marks outside the pane are skipped. Grid lines and
  the five axis labels are spaced from `frame.lo` to `frame.hi`.
- `CandleFeed` increments `viewResetCount` only when a load completes (`load == true`), not on a catch-up after
  `LiveResumed`; `ChartScreen` adds `_manualResets` ("Reset this chart"). An interval switch is a load.
- The crosshair is the candle under the finger: a vertical line and a horizontal line at that candle's close.

## D1. Where the moved range lives

**Decision**: in `_CandleChartState`, as `PriceRange? _movedRange` (null = fitted). Cleared when `viewResetCount`
changes; never stored.

**Rationale**: the owner chose not to remember it (Q2), so it is view state like the crosshair. A load, an interval
switch and "Reset this chart" already arrive as a `viewResetCount` change; reopening a chart or reloading the web page
creates a new state. Nothing in `AppState` or `SettingsStore` changes.

**Alternatives considered**: a field of `ChartViewport` / `RememberedView` (would be stored with the view, against Q2);
a value in `AppState` (shared state for something only one widget uses, plus notifications on every drag frame).

## D2. Absolute range instead of an offset from the fitted range

**Decision**: the moved state holds the absolute lowest and highest price (`PriceRange(lo, hi)`).

**Rationale**: FR-003 requires the range to stay put during horizontal moves, zooms and live updates. An offset added to
the fitted range would move with every new high or low in view, so the area the user moved to would drift away.

**Alternatives considered**: offset in pixels or in price relative to the fitted range (drifts, see above); a fraction of
the pane height (same drift).

## D3. Gesture: free drag with a 10 px threshold, measured from where the pointer went down

**Decision**: a one-pointer drag that starts in the price pane (its rows, the price axis included) and not on the selected
drawing is a *vertical candidate*. Its vertical distance is `localFocalPoint.dy - _down.dy`. When its absolute value
first exceeds `PricePan.threshold` (10 logical pixels), the drag *activates*: the base range is the range shown at that
moment (fitted or already moved), and from then on the range is the base range moved by the whole vertical distance since
the pointer went down. The horizontal part keeps panning as today in every case. A second pointer (pinch) ends the
vertical part of that gesture; the range stays where it is.

**Rationale**: the owner chose a free drag with a threshold (Q1). Measuring from `_down` makes prices follow the
pointer exactly once active (the candle under the finger at the press stays under the finger); the scale recognizer's
own slop is consumed before `onScaleStart`, so `focalPointDelta` alone would lose up to 18 px. The step at activation
is at most the threshold plus one frame of movement. The threshold is applied per gesture, also in the moved state, so a
sideways swipe never nudges a moved range either.

**Alternatives considered**: direction lock per gesture and the price axis only (rejected by the owner, Q1); summing
`focalPointDelta.dy` (loses the slop, prices lag the finger); no threshold in the moved state (sideways swipes would
creep the range).

## D4. Limits

**Decision**: `movePriceRange(base, dy, paneHeight, maxHigh)` (pure) shifts both ends by `dy · (hi − lo) / paneHeight`
(height unchanged), then clamps the new `lo` to `[min(0, base.lo), max(base.lo, 10 · maxHigh)]`, where `maxHigh` is
the highest high of the loaded candles.

**Rationale**: FR-004. `min(0, base.lo)` keeps a fitted range that already reaches below zero (the 6 % padding of a
tiny price) from jumping when the drag starts; `max(base.lo, …)` does the same at the top. Clamping the shifted range,
not the delta, makes the limit a wall: dragging past it and back moves away from it at once.

**Alternatives considered**: no limits (a fling can lose the candles completely and numbers grow without bound); a limit
in pane heights (does not keep prices non-negative).

## D5. One geometry for painting and gestures

**Decision**: `CandleChartPainter` and `ChartFrame` get an optional `priceRange` (`PriceRange?`); `ChartFrame.lo` /
`hi` return it when set and the fitted range otherwise. `shouldRepaint` compares it. `_CandleChartState._painter()`
passes `_movedRange`, so `_frame()` (hit tests, placing, moving) sees exactly what is painted.

**Rationale**: FR-005 / FR-008 and the 009 rule "never compute prices or times from pixels any other way". Grid lines,
axis labels, drawings, the preview, alert marks and the crosshair all read `frame.lo` / `hi` / `yOf()` already, so none
of them changes. In the moved state the fitted range is not computed at all (`late final`).

**Alternatives considered**: transforming the canvas by a vertical offset (painting and hit tests would diverge; the axis
labels would be wrong).

## D6. The "fit prices" control

**Decision**: an `IconButton` (key `price-fit`, `Icons.vertical_align_center`, tooltip `AppStrings.fitPrices`) placed in
the price pane's bottom-right corner, left of the price axis, shown only in the moved state. Tapping it sets
`_movedRange = null`.

**Rationale**: FR-006 and SC-003 (one tap). The bottom of the axis column holds the lowest axis label, so the button sits
inside the plot area. A tooltip gives screen readers and mouse users the translated name.

**Alternatives considered**: double tap on the price axis (not discoverable; double tap would delay single taps used for
placing drawings); an entry in the indicator sheet (two taps and hidden).

## D7. Interaction with drawings, sub-panes and other gestures

**Decision**:
- A drag that starts on the selected drawing moves the drawing (unchanged); it is never a vertical candidate.
- A drag that starts in a sub-pane or on the time axis is never a vertical candidate (FR-007).
- Placing drawings works through `_frame()` and so in the moved range without change; a pending two-point drawing
  keeps its first point (a moment and a price) while the user moves the pane.
- Mouse wheel zoom, pinch zoom, horizontal pans, live updates and catch-ups keep `_movedRange`.

**Rationale**: spec edge cases and User Story 3; existing behaviour stays as it is.

**Implementation note (T017)**: the User Story 3 tests (`price_pan_flow_test.dart`, group "drawing in the moved
area") passed without any change to drawing code: placing, hit tests and drawing moves already read `_frame()`, which
carries `_movedRange`. The one gesture change beyond the plan: `_CandleChartState` tracks the pointers down
(`_pointersDown`, `_multiPointer`), because the scale recognizer restarts `onScaleStart` with one pointer after the
second one lifts and `_down` then holds the second pointer's position; a gesture that ever had two pointers never moves
prices (G6).

## D8. Crosshair

**Decision**: unchanged (the candle under the finger, horizontal line at its close, clipped when out of range).

**Rationale**: the spec was corrected during planning (User Story 3, scenario 2): the first draft asked for a price label
at the finger, which the chart does not have today and the request does not ask for. The axis labels give the prices of
the empty area.

## D9. Verification

**Decision**:
- Unit tests (`test/widget/price_pan_test.dart`): `movePriceRange()` direction, scale and both limits, a base below zero;
  `PricePan` activation (below / at / above the threshold, both directions), the step at activation.
- `ChartFrame` tests (`test/widget/chart_frame_test.dart`): `priceRange` overrides the fit; `yOf` / `priceAt` round trip.
- Widget tests (`test/widget/price_pan_flow_test.dart`) on `CandleChart` and through the app with `FakeRepository`:
  User Stories 1–3 and the edge cases (range read from the painter's `frame()`), live updates, wheel zoom, interval
  switch, "Reset this chart", both languages of the tooltip.
- SC-004: `test/widget/price_pan_perf_test.dart` (a timing test, so `*_perf_test.dart`: run alone after the others, 018)
  compares, on the same chart of 1 000 candles with indicators and 50 drawings, a frame of a vertical move (moved range)
  with a frame of a horizontal move (fitted range); the vertical move must cost at most 10 % more per frame.

**Rationale**: Constitution II; no new wrapper and no network, so no integration test group.

## D10. Dependencies

No new package. `Icons.vertical_align_center` comes from `material_ui` already in use.
