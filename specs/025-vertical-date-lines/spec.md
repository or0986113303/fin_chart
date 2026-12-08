# Feature Specification: Vertical Date Lines

**Feature Branch**: `025-vertical-date-lines`

**Created**: 2026-12-08

**Status**: Implemented

**Input**: User description: "Vertical date lines" (in Traditional Chinese in the request). The third of the four
requests given together on 2026-12-07, worded there as "draw vertical lines according to dates (on the price pane and
the sub-panes)". The owner wants both automatic date separators and a hand-placed vertical line drawing tool; they are
split into two features, and this one is the automatic separators. The hand-placed vertical line is a later feature.

## Background

On a chart of many candles it is hard to tell where one day, week, month or year ends and the next begins: the time
axis shows only a few labels. Charting apps draw faint vertical separators at these boundaries across every pane, so
the eye can group candles by period and compare the same moment in the price pane and in the indicators below it.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See where each period begins (Priority: P1)

With date lines turned on, a chart shows a faint vertical line at the start of every period in view, from the top of
the price pane through every sub-pane down to the time axis. The period follows the chart's interval: on 15-minute and
1-hour charts a line marks each day, on 4-hour charts each week, on daily charts each month, on weekly charts each year.

**Why this priority**: it is the request itself; without it nothing else of the feature has a purpose.

**Independent Test**: turn date lines on, open a chart of each interval, and check that a line stands at every period
start in view, in every pane, and nowhere else.

**Acceptance Scenarios**:

1. **Given** date lines are on and a 1-hour chart is open, **When** the chart is shown, **Then** a vertical line stands
   at every 00:00 UTC in view, spanning the price pane and every sub-pane.
2. **Given** date lines are on, **When** the user switches between 15m, 1h, 4h, 1d and 1w, **Then** the lines mark
   days, days, weeks (Mondays 00:00 UTC), months (the 1st, 00:00 UTC) and years (January 1st, 00:00 UTC) respectively.
3. **Given** date lines are on, **When** the user pans, zooms or a live candle arrives, **Then** each line stays at its
   moment, together with the candles.
4. **Given** a period start falls inside a candle rather than at its start (e.g. January 1st inside a weekly candle),
   **When** the chart is shown, **Then** the line stands at that moment's position within the candle, as drawings do.
5. **Given** the chart shows the empty area right of the newest candle, **When** a period start falls in it, **Then**
   its line is drawn there too; no line is drawn before the first candle.
6. **Given** date lines are on, **When** the chart is shown, **Then** the lines are drawn behind the candles,
   indicators, sub-pane values and drawings, so they never hide them.

---

### User Story 2 - Turn date lines on or off (Priority: P2)

One switch in the indicator settings turns date lines on or off for every chart at once. It is off until the user turns
it on, and it stays as left after the app restarts.

**Why this priority**: the lines are only useful when wanted; without a switch they would clutter every chart.

**Independent Test**: on a chart, open the indicator settings and turn the switch on; the lines appear at once on this
chart and on every other symbol and interval; restart the app and they are still on.

**Acceptance Scenarios**:

1. **Given** a fresh install, **When** a chart is opened, **Then** no date line is shown.
2. **Given** a chart is open, **When** the user opens the indicator settings and turns on date lines, **Then** the
   lines appear on the chart at once, in two taps from the chart.
3. **Given** date lines were turned on for one symbol, **When** another symbol or market is opened, **Then** its chart
   shows the lines too.
4. **Given** date lines are on, **When** the user uses "Reset this chart" or "Make default", **Then** the switch is
   unchanged.
5. **Given** the app language is Traditional Chinese or English, **When** the indicator settings are opened, **Then** the
   switch and its short explanation read in that language.

### Edge Cases

- A chart without candles (loading, error) shows no line.
- While a newly chosen interval loads and the previous interval's candles are still shown, the lines follow the chosen
  interval over the candles shown, as drawings and moon phase marks do; once the new candles arrive they are exact.
- Zoomed out so far that lines are a few pixels apart: every line is still drawn (no thinning); they stay faint.
- A line exactly at the left or right edge of the plot is drawn; lines outside the plot are not.
- The price pane moved vertically by the user (022) does not move or hide the lines; they span the full pane height.
- Moon phase marks (023) and date lines on together: both are shown; the marks stay visible on top of the lines.
- The crosshair, a selected drawing and its handles are drawn above the lines.
- Sub-panes added, removed or reordered: the lines span whatever panes are shown.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: When date lines are on, every chart MUST show a vertical line at every period start (UTC) within the
  visible time span, from the first candle's start to the right edge of the plot, the empty area included.
- **FR-002**: The period MUST follow the chart interval: one day for 15m and 1h, one week starting Monday 00:00 UTC for 4h,
  one calendar month for 1d, one calendar year for 1w.
- **FR-003**: Each line MUST span the price pane and every shown sub-pane, at the horizontal position of its moment as
  used for drawings and the other time-based marks, and MUST be drawn behind candles, indicators, sub-pane values,
  moon phase marks, drawings and the crosshair.
- **FR-004**: The lines MUST be faint and dashed, in a colour that reads on the chart background without competing with
  candles and indicators (dash, gap, width and colour are fixed in data-model.md "Chart inputs"), and MUST NOT carry
  labels.
- **FR-005**: One app-wide switch in the indicator settings MUST turn the lines on or off for every symbol, market and
  interval; it MUST be off by default, MUST be kept across restarts, and MUST NOT be changed by "Reset this chart" or
  "Make default".
- **FR-006**: The lines MUST NOT change the price range, the crosshair, gestures, drawings, alerts or the stored view.
- **FR-007**: The switch and its explanation MUST be available in Traditional Chinese and English.
- **FR-008**: Turning the lines on MUST NOT slow down panning or zooming noticeably (see SC-003).

### Key Entities

- **Date line setting** (data model: the `dateLines` setting): whether date lines are shown; one value for the whole
  app, stored on the device.
- **Period start** (data model: `DatePeriod`, `periodStarts()`): a UTC moment at which a day, week, month or year
  begins; computed from the visible time span and the chart interval, never stored.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: For every interval, the lines drawn are exactly the period starts within the visible span: none missing,
  none extra, each within one pixel of the position its moment has on the time scale.
- **SC-002**: A user turns date lines on from an open chart in two taps, and sees them on every chart afterwards.
- **SC-003**: With the lines on, painting a chart of 1 000 candles of any interval takes at most 1 ms longer than with
  them off.
- **SC-004**: With the lines on or off, everything else on the chart (candles, indicators, sub-panes, drawings, price
  range, crosshair values) is unchanged.

## Assumptions

- Periods are in UTC, like every other day boundary in the app (day change, daily candles, on-chain days); no local or
  exchange time zone.
- Weeks start on Monday 00:00 UTC, as the app's weekly candles do.
- The lines have no labels; the time axis labels stay as they are. Labelling boundaries is a possible later refinement.
- The interval-to-period mapping is fixed; the user cannot choose another period (owner's answer: follow the interval).
- The switch sits in the indicator settings next to the moon phase switch, which is the app's other app-wide chart
  option, and follows its pattern (owner's answer: one switch for the whole app).
- The hand-placed vertical line drawing tool (the other half of the request) is a separate later feature.
