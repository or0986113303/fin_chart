# Feature Specification: Colour and Size of Drawings

**Feature Branch**: `013-drawing-color-size`

**Created**: 2026-11-27

**Status**: Draft

**Input**: User description: "set color and size for draw tool and text tool"

Decisions taken with the owner before writing (2026-11-27): all four drawing kinds get a colour and a size (horizontal
lines, trend lines and Fibonacci retracements a colour and a line width, text notes a colour and a text size; a
Fibonacci retracement has one colour for all its levels); the style of a selected drawing can be changed, and each kind
remembers the style used last for the next drawing of that kind; a line whose alert is waiting keeps its own colour and
is shown dashed (no longer recoloured amber).

## Background

Drawings (009, 011) are all painted in one fixed blue with one line width, and notes in one text size. With several
drawings on one chart they cannot be told apart, and a note cannot be made more or less prominent. A waiting alert
currently recolours its line amber, which would hide a colour chosen by the owner.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Change the colour and size of a selected drawing (Priority: P1)

The owner selects a drawing on the chart and opens its style controls from the drawing tool row. They pick one of the
offered colours and one of the offered sizes (line width for lines and Fibonacci retracements, text size for notes).
The drawing is repainted at once, and keeps its style on every interval of the symbol and after a restart.

**Why this priority**: this is the request itself: telling drawings apart and giving notes weight; it works for drawings
that already exist.

**Independent Test**: place a trend line, select it, choose red and the thickest width: the line is red and thicker on
1d and 1h and after a restart; select a note, choose the largest text size: the box grows with the text and taps on the
larger box select it.

**Acceptance Scenarios**:

1. **Given** a selected horizontal line, trend line or Fibonacci retracement, **When** the owner picks a colour and a
   line width, **Then** the drawing (for a retracement every level, its labels and its joining line) is painted in that
   colour and width.
2. **Given** a selected text note, **When** the owner picks a colour and a text size, **Then** the text, the box and the
   anchor dot use that colour and the box fits the text at that size.
3. **Given** a drawing with a style, **When** the owner switches the interval or restarts the app, **Then** the drawing
   keeps its style.
4. **Given** drawings saved before this feature, **When** the app starts, **Then** they look as before (the default
   style) and can be restyled.
5. **Given** no drawing is selected, **Then** no style control is offered.

---

### User Story 2 - New drawings start with the style used last (Priority: P2)

After styling a drawing, the owner places another drawing of the same kind; it starts with that style, so a series of
red trend lines needs no restyling each time. Each kind remembers its own style: a large green note does not make the
next trend line green.

**Why this priority**: it removes repeated steps once the owner has chosen a style, but the feature is useful without
it.

**Independent Test**: style a trend line blue-thin → red-thick, place a new trend line: it is red-thick; place a
horizontal line: it keeps the horizontal line default; restart and place another trend line: still red-thick.

**Acceptance Scenarios**:

1. **Given** the owner changed the style of a drawing of a kind, **When** they place a new drawing of that kind (on any
   symbol), **Then** it starts with that style.
2. **Given** a kind whose style was never changed, **When** a drawing of it is placed, **Then** it uses the default
   style (today's look).
3. **Given** a remembered style, **When** the app restarts, **Then** it is still remembered.

---

### User Story 3 - Alerts stay visible on coloured lines (Priority: P3)

A line with a waiting alert keeps the colour the owner chose and is drawn dashed (a horizontal line also keeps the
alert mark at its price on the axis, as today), so the owner sees both which line it is and that it is armed.

**Why this priority**: it only matters for lines with alerts; without it a chosen colour would disappear while the
alert waits.

**Independent Test**: colour a horizontal line green and set an alert: the line is green and dashed with the alert
mark; after the alert fires once (state triggered), the line is green and solid.

**Acceptance Scenarios**:

1. **Given** a line in any colour with a waiting alert, **Then** it is drawn dashed in its own colour.
2. **Given** the alert is triggered or turned off, **Then** the line is drawn solid in its own colour.

### Edge Cases

- A drawing with an unreadable or unknown style value (stored by a later build, or damaged): the drawing is kept and the
  unreadable part takes the default; nothing else is lost.
- A note made larger near the right edge of the chart: its box is shifted left as today and hit tests use the larger
  box.
- A selected drawing is shown thicker than its width so the selection stays visible at every width.
- Changing the style of a selected drawing while a tool is active is not possible: choosing a tool clears the
  selection (new in 013; until now only an interval switch cleared it).
- Colours must stay readable on the dark chart background; no offered colour equals the background.
- Restyling never changes a drawing's position, its text or its alert.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Every drawing MUST have a colour and a size; for horizontal lines, trend lines and Fibonacci retracements
  the size is a line width, for text notes a text size.
- **FR-002**: The owner MUST be able to change the colour and the size of the selected drawing from controls shown only
  while a drawing is selected; the change MUST be painted at once.
- **FR-003**: The offered choices MUST be a fixed set: at least eight colours readable on the dark background, four line
  widths and four text sizes; the default style (the first width, the second text size and the current blue) MUST look
  like drawings do today.
- **FR-004**: A Fibonacci retracement MUST use its one colour and width for all its levels, labels and its joining line;
  the distinction between major and minor levels stays.
- **FR-005**: A note's box, its hit area and its placement at the plot edge MUST follow its text size.
- **FR-006**: The style MUST be saved with the drawing, kept on every interval of the symbol and after a restart;
  drawings saved before this feature MUST load with the default style.
- **FR-007**: Each drawing kind MUST remember the style last chosen for a drawing of that kind, for all symbols and
  across restarts, and a newly placed drawing of that kind MUST start with it.
- **FR-008**: A line with a waiting alert MUST be drawn dashed in its own colour; the alert mark next to a horizontal
  line's price on the axis stays as today.
- **FR-009**: Restyling MUST NOT change a drawing's position, text or alert.
- **FR-010**: Every new user-visible text (control labels, names or descriptions of sizes) MUST exist in Traditional
  Chinese and English; colours are shown as swatches.
- **FR-011**: Every acceptance scenario, edge case and success criterion of this feature MUST be verified by an
  automated test that runs without a person (Constitution II, v2.0.0); manual checks may only supplement them.

### Key Entities *(include if feature involves data)*

- **Drawing style**: a colour from the offered set and a size step (line width or text size, by kind); part of every
  drawing.
- **Remembered style per kind**: the style a new horizontal line, trend line, Fibonacci retracement or text note starts
  with; one per kind, shared by all symbols.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The owner restyles a selected drawing (colour and size) in at most three taps after selecting it.
- **SC-002**: After a restart, 100 % of styled drawings and every kind's remembered style come back unchanged.
- **SC-003**: Drawings saved before this feature look identical to before (default style) after the update.
- **SC-004**: Painting 50 drawings in mixed styles adds no more than 2 ms per frame, as for drawings today.
- **SC-005**: 100 % of the acceptance scenarios and success criteria above are covered by automated tests in the
  project's full check; none depends on a manual step.

## Assumptions

- The colour set is the existing moving-average palette, which is already chosen to read on the dark background; the
  current drawing blue is part of it or added as its first entry.
- Sizes are steps, not free values: line widths of about 1, 2, 3 and 4 pixels, text sizes of about 10, 12, 14 and 18;
  the exact values are a design decision.
- The style controls live in the drawing tool row next to the existing edit, alert and delete actions, as one more
  action that opens a small panel; no free colour picker.
- The remembered style per kind is an app-wide setting, not per symbol.
- A waiting alert was the only reason for the amber colour; the amber stays only for the alert mark on the axis.
- Older builds of the app ignore the style of drawings saved by this one.
