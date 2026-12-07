# Feature Specification: Vertical Movement of the Price Pane

**Feature Branch**: `022-price-vertical-pan`

**Created**: 2026-12-07

**Status**: Implemented

**Input**: User description: "The chart can be moved up or down into ranges that have not been drawn yet (the price pane is enough)." First of four requests given together (moon phase marks, vertical date lines, this one, daily USDT / USDC issuance and redemption); the owner chose to split them into separate features and start with this one.

## Background

Today the price pane always fits its price range to the candles in view (with a small margin). A drag only moves the chart
left and right. The user cannot look at, or draw in, prices above or below the candles in view: for example a target far
above the all-time high, or a support level far below the current candles, cannot be placed with a horizontal line,
because no point of the pane reaches that price.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Move the price pane up or down (Priority: P1)

A user looking at a chart drags the price pane up or down. The prices follow the finger (or mouse): dragging down shows
higher prices that no candle reaches, dragging up shows lower prices. The price axis, its labels and the grid continue
into the empty area, so the user can read every price shown there.

**Why this priority**: it is the request itself; without it nothing above or below the candles can be seen.

**Independent Test**: open a chart, drag the price pane down by half its height; the price axis now shows prices above
the highest visible candle, and the candles have moved down by the same distance.

**Acceptance Scenarios**:

1. **Given** a chart fitted to its candles, **When** the user drags the price pane down by a distance d, **Then** every
   candle moves down by d, the axis shows the higher prices above them, and the left / right position of the chart is
   unchanged when the drag was straight down.
2. **Given** a chart fitted to its candles, **When** the user drags the price pane up, **Then** lower prices appear below
   the candles, but never prices below zero.
3. **Given** a chart moved vertically, **When** the user drags left or right, pinches or scrolls the mouse wheel, **Then**
   the chart moves or zooms in time as before and the price range stays where the user left it.
4. **Given** a chart moved vertically, **When** a live update changes the newest candle, **Then** the price range stays
   where the user left it, even when the candle leaves the visible range.
5. **Given** a chart with sub-panes, **When** the user moves the price pane vertically, **Then** the sub-panes keep their
   own ranges; a vertical drag that starts in a sub-pane does not move any price range.
6. **Given** a fitted chart, **When** the user drags mostly sideways and the vertical movement stays within the
   threshold, **Then** the chart only moves in time and stays fitted.

---

### User Story 2 - Return to the fitted range (Priority: P1)

After moving the price pane, the user wants the usual view back: the price range fitted to the candles in view.

**Why this priority**: without a way back, a moved chart stays off its candles; the two stories together are the minimum.

**Independent Test**: move the price pane, then use the "fit prices" control; the range is fitted to the visible candles
again and the control disappears.

**Acceptance Scenarios**:

1. **Given** a chart moved vertically, **When** it is shown, **Then** a "fit prices" control is visible near the price
   axis; **Given** a fitted chart, **Then** the control is not shown.
2. **Given** a chart moved vertically, **When** the user activates "fit prices", **Then** the price range is fitted to the
   candles in view and follows later horizontal moves and live updates again.
3. **Given** a chart moved vertically, **When** the user switches the interval, confirms "Reset this chart", or opens the
   chart again (also after a page reload on the web), **Then** the chart starts fitted.

---

### User Story 3 - Draw and read in the new area (Priority: P2)

With the price pane moved, the user places a horizontal line, trend line, Fibonacci retracement or text note above or
below every candle, reads the prices there on the price axis, and moves existing drawings into that area.

**Why this priority**: the main reason to show undrawn prices; it relies on the drawing tools that already exist.

**Independent Test**: move the price pane down, choose the horizontal line tool and tap above every candle; the line is
stored at the price shown by the axis at that height, and stays at that price after "fit prices" (then outside the
fitted view or not, as its price dictates).

**Acceptance Scenarios**:

1. **Given** a chart moved down, **When** the user places a drawing above every candle, **Then** it is stored with the
   price the axis shows at that point (snapped as today).
2. **Given** a chart moved vertically, **When** the user long-presses for the crosshair, **Then** it works as today (at
   the candle under the finger, its horizontal line at that candle's close, hidden when the close is out of the range);
   the prices of the empty area are read from the price axis labels.
3. **Given** a selected drawing, **When** the user drags it into the empty area, **Then** it moves there and is stored as
   with any other move.
4. **Given** alerts on lines placed in the new area, **Then** they work as any other alert (the price range plays no
   part in alerts).

### Edge Cases

- A drag that is mostly horizontal with a little vertical drift should not move the price range by accident.
- A drag that starts on a selected drawing moves the drawing, as today, not the price range.
- A drawing tool waiting for its second point: a drag still moves the chart as today, now also vertically.
- Very small prices (e.g. 0.00001234): the range moves and stops at zero like any other; the axis keeps enough decimals
  as it does for the fitted range (formatting unchanged, covered by the existing `formatPrice()` tests).
- Dragging up stops when the bottom edge reaches zero (or where it already was, when the fitted margin of very small
  prices reaches below zero; FR-004).
- Dragging down far: the range stops when its bottom edge reaches 10 times the highest high of the loaded candles
  (FR-004).
- A chart with no candles: nothing to move, the "no data" text is shown as today.
- Loading a new interval while moved: the chart starts fitted on the new candles.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The price pane MUST have two states: *fitted* (today's behaviour: the range fits the visible candles,
  overlay lines and bands) and *moved* (a range chosen by the user, kept fixed).
- **FR-002**: A drag on the price pane whose vertical movement passes a small threshold MUST move the price range by the
  drag's vertical distance (prices follow the pointer) and put the pane in the moved state; the horizontal part of the
  drag MUST keep moving the chart in time as today. The range's height (price per pixel) MUST NOT change while moving.
- **FR-003**: In the moved state, horizontal drags, pinches, mouse wheel zoom, live updates and the catch-up after a
  reconnect MUST NOT change the price range (a load of candles resets it, FR-009).
- **FR-004**: Moving MUST NOT bring the range's lowest price below zero, and MUST NOT bring it above 10 times the highest
  high of the loaded candles. When the range shown at the start of a move is already outside a limit (a fitted range
  of very small prices whose margin reaches below zero), that range's lowest price is the limit on that side instead,
  so the range never jumps when the move starts.
- **FR-005**: The price axis labels, the grid lines, the crosshair, drawings and alert marks MUST be placed with the
  moved range exactly as with the fitted one (one price-to-position mapping for painting and gestures).
- **FR-006**: In the moved state a "fit prices" control MUST be shown near the price axis; activating it MUST return the
  pane to the fitted state. The control MUST have a translated label for screen readers in both languages.
- **FR-007**: The sub-panes MUST keep their own ranges and behaviour.
- **FR-008**: Drawing placement, selection, moves of drawings and their hit tests MUST work at every price of the moved
  range, including prices no candle reaches.
- **FR-009**: Switching the interval, "Reset this chart" and loading a chart MUST start fitted. The moved range MUST NOT
  be stored: the remembered view keeps only its horizontal part, and stored data is unchanged.
- **FR-010**: Interaction MUST stay smooth: a frame of a vertical move MUST cost at most 10 % more than a frame of a
  horizontal move of the same chart today (SC-004).

### Key Entities

- **Price range state** of a chart: fitted, or moved with a lowest and a highest visible price. Held only while the
  chart is shown; never stored.

## Clarifications

### Session 2026-12-07

- Q: Which gesture moves the price pane vertically? → A: a free drag on the price pane; once its vertical movement
  passes a small threshold (about 10 logical pixels) it moves both vertically and horizontally (no direction lock, not
  limited to the price axis).
- Q: Is the moved range remembered? → A: no; every load, interval switch, reset and reopen starts fitted.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From a fitted chart, a user reaches a price one whole visible price range above the highest visible candle
  and places a horizontal line there with one vertical drag plus the placement tap.
- **SC-002**: A drawing placed in the moved area is stored at the price shown on the axis at the tap (within the
  snapping of today).
- **SC-003**: Returning to the fitted range takes one tap.
- **SC-004**: Moving the price pane vertically costs no more than 10 % more per frame than a horizontal move of the same
  chart today.
- **SC-005**: A drag that ends within the vertical threshold leaves the price range fitted in 100 % of the tests.

## Assumptions

- Only the price pane moves vertically; sub-panes keep fitted ranges (the request says the price pane is enough).
- Vertical zoom (stretching the price scale, e.g. by dragging the price axis) is out of scope; it can follow later.
  Since moving keeps the price per pixel, one drag of the pane's height moves by one visible price range; a price far
  above the candles (e.g. 50 % above on an hourly chart whose visible range spans a few percent) takes several drags or
  a time zoom-out first (owner's choice A of 2026-12-07, `/speckit-analyze` finding U4).
- The vertical threshold is small (about 10 logical pixels) so a deliberate vertical drag starts moving at once.
- The 10 × limit upward and the zero limit downward are defaults; the owner can change them in review.
- Moon phase marks, vertical date lines and the USDT / USDC sub-pane are separate later features.
