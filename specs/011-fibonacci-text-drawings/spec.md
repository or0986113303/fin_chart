# Feature Specification: Fibonacci Retracement and Text Notes

**Feature Branch**: `011-fibonacci-text-drawings`

**Created**: 2026-11-26

**Status**: Draft

**Input**: User description: "start next feature: draw tool (Fibonacci text)" — roadmap item 2 ("More drawing tools (rays,
channels, Fibonacci, text) and alert conditions beyond lines"); this feature takes the Fibonacci and text tools. Expanded
description: "More chart drawing tools: Fibonacci retracement and text notes. Following the TradingView mobile app, the
chart drawing tool row (feature 009: horizontal lines, trend lines) gets two new tools. (1) Fibonacci retracement: placed
by two points (start and end, like a trend line), drawn as horizontal levels at 0, 0.236, 0.382, 0.5, 0.618, 0.786 and 1
of the price range between the points, each labeled with its ratio and price, spanning the time range between the two
points; selectable, movable as a whole and by either end, deletable, stored per symbol and shown on every interval like
the existing drawings (UTC moments and prices, never candle indexes). (2) Text note: placed by one tap at a moment and
price, the user types a short text (length limit) in a dialog; drawn as a label anchored to that point; selectable,
movable, editable (change the text), deletable, stored per symbol. Alerts stay on horizontal and trend lines only (no
alerts on Fibonacci or text). All new user-visible texts in both languages (Traditional Chinese default, English). Also
commit the pending .gitignore lines for .widget_preview/ (Flutter widget preview output) with this feature."

## Clarifications

### Session 2026-11-26

- Q: Which Fibonacci ratios are drawn? → A: the seven retracement ratios plus the extension ratios 1.618, 2.618, 3.618
  and 4.618 (eleven levels); the extension levels lie beyond the first point, on the side away from level 0.
- Q (design confirmation): stored key names of the Fibonacci points, and the `characters` dependency? → A: `first` /
  `second` (from the legacy design); `characters` as a direct dependency approved.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Draw a Fibonacci retracement (Priority: P1)

The owner sees a move from a swing low to a swing high and wants to know where a pullback may stop. They choose the
Fibonacci tool and set two points on the price pane, the start and the end of the move (tap the first point, then the
second), as with a trend line. Eleven horizontal levels appear between the two moments: the retracement levels at 0,
23.6 %, 38.2 %, 50 %, 61.8 %, 78.6 % and 100 % of the price range between the points, and the extension levels at
161.8 %, 261.8 %, 361.8 % and 461.8 %, which continue beyond the first point; each level is labelled with its ratio and
its price.
Each point is tied to a moment in time and a price, so the levels stay on the same candles and prices when the owner
zooms, scrolls or switches the interval. They can move either end (the levels are recomputed) or the whole drawing,
and delete it. Like the existing drawings, it belongs to the symbol and is kept after a restart.

**Why this priority**: Fibonacci retracement is the most used drawing after lines in the reference app, and it reuses
the two-point placement and time anchoring of trend lines, so it delivers the most value first.

**Independent Test**: on BTCUSDT 1h set a Fibonacci retracement from a low at 50 000 to a high at 52 000: the levels
read 52 000 (0), 51 528 (0.236), 51 236 (0.382), 51 000 (0.5), 50 764 (0.618), 50 428 (0.786) and 50 000 (1); switch
and the extensions 48 764 (1.618), 46 764 (2.618), 44 764 (3.618) and 42 764 (4.618); switch to 4h and restart: the
same levels at the same moments; ETHUSDT shows none.

**Acceptance Scenarios**:

1. **Given** the Fibonacci tool, **When** the owner taps a first point at 50 000 and then a second point at 52 000,
   **Then** eleven horizontal levels appear between the two moments, level 1 at the first point's price (50 000),
   level 0 at the second point's price (52 000) and the extension levels 1.618 to 4.618 below 50 000, each labelled
   with its ratio and its price; while placing the second point a preview follows the finger.
2. **Given** a Fibonacci retracement drawn from a high down to a low, **Then** the levels are placed the same way (1 at
   the first point, 0 at the second), so the retracement levels read upwards from the low and the extension levels lie
   above the high.
3. **Given** a Fibonacci retracement, **When** the owner drags one end, **Then** only that end moves and every level is
   placed anew from the new price range; **When** they drag it anywhere else on the drawing, **Then** the whole drawing
   moves in time and price, keeping its size.
4. **Given** a Fibonacci retracement drawn on 1h, **When** the owner switches to 4h or 1d, **Then** both ends are at the
   same moments and prices (on a coarser interval they may fall inside a candle rather than on its start).
5. **Given** a Fibonacci retracement, **When** the owner selects it and deletes it, **Then** it disappears and does not
   come back after a restart.
6. **Given** the owner starts a Fibonacci retracement and then cancels (puts the tool away, switches the interval or
   leaves the chart) before setting the second point, **Then** nothing is created.
7. **Given** a selected Fibonacci retracement, **Then** no alert can be turned on for it (the alert action is not
   offered).

---

### User Story 2 - Write a text note on the chart (Priority: P2)

The owner wants to leave a short note at a place on the chart ("breakout", "earnings", "buy zone"). They choose the text
tool and tap the price pane where the note belongs; a dialog asks for the text; after they confirm, the note is drawn as
a label at that moment and price. They can select it, drag it to another place, change its text and delete it. Notes
belong to the symbol, show on every interval and are kept after a restart.

**Why this priority**: notes are simpler to draw than Fibonacci levels but need text input and editing, a new kind of
interaction for drawings; they come second.

**Independent Test**: on BTCUSDT 1h put a note "breakout" at a candle high, switch to 1d and restart: the note shows the
same text at the same moment and price; edit it to "false breakout": the new text is kept after a restart.

**Acceptance Scenarios**:

1. **Given** the text tool, **When** the owner taps the price pane, **Then** a dialog asks for the text; **When** they
   type "breakout" and confirm, **Then** a label "breakout" is drawn at the tapped moment and price.
2. **Given** the text dialog, **When** the owner cancels it, or the text is empty or only spaces, **Then** no note is
   created (confirming is not possible with an empty text).
3. **Given** the text dialog, **When** the owner types more than the length limit, **Then** no more characters are
   accepted and the dialog shows how many characters are allowed.
4. **Given** a note, **When** the owner drags it, **Then** it follows the finger and stays at the new moment and price
   after release.
5. **Given** a selected note, **When** the owner chooses to edit it, **Then** the dialog opens with the current text;
   confirming saves the new text; cancelling keeps the old one.
6. **Given** a note, **When** the owner selects it and deletes it, **Then** it disappears permanently.
7. **Given** a note drawn on 1h, **When** the owner switches to 4h or 1d or restarts, **Then** it is at the same moment
   and price with the same text.
8. **Given** a selected note, **Then** no alert can be turned on for it.

---

### Edge Cases

- A Fibonacci retracement whose two points have the same price: all levels fall on one price; it is still created,
  shown and selectable (the owner can drag an end to spread it).
- An extension level would be at zero or a negative price (for example a rise from 20 000 to 50 000 puts level 4.618 at
  50 000 − 4.618 × 30 000 = −88 540, while a fall from 50 000 to 20 000 puts it at 158 540): that level is not drawn;
  the other levels are.
- Extension levels far outside the visible price range: they are drawn only where visible and never widen the range.
- A Fibonacci retracement whose two points have the same moment: not created (as for a trend line, equal times are
  invalid); the second tap at the first point's moment is ignored and the tool waits for another point.
- A Fibonacci retracement with the second point set before the first in time: the levels still span the time between
  the two points; level 1 stays at the first point set.
- A Fibonacci retracement or note partly or fully outside the visible area: only the visible part is drawn; drawings
  never change the visible price range.
- A level label or a note near the right edge of the price pane: it stays readable (not hidden under the price axis).
- A note at a moment in the empty area right of the newest candle: it stays at its moment and price when new candles
  arrive.
- A note whose text contains line breaks typed or pasted by the owner: line breaks are kept within the length limit and
  shown as separate lines.
- Two drawings overlap at the tapped point (for example a note over a Fibonacci level): the one drawn last is selected,
  as today.
- Many drawings on one symbol (for example 50, Fibonacci retracements and notes included): the chart stays smooth while
  panning and zooming.
- The language is changed while notes exist: the owner's note texts are not translated; ratio labels are numbers and
  need no translation.
- A stored Fibonacci retracement or note that cannot be read: it is skipped; other drawings, alerts and settings are
  kept.
- Data stored by this version opened by the previous version: unknown drawing kinds are skipped by it (not part of this
  feature; recorded so the stored format of existing drawings is unchanged).
- "Reset this chart" (007) leaves Fibonacci retracements and notes untouched, as for the existing drawings.
- The alert list (009) lists alerts of lines only; Fibonacci retracements and notes never appear in it.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The drawing tool row on the chart page MUST offer, besides the horizontal line and trend line tools, a
  Fibonacci retracement tool and a text tool; choosing and putting away a tool works as for the existing tools, and
  without a chosen tool chart gestures stay exactly as before.
- **FR-002**: Users MUST be able to place a Fibonacci retracement by setting two points on the price pane (a first
  point and a second point, each a moment in time and a price, independent of the interval), with a preview while
  placing the second point; two points at the same moment are not accepted.
- **FR-003**: A Fibonacci retracement MUST be drawn as eleven horizontal levels at the ratios 0, 0.236, 0.382, 0.5,
  0.618, 0.786, 1, 1.618, 2.618, 3.618 and 4.618, where the price of ratio r is
  `second price + r × (first price − second price)` (level 1 at the first point, level 0 at the second point, the
  extension levels above 1 beyond the first point); each level spans the time between the two points and is labelled
  with its ratio and its price in the symbol's price precision. A level whose price is zero or negative (an extension
  of a large range) is not drawn.
- **FR-004**: Users MUST be able to select a Fibonacci retracement, move either end (the levels follow the new price
  range) or the whole drawing (keeping its size in time and price), and delete it.
- **FR-005**: Users MUST be able to place a text note with one tap on the price pane followed by entering its text in a
  dialog; the note is created only when the owner confirms a text that is not empty after trimming surrounding spaces;
  the text is limited to 100 characters.
- **FR-006**: A text note MUST be drawn as a readable label at its moment and price; users MUST be able to select it,
  move it, change its text (the dialog opens with the current text; cancelling keeps it) and delete it.
- **FR-007**: Fibonacci retracements and notes MUST behave like the existing drawings: they belong to one symbol, show
  on every interval of that symbol, stay at their moments and prices when zooming, scrolling, switching the interval or
  receiving new candles, MUST NOT change the visible price range, and are kept across restarts and web reloads; an
  unreadable stored drawing is skipped without losing the others or any other setting.
- **FR-008**: Alerts MUST remain available on horizontal lines and trend lines only; for a selected Fibonacci
  retracement or note the alert action is not offered, and the alert list and alert monitoring are unchanged.
- **FR-009**: Selection follows the existing rule: a tap selects the drawing under the finger, the one drawn last when
  several overlap; a drag moves a drawing only when it started on the selected one.
- **FR-010**: All new texts (tool names, the text dialog, the edit action) MUST be available in Traditional Chinese
  and English; the length hint is a character count shown as numbers (for example `12/100`) and needs no translation;
  the owner's note texts are shown as typed and are not translated when the language changes.
- **FR-011**: Existing behaviour MUST stay as it is: horizontal lines, trend lines and their alerts (009), their stored
  form, indicators, remembered views and "Reset this chart" (007), the watchlist (008) and live updates (005).

### Key Entities

- **Fibonacci retracement**: a drawing on one symbol's chart with two points (first and second, each a moment in time
  and a price); its levels are derived from the points and not stored; has an identity like the other drawings so it
  can be selected, moved and deleted; never has an alert.
- **Text note**: a drawing on one symbol's chart with one point (a moment in time and a price) and a text of 1 to 100
  characters; has an identity like the other drawings; never has an alert.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The owner can place a Fibonacci retracement in at most 3 taps from the chart (tool, first point, second
  point), and a note with 2 taps plus typing the text and confirming.
- **SC-002**: With 50 drawings on a symbol, Fibonacci retracements and notes included, panning and zooming stays as
  smooth as without drawings (drawing the chart with 50 drawings takes at most 2 ms longer than without them, the same
  limit as 009).
- **SC-003**: Every Fibonacci level price matches the formula of FR-003 within the price precision shown, in 100 % of
  the checked cases, for rising, falling and flat ranges.
- **SC-004**: A Fibonacci retracement or note is shown at the same moments and prices, with the same text, after an
  interval switch, a zoom, a scroll and a restart, in 100 % of the checked cases.
- **SC-005**: After a restart, 100 % of drawings of all four kinds are present; one unreadable stored drawing never
  removes any other.

## Assumptions

- Level placement follows the reference app's retracement convention: level 1 at the first point set, level 0 at the
  second; the set of ratios is fixed (seven retracement and four extension ratios, chosen by the owner on 2026-11-26).
  Levels below 0, custom ratios, hiding single levels, colours per level, and extending the levels to the right edge
  are out of scope.
- The Fibonacci levels span only the time between the two points, as the owner described.
- A note is one block of text of at most 100 characters (line breaks allowed and counted); font size, colour and
  background style are fixed; there is no rich text.
- The label is placed so that its anchor point is the tapped moment and price (the exact placement around the point is
  a design decision for the plan); the anchor is what is stored and moved.
- Drawing tools stay on the price pane only, as in 009.
- Rays, channels and alert conditions beyond lines (the rest of roadmap item 2) are out of scope.
- Drawings of all kinds share one stored list per symbol, so the order in which they were drawn decides overlap as
  today; the stored form of horizontal lines and trend lines does not change.
- Repository housekeeping: the pending `.gitignore` lines for the Flutter widget preview output (`.widget_preview/`) are
  committed with this feature; they do not affect the app.
