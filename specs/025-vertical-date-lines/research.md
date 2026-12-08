# Research: Vertical Date Lines

**Feature**: `025-vertical-date-lines` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

No open questions remained after the owner's three answers (2026-12-08); the decisions below settle how.

## D1. Period starts: a pure model

**Decision**: a new pure file `lib/models/date_period.dart`:

- `enum DatePeriod { day, week, month, year }`;
- `DatePeriod datePeriodFor(Duration interval)`: up to one hour → `day`; above one hour up to one day exclusive → `week`;
  one day up to less than a week → `month`; a week or more → `year` (15m, 1h → day; 4h → week; 1d → month; 1w → year,
  FR-002; a future interval falls into the nearest band);
- `List<DateTime> periodStarts(DateTime from, DateTime to, DatePeriod period)`: every UTC period start `t` with
  `from ≤ t < to`, in order; empty when `to ≤ from`. Days start at 00:00 UTC, weeks on Monday 00:00 UTC, months on the
  1st, years on January 1st.

The first start is found by truncating `from` to its period (`DateTime.utc(y, m, d)`, minus `weekday − 1` days for
weeks, `DateTime.utc(y, m)`, `DateTime.utc(y)`) and stepping one period forward when it lies before `from`; the next
ones by calendar arithmetic (`DateTime.utc(y, m + 1)` normalises December to January), never by adding a fixed
`Duration` to months and years.

**Rationale**: as `moon_phase.dart` (023): a computed series of moments that the painter asks for the visible span;
pure, so the boundaries are unit-tested without widgets (contract D1–D5). Not under `lib/indicators/`, whose functions
return one value per candle.

**Alternatives considered**: marking candles whose start opens a period (no line inside a weekly candle for January 1st,
spec US1 scenario 4; and Hyperliquid's or other sources' candles need not start on period boundaries); adding fixed
durations (wrong for months and years, and DST-free UTC makes calendar arithmetic exact anyway).

## D2. Where the painter asks for them

**Decision**: `CandleChartPainter.dateLines(Size size)` → `List<({DateTime time, double x})>`: empty when the switch
(`showDateLines`) is off or there are no candles; otherwise `periodStarts(from, to, datePeriodFor(interval))` with
`from = max(first candle start, frame.timeAt(0))` and `to = frame.timeAt(chartWidth)` advanced by one millisecond, so
a boundary exactly at either plot edge is included (spec edge case), and `x = frame.xOfTime(time)`. `paint()` and the
tests use the same list (as `moonMarks()`).

**Rationale**: one geometry for everything time-based (009 research D3): `xOfTime()` interpolates within a candle and
extrapolates by the interval into the empty area, so a boundary inside a weekly candle (US1 scenario 4) and in the
empty area (scenario 5) land where a drawing at that moment would. Computing per paint keeps nothing in sync: pans,
zooms and live candles simply produce a new frame (scenario 3).

**Alternatives considered**: computing once per candle list in `ChartScreen` (the empty area depends on the view, so it
would need the viewport; 023 rejected the same); a cache in the painter (at most a few dozen boundaries per paint, see
D5).

## D3. Painting: behind everything, across every pane

**Decision**: in `paint()`, right after the grid and the pane separators and before the price pane's clip: for each
date line, a dashed vertical line from the top of the plot (`0`) to the bottom of the last pane (`plotHeight`), its x
clamped to the plot width (`0 … chartWidth`: the extra millisecond of D2 can put the last start a fraction of a pixel
past the right edge, and no clip is active at this step). Dash 4 px, gap 4 px, stroke 1 px, colour `textColor` at 35 % opacity
(the getter `dateLineColor`), all dashes of all lines in one `drawRawPoints(PointMode.lines, …)` call. Bands, moon marks,
candles, overlays, drawings, sub-pane values, the crosshair and labels are painted afterwards, so the lines are behind
all of them (FR-003, US1 scenario 6). No label (FR-004).

**Rationale**: the price pane and every sub-pane share the x axis, so one pass before the per-pane clips reaches all
of them, and the moved price range (022) is irrelevant because the line spans the full pane height. The grid colour
(`0xFF333333`-like) is too close to the background to be seen dashed; the text colour at 35 % is faint but readable on
the dark theme and lighter than every series colour. One raw-points call keeps the cost flat (D5).

**Alternatives considered**: drawing per pane inside each clip (six passes, same result); solid lines (read as grid
lines or drawings; the request is a separator); lines in the time axis area too (the axis labels sit there).

## D4. The switch: app-wide, like the moon phases

**Decision**: key `dateLines` (`bool`) in `SettingsStore` (`loadDateLines()` / `saveDateLines()`), `AppState.dateLines`
/ `setDateLines(bool)` with the moon phase rules (unchanged → true without notify or write; changed → set, notify,
save), read in `load()` with default false. `IndicatorSheet` row `Key('date-lines-switch')` right after the moon phase
switch, with `dateLinesTitle` and `dateLinesHint`. `ChartScreen._buildChart()` passes `state.dateLines` as
`CandleChart.showDateLines` → `CandleChartPainter.showDateLines` (compared in `shouldRepaint`).

**Rationale**: the owner chose one switch for the whole app (clarification 3), outside `IndicatorSetup` so "Reset this
chart" and "Make default" leave it (FR-005); CLAUDE.md names the moon phase switch as the pattern for "a future
app-wide overlay".

**Alternatives considered**: a field of `IndicatorSetup` (per symbol; rejected by the owner); one combined "chart
overlays" setting with the moon phases (would change 023's stored key).

## D5. Cost

**Decision**: no cache, no thinning. The number of lines in view is small: with every one of 1 000 candles in view,
15m → 11 days, 1h → 42, 4h → 24 weeks, 1d → 33 months, 1w → 20 years; at most about 50 including the empty area. Each
line of a 600 px plot has about 75 dashes, so at most about 4 000 points in one call. Timing test M1: one paint of
1 000 candles of each interval with all in view, lines on vs off, at most 1 ms more (SC-003), run alone like the other
timing tests.

**Rationale**: 024 showed that per-item allocation per paint is what costs; here the work is a few dozen `DateTime`
values and one points list.

## D6. Texts

| Member | English | Traditional Chinese (resource) |
| --- | --- | --- |
| `dateLinesTitle` | `Date lines` | the zh-Hant resource text for "date separators" |
| `dateLinesHint` | `Day, week, month or year starts by interval, on every chart` | the zh-Hant equivalent |

The Traditional Chinese wording is chosen in `lib/l10n/app_strings_zh_hant.dart` and shown to the owner for review.

## D7. Tests and wrappers

- `test/models/date_period_test.dart`: D1–D5 of the contract.
- `test/widget/date_lines_test.dart`: P1–P6 (geometry through `dateLines()`, painting through a recording canvas).
- `test/widget/date_lines_flow_test.dart`: S1, S2, S6 and the flows, the interval switch while loading (P4) included.
- `test/l10n/app_strings_test.dart`: `dateLinesTitle` / `dateLinesHint` present and different in both languages
  (supplements S6).
- `test/state/app_state_test.dart`, `test/data/settings_store_test.dart`: S3–S5.
- `test/widget/date_lines_perf_test.dart`: M1 (timing test, run alone).

No new thin wrapper: nothing touches a plugin, a service or a platform selector; no integration group changes.

## D8. Dependencies

None new (Constitution IV).
