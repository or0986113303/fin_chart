# Feature Specification: Adjustable Pane Heights

**Feature Branch**: `028-pane-height-resize`

**Created**: 2026-12-09

**Status**: Implemented

**Input**: User description: "Chart heights freely adjustable (both the price pane and the sub-panes, but with lower
and upper limits)" (in Traditional Chinese in the request). The same request also asked for a wallet count chart
(BTC and ETH, by holding time and by holding amount); that is a separate feature with its own specification.

## Clarifications

### Session 2026-12-09

- Q: Where are the chosen heights kept? → A: One set for the whole app, not per symbol: each sub-pane kind keeps its
  own share wherever it is shown, the price pane takes the rest; "Reset this chart" and "Make default" leave them.
- Q: Which limits? → A: The price pane 30 %–90 % of the plot height, each sub-pane 8 %–50 %.

## Background

Today the chart splits its height by a fixed rule: the sub-panes together take 30 % of the plot for one sub-pane and
50 % for two or more, every sub-pane equally tall, and the price pane takes the rest. A trader who watches one
indicator closely (for example RSI or the stablecoin flows) cannot give it more room, and one who mostly reads prices
cannot shrink the sub-panes below the fixed share. Charting apps let the user drag the border between two panes to
share the height differently.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Drag a pane border to resize two panes (Priority: P1)

The user drags the border between two neighbouring panes up or down; the pane on one side grows and the other shrinks
by the same amount while the finger moves, and every other pane keeps its height. The price pane and every sub-pane
can be resized this way.

**Why this priority**: this is the request itself.

**Independent Test**: open a chart with two sub-panes, drag the border between the price pane and the first sub-pane,
then the border between the two sub-panes, and check that only the two panes next to each border change height.

**Acceptance Scenarios**:

1. **Given** a chart with the price pane and at least one sub-pane, **When** the user presses on the border between two
   panes and drags it up or down, **Then** the border follows the finger, the two panes next to it change height by
   the same amount in opposite directions and every other pane keeps its height.
2. **Given** a border drag, **When** the pane on either side would become smaller than its lower limit or larger than
   its upper limit (the price pane 30 %–90 % of the plot height, each sub-pane 8 %–50 %), **Then** the border stops at
   the limit and moves no further in that direction.
3. **Given** a border drag in progress, **When** the finger lifts, **Then** the heights stay as they were at that
   moment.
4. **Given** the panes were resized, **When** the user pans, zooms, moves the price range (022), uses the crosshair,
   draws, a live candle arrives or the interval is switched, **Then** the heights stay as they are.
5. **Given** a chart with no sub-pane, **When** it is shown, **Then** there is no border to drag and the price pane
   takes the whole plot as today.

---

### User Story 2 - Heights are kept for the whole app (Priority: P2)

The heights the user chose are kept for every chart and after a restart, so the user arranges the panes once.

**Why this priority**: without it the user resizes the panes again on every chart, but resizing alone is already
useful.

**Independent Test**: resize the panes, open another symbol with the same sub-panes, then restart the app; the heights
are the ones chosen.

**Acceptance Scenarios**:

1. **Given** resized panes, **When** the user opens the chart again, opens another symbol or market, or restarts the
   app, **Then** the panes have the chosen heights (owner's answer: one set for the whole app): each sub-pane kind
   (volume, Delta / CVD, RSI, MACD, MVRV Z, stablecoins) keeps its own share wherever it is shown, and the price pane
   takes the rest.
2. **Given** heights chosen on one chart, **When** a chart shows a different set of sub-panes, **Then** each shown
   sub-pane has the share chosen for its kind (its default share when that kind was never resized) and the price pane
   takes the rest, all within the limits.
3. **Given** resized panes, **When** a sub-pane is turned on, turned off or moved in the pane order, **Then** the
   sub-panes keep the shares of their kinds and the price pane gives up or takes the difference, within the limits.
4. **Given** resized panes, **When** the screen height changes (a phone rotated, a browser window resized), **Then**
   every pane keeps its share of the plot height.
5. **Given** resized panes, **When** the user confirms "Reset this chart" or "Make default", **Then** the heights do not
   change (they are not part of a symbol's settings).

---

### User Story 3 - Return to the default heights (Priority: P3)

The user returns the panes to the default heights without undoing each drag.

**Why this priority**: a convenience; a user can also drag the borders back by hand.

**Independent Test**: resize the panes, double-tap a border and check that every pane has its default height, on this
chart and on the others.

**Acceptance Scenarios**:

1. **Given** resized panes, **When** the user double-taps any pane border, **Then** every pane kind returns to its
   default share, so every chart shows today's layout again.

---

### Edge Cases

- A pane border sits where other gestures also act: a press on the border area starts a resize, never a pan, a price
  range move (022), a crosshair or a drawing; a press elsewhere in a pane keeps today's gestures.
- A drawing tool is chosen and the user presses the border: the border is resized and the tool stays chosen.
- A sub-pane legend that takes taps (MVRV or stablecoin retry) sits just below a border: a press on the legend taps it,
  never resizes and never counts toward a double tap; the border is still resized from just above it.
- A selected vertical line (026) crossing the border area: a press on the border area resizes; the line is moved from
  anywhere else along it.
- The shown sub-panes' shares add up to more than the price pane's lower limit allows (for example several sub-panes
  each enlarged on other charts): what each sub-pane has above its lower limit is scaled down by the same factor so the price pane keeps
  30 %, and no sub-pane goes below 8 %; the stored shares are unchanged until the user drags a border.
- Every sub-pane at its lower limit always fits: at most six sub-panes at 8 % take 48 %, leaving the price pane above
  30 %. With one sub-pane its lower limit is in effect 10 %, so the price pane stays at or under 90 %.
- The price pane above some sub-panes and below others (pane order): every border between two neighbours can be
  dragged, whichever panes they are.
- A drag faster than the frames: the border ends where the finger is, within the limits.
- Two fingers on the chart during a border drag: the resize continues with the first finger only, and no zoom starts.
- No heights stored (a first start, or data from an earlier version): every chart opens with today's default layout.
- Unreadable stored heights: ignored, the default layout is used.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every border between two neighbouring panes (price pane or sub-pane) MUST be draggable vertically; a drag
  MUST change only the two panes next to it, by the same amount in opposite directions.
- **FR-002**: Pane heights MUST stay within limits given as shares of the plot height: the price pane 30 %–90 %, each
  sub-pane 8 %–50 % (owner's answer). A drag MUST stop at the first limit it reaches.
- **FR-003**: The border area MUST be easy to hit with a finger (a touch target at least 24 px tall centred on the
  border) and MUST show that it can be dragged (a visible change of the border while pressed, a resize cursor with a
  mouse). Exception: when the pane below the border shows a legend that takes taps (the MVRV or stablecoin retry), only
  the 12 px above the border resize, so the legend stays tappable.
- **FR-004**: A press in the border area MUST start a resize and nothing else; presses elsewhere MUST keep every existing
  gesture (pan, zoom, price range move, crosshair, drawing tools, drawing selection and moves).
- **FR-005**: Heights MUST be kept as shares of the plot height, so a change of screen height keeps the proportions.
- **FR-006**: Pans, zooms, price range moves, live candles, interval switches and the crosshair MUST NOT change the
  heights.
- **FR-007**: The heights MUST be one app-wide setting: a share per sub-pane kind, the price pane taking the rest; a
  chart MUST use the share of each sub-pane kind it shows, whatever the symbol, market, interval or pane order.
- **FR-008**: The heights MUST be kept across restarts and MUST NOT change with "Reset this chart" or "Make default".
- **FR-009**: A double tap on any border MUST return every pane kind to its default share.
- **FR-010**: Without any resize the layout MUST be exactly today's: a sub-pane kind never resized takes today's
  equal share of the sub-pane area for the number of sub-panes shown.
- **FR-011**: When the shown sub-panes' shares leave the price pane under its lower limit, the chart MUST scale the
  sub-panes down, each by the same factor applied to its part above the lower limit (so none goes below it), without
  changing the stored shares.
- **FR-012**: Any new text (for example a semantics label of the border) MUST be available in Traditional Chinese and
  English.
- **FR-013**: Resizing MUST stay smooth (see SC-003).

### Key Entities

- **Pane heights** (app-wide): one share of the plot height per sub-pane kind that the user resized; absent kinds take
  the default share; the price pane always takes the rest.
- **Pane limits**: the price pane 30 %–90 %, each sub-pane 8 %–50 % of the plot height.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user resizes two panes in one drag, starting the drag on the first try from a border on a phone of
  360 px width.
- **SC-002**: During and after a drag every pane is within its limits and the panes together fill the plot exactly
  (no gap, no overlap, within one pixel).
- **SC-003**: A frame during a border drag takes at most 1.1 times a frame of a horizontal pan on the same chart
  (1 000 candles, indicators, 50 drawings), as the price range drag of 022.
- **SC-004**: Without a resize, every chart is painted exactly as before this feature.

## Assumptions

- The border is the line already drawn between two panes; the time axis and the price axis are not resized.
- Limits are shares of the plot height, so they hold on every screen; the sub-pane lower limit of 8 % keeps room for
  its legend on a phone.
- The default heights are today's rule (sub-panes 30 % together for one, 50 % for two or more, equal heights, the
  price pane the rest).
- The double tap is on the border only; a double tap elsewhere keeps its current meaning (none today).
- Heights are a display preference like the moon phase marks (023) and date lines (025): app-wide, outside each
  symbol's indicator setup.
- Out of scope: resizing by any other gesture or a settings sheet, collapsing or maximizing a pane, heights per symbol,
  the wallet count chart of the same request (a separate feature).
