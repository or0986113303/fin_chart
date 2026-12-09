# Feature Specification: Vertical Line Drawing Tool

**Feature Branch**: `026-vertical-line-tool`

**Created**: 2026-12-08

**Status**: Implemented

**Input**: User description: "Hand-placed vertical line tool" (in Traditional Chinese in the request). The other half of the
2026-12-07 request "draw vertical lines according to dates (on the price pane and the sub-panes)": 025 added the
automatic date separators; this feature adds a vertical line the user places by hand at a chosen moment, as a fifth
drawing tool next to the horizontal line, trend line, Fibonacci retracement and text note (009, 011, 013).

## Background

A trader marks a moment that matters (an announcement, a halving, the start of a move) to compare what happened before
and after it, in prices and in the indicators below. The automatic date lines of 025 mark calendar periods only; a hand
placed line marks any moment the user chooses, stays with the symbol, and can be moved, restyled and deleted like the
other drawings.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Place a vertical line at a moment (Priority: P1)

The user chooses the vertical line tool in the drawing tool row and taps the chart; a vertical line appears at the
moment under the finger, through the price pane and every sub-pane. The line belongs to the symbol: it shows on every
interval of that symbol at the same moment and is still there after the app restarts.

**Why this priority**: placing the line is the request itself; everything else edits a line that exists.

**Independent Test**: on a chart, choose the tool, tap the price pane, and check that a line stands at the tapped
moment through every pane, on every interval of the symbol, and after a restart.

**Acceptance Scenarios**:

1. **Given** a chart is open, **When** the user chooses the vertical line tool and taps the price pane, **Then** a
   vertical line appears at the start of the candle under the tap (owner's answer: snapped to candle starts), spanning
   the price pane and every shown sub-pane.
2. **Given** a vertical line on a symbol, **When** the user switches to another interval of the same symbol, **Then**
   the line stands at the same moment (inside a candle when that moment falls inside one, as other drawings do).
3. **Given** a vertical line, **When** the user pans, zooms or a live candle arrives, **Then** the line stays at its
   moment, together with the candles.
4. **Given** the tool is chosen, **When** the user taps the empty area right of the newest candle or the area left of
   the first candle, **Then** the line is placed at the start of the candle slot under the tap, counted from the newest
   or the first candle in steps of the interval (owner's answer: lines may stand before the first candle).
5. **Given** a vertical line, **When** another symbol or the same pair on another market is opened, **Then** the line is
   not shown there.
6. **Given** a vertical line, **When** the app restarts, **Then** the line is still there.

---

### User Story 2 - Select, move, restyle and delete a line (Priority: P2)

The user selects a vertical line by tapping it, drags it sideways to another moment, changes its colour and width in
the style sheet, or deletes it, with the same actions as the other drawings.

**Why this priority**: a placed line is rarely right the first time; without editing, a misplaced line can only be
deleted and placed again.

**Independent Test**: place a line, tap it, drag it, restyle it, delete it; each change shows at once and is kept after
a restart.

**Acceptance Scenarios**:

1. **Given** a vertical line, **When** the user taps on or near it in the price pane or in any sub-pane it crosses
   (owner's answer), **Then** it is selected and the drawing actions (style, delete) appear.
2. **Given** a selected vertical line, **When** the user drags it in any pane it crosses, **Then** it follows the finger
   sideways only, one candle slot at a time (snapped to candle starts, before the first candle and after the newest
   included), and is stored at its new moment when the finger lifts.
3. **Given** a sub-pane, **When** the user drags or taps away from any vertical line, **Then** the gestures stay as
   before (pan, zoom, crosshair).
4. **Given** a selected vertical line, **When** the user opens the style sheet and picks a colour and a size, **Then**
   the line takes them, and the next vertical line starts with the same style (as the other kinds remember theirs).
5. **Given** a selected vertical line, **When** the user deletes it, **Then** it disappears for good.

---

### User Story 3 - Read the line's moment (Priority: P3)

A vertical line shows its moment, so the user knows exactly which date and time it marks without counting candles.

**Why this priority**: useful when lines are many or the axis labels are far apart, but the line already works without
it.

**Independent Test**: place a line and read its moment on the time axis; it reads as the time axis label of the candle
it stands on.

**Acceptance Scenarios**:

1. **Given** a vertical line in view, **When** the chart is shown, **Then** its moment (date, and time on intraday
   intervals, in the same form and time zone as the time axis labels) is shown in a label on the time axis at the line,
   in the line's colour.
2. **Given** a line near the plot's left or right edge, **When** it is shown, **Then** its label stays fully readable
   inside the time axis.

---

### Edge Cases

- A line whose moment is outside the visible span (far before the first candle or far after the newest one) is not
  drawn and is kept; one before the first candle is drawn when the chart shows the area left of the first candle.
- A line placed on one interval and viewed on a longer one falls inside a candle (e.g. an hourly start inside a daily
  candle) and is drawn where that moment falls; viewed on a shorter interval it stands on a candle start.
- Two lines at the same moment: both are kept; a tap selects the one drawn last, as with other drawings.
- The automatic date lines (025) and a vertical line at the same moment: both are drawn; the hand-placed line is on top.
- The price pane moved vertically (022): the line still spans the full height of every pane.
- Sub-panes added, removed or reordered: the line spans whatever panes are shown.
- Moon phase marks (023), the crosshair and other drawings near the line keep working as before.
- A line dragged past the newest candle or before the first one is placed on the extrapolated slot start there.
- A tap or drag that selects or moves a vertical line in a sub-pane never also pans the chart or shows the crosshair.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The drawing tool row MUST offer a vertical line tool next to the existing tools.
- **FR-002**: With the tool chosen, one tap on the price pane MUST place a vertical line at the start of the candle slot
  under the tap: a candle's start, or in the areas right of the newest and left of the first candle the slot start
  extrapolated in steps of the interval; the tool is then released as after the other one-tap tools.
- **FR-003**: A vertical line MUST be drawn at its moment's horizontal position, as used for the other drawings, from the
  top of the price pane to the bottom of the last shown sub-pane, above the candles, indicators and sub-pane values.
- **FR-004**: A vertical line MUST belong to one listing (symbol on its market), be shown on every interval of it at the
  same moment, and be kept across restarts; it MUST NOT appear on other listings.
- **FR-005**: Users MUST be able to select, move sideways, restyle and delete a vertical line with the same actions as
  the other drawings; a move changes only its moment and snaps it to slot starts as in FR-002. Selecting and moving a
  vertical line MUST work in the price pane and in every sub-pane it crosses; elsewhere the sub-pane gestures stay as
  they are.
- **FR-006**: A vertical line MUST offer the same colours and four sizes as the other lines, and the style last chosen for
  vertical lines MUST be used for the next one.
- **FR-007**: The moment of each vertical line in view MUST be shown on the time axis at the line, in the same form and
  time zone as the time axis labels (so it matches the label of the candle it stands on), readable at the plot edges.
- **FR-008**: Vertical lines MUST NOT carry price alerts; the alert action is not offered for them.
- **FR-009**: Vertical lines MUST NOT change the price range, the crosshair, the pan and zoom gestures without a tool, the
  stored view or the existing drawings and alerts.
- **FR-010**: All new texts (the tool's name) MUST be available in Traditional Chinese and English.
- **FR-011**: Painting a chart with vertical lines MUST stay smooth (see SC-003).

### Key Entities

- **Vertical line** (a drawing): a moment in UTC and a style (colour, size); belongs to one listing; stored with that
  listing's other drawings; no price, no alert.
- **Remembered style for vertical lines**: the colour and size last chosen for vertical lines, app-wide, used for new ones.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user places a vertical line in two taps from an open chart (the tool, then the chart).
- **SC-002**: A placed line stands at its moment's position within one pixel on every interval and zoom of its symbol,
  and its stored moment survives a restart unchanged.
- **SC-003**: 50 vertical lines add at most 2 ms to painting a chart of 1 000 candles, as the other drawings do.
- **SC-004**: With vertical lines added, everything else on the chart (candles, indicators, other drawings, alerts, price
  range, crosshair values) is unchanged.

## Assumptions

- Stored moments are UTC, like every other moment in the app; the label on the time axis follows the axis labels, which
  show the device's local time (plan research D4).
- The line spans the price pane and every sub-pane, as the request said ("on the price pane and the sub-panes").
- A vertical line has no price, so it carries no alert; a time-based reminder would be a different feature.
- Styles follow 013: the offered colours and the four line sizes; dashed only for lines with waiting alerts, so a
  vertical line is always solid.
- The tool row is the one of 009 / 011; the new tool sits after the existing tools.
- Placing is a tap on the price pane, as for the other tools; only selecting and moving an existing vertical line also
  work in the sub-panes.
- Owner's answers (2026-12-08): snapped to candle starts; selected and moved in any pane it crosses; allowed before the
  first candle.
