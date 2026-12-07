# Research: Moon Phase Marks

**Feature**: `023-moon-phase-marks` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

No `NEEDS CLARIFICATION` remained after the owner's five answers of 2026-12-07 (spec "Clarifications"). The decisions
below settle the design questions found while reading the current chart code. The one-time download of the reference
table (D3) was approved by the owner and recorded on 2026-12-07.

## Current behaviour (read from `develop` at `69819b6`)

- `ChartFrame` (`lib/widgets/chart_frame.dart`) maps moments to x with `xOfTime()`: a candle's start is its slot's left
  edge, moments between two starts are interpolated, moments before the first or after the newest candle are
  extrapolated by `interval`. `timeAt()` is its inverse. Drawings, gestures and painting share it (009 research D3).
- `CandleChartPainter.paint()` clips the price pane (`canvas.clipRect`) and paints band fill → candles → moving averages
  → drawings → crosshair. `shouldRepaint` compares every field. The moved price range (022) only changes `lo` / `hi`;
  `layout.priceBottom` is the pane's bottom edge whatever the range.
- The fitted range has 6 % padding above and below, so the bottom of the pane is free of candles over about 5 % of its
  height (about 15 px on a 300 px pane).
- `ChartViewport.visible` is at least 10 and at most the number of candles (1 000 at most from one load), so a weekly
  chart shows at most about 19 years and a 15-minute chart at least 2.5 hours.
- The legend (`_Legend`) shows the candle at the crosshair (`_selected`) or the latest visible one; it is a `Wrap` of
  `Text`s inside `IgnorePointer`, read by screen readers.
- App-wide settings that are not part of a symbol's setup live in `SettingsStore` under their own key with a
  `load*()` / `save*()` pair and an `AppState` getter / setter (`language`, `drawingStyles`, `shownList`).
  `resetSymbol()` and `makeDefault()` only touch `setup.<SYMBOL>`, `defaultSetup` and `view.<SYMBOL>.*`.

## D1. How the phase moments are computed

**Decision**: the method of Jean Meeus, *Astronomical Algorithms* (2nd ed., 1998), chapter 49 "Phases of the Moon": the
mean phase for lunation number `k` (an integer for the new moon, `k + 0.5` for the full moon) plus the periodic terms of
the new and full moon (Sun and Moon anomalies, argument of latitude, longitude of the node, eccentricity factor `E`) and
the 14 additional planetary arguments `A1`–`A14`. The result is a Julian Ephemeris Day in Terrestrial Time; it becomes
UTC through ΔT (D2). Pure Dart, `dart:math` only, in `lib/models/moon_phase.dart`.

**Rationale**: FR-003 asks for 10 minutes over 2009–2040; the method is far more accurate than that in this era (its
errors are of the order of seconds), needs no tables beyond about 50 coefficients, runs in microseconds per event and
works for any date the chart can show. It is the standard published method, so the code can cite its source for every
coefficient.

**Alternatives considered**:
- Mean lunation only (`29.530588861` days from a reference new moon): errors up to about 14 hours, fails FR-003.
- A table of moments embedded in the app (about 790 events for 2009–2040): exact, but ends in 2040 and before 2009
  (Binance data start in 2017, but other markets and future intervals need more), and a hand-maintained table is data
  without a test of its own.
- A full lunar theory (ELP-2000/82, VSOP87 for the Sun) solving for the moment when the elongation is 0° / 180°:
  hundreds of terms for an accuracy nobody can see on a chart.
- A package: none from the Dart or Flutter teams; Constitution IV.

## D2. ΔT (Terrestrial Time − UTC)

**Decision**: the polynomial of Espenak and Meeus for 2005–2050, `ΔT = 62.92 + 0.32217 t + 0.005589 t²` seconds with
`t = year − 2000`, where `year` is the decimal year of the event; years outside 2005–2050 use the value at the nearer
end.

**Rationale**: ΔT is about 65–70 s over 2009–2026 and the polynomial gives at most about 85 s for 2040; any error in it
is seconds, two orders of magnitude inside FR-003. Clamping keeps the value sane for any date without a second formula.

**Alternatives considered**: a constant 69 s (also within FR-003, but grows wrong over the decades for no saving); no
ΔT at all (about a minute late, still within FR-003 but wrong on purpose); the IERS table (needs updates, network).

## D3. The reference for SC-001

**Decision**: a fixture `test/models/fixtures/moon_phases_2009_2040.json` recorded once from the U.S. Naval Observatory
Astronomical Applications API, `GET https://aa.usno.navy.mil/api/moon/phases/year?year=<YYYY>` for 2009–2040 (32
requests, no key), keeping only the new and full moons as `{"phase":"new"|"full","utc":"YYYY-MM-DDTHH:MMZ"}` plus a
`source` field naming the URL and the recording date. The test pairs every computed event of 2009-01-01 to 2040-12-31
with the fixture one to one (same phase, same count) and checks each difference is at most 10 minutes.

**Rationale**: the USNO is a national observatory (the spec's "published astronomical values"), its answers are machine
readable and given to the minute in UT, and the table covers past and future years alike. The fixture makes the test
offline and repeatable; the app never contacts the service (FR-004).

**Recorded**: the owner approved the download on 2026-12-07 and it was made the same day (API v4.0.1, 32 requests one
second apart). The raw answers and the derived fixture wait in `.dev/023-usno/` (not committed) until the
implementation copies `moon_phases_2009_2040.json` into `test/models/fixtures/`: 791 events from the full moon of
2009-01-11 03:27 UT to the full moon of 2040-12-18 12:15 UT, alternating new / full without a repeat. The NASA GSFC table
"Phases of the Moon: 2001 to 2100" (Fred Espenak) was the fallback and was not needed.

**Alternatives considered**: comparing with a second implementation of the same method (proves nothing about the
method); a few hand-copied dates (does not cover SC-001's whole span).

## D4. Where the marks are computed and painted

**Decision**: `CandleChartPainter` gets `bool moonPhases`. When it is true, `paint()` asks
`moonPhaseEvents(from, to)` for the visible time span — `from` = the later of `frame.timeAt(-r)` and the first candle's
start, `to` = `frame.timeAt(chartWidth + r)` with `r` the mark radius — and draws each event at
`frame.xOfTime(event.time)`. The positions come from one method, `CandleChartPainter.moonMarks(Size)`, used by `paint()`
and by the tests. Events are computed on every paint; nothing is cached.

**Rationale**: the marks must follow pans, zooms and live updates (US1 scenario 2) and include the empty area
(scenario 3), which is exactly what `ChartFrame` already maps. Computing per paint costs at most about 470 events (1 000
weekly candles) of about 60 sine terms each, far below SC-003's 1 ms; a cache would need invalidation for nothing.
Starting at the first candle leaves out moments before the loaded data (edge case).

**Alternatives considered**: compute the events in `ChartScreen` once per candle list and pass them in (the visible span
and the empty area change with every pan, so the screen would have to know the viewport); one mark per candle whose span
contains an event (needs the same search, and a mark at the candle centre instead of the moment breaks FR-002's
alignment with drawings).

## D5. The look and place of a mark

**Decision**: a circle of radius 5 px centred `5 + 3` px above `layout.priceBottom` at the event's x, in the chart's
text colour: a filled disc for the new moon, a ring (1.5 px stroke) for the full moon. Painted inside the price pane's
clip after the band fill and before the candles, so a candle that reaches the bottom (a moved range, 022) stays on top.
Constants `CandleChartPainter.moonMarkRadius` and `moonMarkInset`.

**Rationale**: the owner chose a small symbol at the bottom edge with no line (clarification 2) and a fixed size even
when marks touch (clarification 4). The bottom edge belongs to the time axis, not to a price, so it holds after the pane
was moved (edge case). The text colour follows the theme and does not compete with candle, indicator or drawing colours.
The fitted range's padding leaves room for the 13 px the mark needs on usual pane heights.

**Alternatives considered**: a glyph (🌑 / 🌕 or a moon icon font: emoji rendering differs between Android and the web
and between fonts); marks on the time axis strip (the axis labels use that space); yellow marks (yellow is in the
indicator palette).

## D6. The legend text

**Decision**: with the crosshair on candle `i` (`_selected` not null), `_CandleChartState` looks for an event in the
candle's span `[candles[i].time, end)` where `end` is the next candle's start, or `time + interval` for the newest
candle (`ChartFrame.slotEnd(i)`), with `moonPhaseIn(start, end)`. When there is one, `_Legend` adds
`Text(strings.moonPhaseLegend(strings.moonPhaseName(phase), formatUtcMoment(time)), key: Key('moon-legend'))`, for
example `Full moon 2026-12-24 01:28 UTC`. Without the crosshair, or with marks off, nothing is added.

**Rationale**: the span is the candle's slot on the time axis, so the legend names exactly the phase whose mark lies in
the candle's slot (a moment at a candle's start belongs to that candle, edge case 1). A `Text` in the legend is read by
screen readers in the current language (US3 scenario 3). Minutes are enough for a 10-minute accuracy; seconds would
suggest more precision than FR-003 promises. `formatUtcMoment()` rounds to the nearest minute.

**Alternatives considered**: a tooltip on tapping a mark (taps on the chart select drawings; another hit target in the
price pane); `semanticsBuilder` on the painter for every mark (every mark announced as the user pans; the legend is the
place the chart already speaks from).

## D7. The setting

**Decision**: a stored `bool` under the new key `moonPhases` (`SettingsStore.loadMoonPhases()` → `bool?`, a missing or
non-bool value is null; `saveMoonPhases(bool)`), `AppState.moonPhases` (default false) and `AppState.setMoonPhases(bool)`
following the mutator convention (unchanged → true without notifying or writing; changed → update, notify, write). The
switch is a header row with `Key('moon-switch')` and a hint ("on every chart") in the indicator sheet, right after the
Bollinger Bands section (the other price pane overlay). `ChartScreen._buildChart()` passes `state.moonPhases` to
`CandleChart`, which passes it to the painter.

**Rationale**: the owner chose one switch for every chart (clarification 3) and FR-005 keeps it out of "Reset this
chart" / "Make default", so it cannot be a field of `IndicatorSetup` (which those two copy and replace). The language
and drawing styles are app-wide settings stored the same way. `_buildChart()` already listens to the state, so the switch
takes effect at once on every open chart (US2 scenario 1).

**Alternatives considered**: a field of `IndicatorSetup` with a sync to every symbol (fights reset and make default, and
writes every `setup.<SYMBOL>`); a button in the chart's tool row (the spec places it with the overlays); a setting in the
watchlist menu (away from the chart, against SC-002's two taps).

## D8. Performance test

**Decision**: `test/widget/moon_phase_perf_test.dart` (a timing test, run alone with the other `*_perf_test.dart`):
paints `CandleChartPainter` on 1 000 daily candles and on 1 000 weekly candles, all in view, with marks off and on, many
rounds each, and requires the median paint with marks to be at most 1 ms more than without.

**Rationale**: SC-003 / FR-009 as written; the weekly chart is the case with the most events in view. It follows the
012 / 013 / 022 timing tests (medians, run alone).

**Alternatives considered**: timing `moonPhaseEvents()` alone (misses the drawing cost).

## D9. Integration tests

**Decision**: none. The feature adds no wrapper: computing, painting, the setting and the legend are all reachable by
`flutter test`; `SharedPreferences` is already covered.

**Rationale**: Constitution II asks for integration tests of thin wrappers around code `flutter test` cannot reach; there
is none here.
