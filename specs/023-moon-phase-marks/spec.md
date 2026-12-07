# Feature Specification: Moon Phase Marks

**Feature Branch**: `023-moon-phase-marks`

**Created**: 2026-12-07

**Status**: Implemented

**Input**: User description: "Moon phase marks" (in Traditional Chinese in the request). Second of four requests given
together on 2026-12-07 (moon phase marks, vertical date lines, vertical movement of the price pane, daily USDT / USDC
issuance and redemption); the price pane movement shipped as 022.

## Background

Some traders compare price turns with the lunar cycle (for example, the claim that crypto prices tend to turn near full
and new moons). Today the chart has no way to show when the moon phases fell, so a user has to look the dates up
elsewhere and match them to candles by eye. The chart should mark the moments of the moon phases on the time axis of
every chart, past and upcoming, so the user can read them next to the candles.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See the moon phases on the chart (Priority: P1)

A user opens a chart, turns on moon phase marks, and sees a small moon symbol along the bottom edge of the price pane at
every new moon and full moon moment in view: where each symbol sits on the time axis is the moment of that phase, and
its look tells which phase it is (a filled disc for the new moon, an open circle for the full moon). The marks do not
cover the candles and draw no line across the pane.

**Why this priority**: it is the request itself; the rest refines it.

**Independent Test**: open a daily chart covering a known month, turn the marks on; there is a full moon mark at the
x of the published full moon moment and a new moon mark at the x of the published new moon moment, and no others of
those phases in that month.

**Acceptance Scenarios**:

1. **Given** a chart with moon phase marks on, **When** it shows a time span that contains phase moments, **Then** each
   of them has one mark at its moment (between two candle starts it sits between them, as drawings do today), and its
   look identifies the phase.
2. **Given** moon phase marks on, **When** the user pans, zooms or a live update arrives, **Then** the marks move with
   the time axis and stay at their moments.
3. **Given** moon phase marks on, **When** the empty area right of the newest candle is shown, **Then** the upcoming
   phase moments in it are marked as well.
4. **Given** moon phase marks off (the default), **Then** the chart looks exactly as today.
5. **Given** any interval (15m, 1h, 4h, 1d, 1w), **Then** each phase moment is marked once at its moment; on intervals
   whose candles are shorter than the time between phases there is at most one mark per phase moment, never one per
   candle.

---

### User Story 2 - Turn the marks on and off (Priority: P1)

The user switches moon phase marks on or off where the other chart overlays are switched, and the choice is kept. There
is one switch for the whole app: the moon is the same for every symbol, so turning the marks on in one chart shows them
on every chart.

**Why this priority**: marks that cannot be turned off would clutter every chart; both stories together are the
minimum.

**Independent Test**: turn the marks on in the BTCUSDT chart, open the ETHUSDT chart: the marks are on there too; restart
the app: still on. Turn them off: every chart is as before.

**Acceptance Scenarios**:

1. **Given** the indicator settings of a chart, **When** the user turns "moon phases" on, **Then** the marks appear at
   once; turning it off removes them at once.
2. **Given** the marks turned on in one chart, **When** the user opens any other chart (any symbol, market or interval),
   **Then** the marks are on there as well.
3. **Given** the marks turned on, **When** the app is restarted, **Then** they are still on.
4. **Given** the marks turned on, **When** the user confirms "Reset this chart" or "Make default" for a symbol, **Then**
   the moon phase switch is not changed (it is not part of a symbol's indicator setup).
5. **Given** the language is English or Traditional Chinese, **Then** the switch and every text of the feature are in
   that language.

---

### User Story 3 - Read the exact moment of a phase (Priority: P2)

The user wants to know which phase a mark is and when exactly it happened, to compare it with a candle's time.

**Why this priority**: the position alone is enough to compare with candles; the exact moment is a refinement.

**Independent Test**: long-press the chart at a candle whose time span contains a phase moment; the legend names the
phase and its moment in UTC.

**Acceptance Scenarios**:

1. **Given** marks on, **When** the crosshair (long press) is on a candle whose time span contains a phase moment,
   **Then** the legend shows that phase's name and its date and time in UTC.
2. **Given** marks on and no crosshair, or the crosshair on a candle without a phase moment, **Then** the legend shows no
   moon phase text.
3. **Given** a screen reader, **Then** the phase names are read in the current language.

### Edge Cases

- A phase moment exactly at a candle's start time: it is marked at that start (the candle's left edge), as a drawing at
  that moment would be.
- Two marked moments inside one weekly candle cannot happen: new and full moons are about 14.8 days apart.
- A mark near the plot's left or right edge is drawn only as far as the price pane reaches (clipped like drawings).
- The marks sit along the bottom edge of the price pane whatever its price range, also after the pane was moved
  vertically (022): they belong to the time axis, not to a price.
- Zoomed out so far that marks come close (e.g. 1 000 daily candles in view, about 9 px apart): every mark is still
  drawn at its own moment at its fixed size; neighbouring marks may touch or overlap, none is left out or shrunk.
- Moments before the first loaded candle and beyond the empty area are not drawn (nothing is in view there).
- No network: the marks are still shown (the moments do not come from a service).
- A chart with no candles: nothing is marked; the "no data" text is shown as today.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The chart MUST be able to mark the new moon and full moon moments in its visible time span, including the
  empty area right of the newest candle. Other phases (quarters) are not marked.
- **FR-002**: Each mark MUST be a small moon symbol along the bottom edge of the price pane, centred on the phase's
  moment on the time axis with the same time-to-position mapping as drawings (so a mark and a drawing at the same moment
  line up); a new moon and a full moon MUST look different. Marks MUST NOT draw lines across the pane.
- **FR-003**: The phase moments MUST be correct to within 10 minutes of published astronomical values for every date
  from 2009-01-01 to 2040-12-31 (the span of crypto history plus the foreseeable future).
- **FR-004**: The marks MUST be computed on the device, without network access.
- **FR-005**: Marks MUST be off by default and MUST be switched on or off in the chart's indicator settings. The switch
  MUST be one setting for the whole app (every symbol, market and interval), kept across restarts, and MUST NOT be
  changed by "Reset this chart" or "Make default".
- **FR-006**: Marks MUST NOT change the price range, the sub-panes, drawings, alerts or the remembered view.
- **FR-007**: The phase names and the switch label MUST be translated (English and Traditional Chinese).
- **FR-008**: With the crosshair on a candle whose time span contains a phase moment, the legend MUST name the phase and
  give its moment in UTC. Without the crosshair the legend MUST NOT show any moon phase text (no "next phase" line);
  upcoming phases are shown only by their marks in the empty area.
- **FR-009**: The marks MUST NOT make the chart noticeably slower: a frame with marks on MUST cost at most 1 ms more than
  without them on 1 000 candles (SC-003).

### Key Entities

- **Moon phase event**: a phase (new moon or full moon) and its moment in UTC. Computed, never stored.
- **Moon phase setting**: on or off, one for the whole app; stored like the language setting, not in a symbol's
  indicator setup.

## Clarifications

### Session 2026-12-07

- Q: Which phases are marked? → A: only the new moon and the full moon.
- Q: How is a mark shown? → A: a small moon symbol along the bottom edge of the price pane at the phase's moment (no
  vertical line).
- Q: Is the switch per symbol or one for every chart? → A: one switch for every chart (app-wide).
- Q: What happens when the chart is zoomed out so far that marks come close? → A: every mark is always drawn at its
  moment at a fixed size, even when neighbours touch; none is hidden or shrunk.
- Q: Does the legend show the next phase when there is no crosshair? → A: no; phase text appears in the legend only
  with the crosshair on a candle containing a phase moment.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every new and full moon from 2009 to 2040, the computed moment differs from the published value by at
  most 10 minutes (checked against a recorded table of published moments).
- **SC-002**: Turning the marks on or off takes at most two taps from the chart (open the indicator settings, switch).
- **SC-003**: With marks on, a frame of a chart with 1 000 candles costs at most 1 ms more than with marks off.
- **SC-004**: On every interval and at every zoom level, each phase moment in view is marked exactly once, at its
  moment, at the same symbol size.

## Assumptions

- Times are UTC, like the rest of the chart (candle times, day opens, CVD resets); no local time zone.
- The moments are computed with a standard astronomical method on the device; published tables (for example those of
  national observatories) are only the reference for the tests.
- Only phases, not moon rise / set, eclipses, distance (perigee / apogee) or zodiac signs.
- The marks are an overlay of the price pane only; sub-panes show nothing.
- Vertical date lines (a separate request) are a later feature; this feature does not add user-placed vertical lines.
