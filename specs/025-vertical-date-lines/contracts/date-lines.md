# Contract: Vertical Date Lines

**Feature**: `025-vertical-date-lines` | **Data model**: [../data-model.md](../data-model.md)

The user-facing behaviour the tests hold the app to. Each rule names the test that checks it.

## Periods (D)

| Id | Rule | Test |
| --- | --- | --- |
| D1 | `datePeriodFor()`: 15m and 1h → `day`, 4h → `week`, 1d → `month`, 1w → `year` (FR-002). | `test/models/date_period_test.dart` |
| D2 | `periodStarts()` over 2009–2040 for each period: every start is at 00:00:00.000 UTC; days 24 h apart; weeks on Mondays, 7 days apart; months on the 1st, 28–31 days apart, January after December; years on January 1st, 365 or 366 days apart (leap years 2012, 2016, 2020, 2024, 2028, 2032, 2036, 2040). | same |
| D3 | Bounds `from ≤ t < to`: a start exactly at `from` is included, one exactly at `to` is not; `to ≤ from` gives none; adjacent spans `[a, b)` and `[b, c)` together give exactly the starts of `[a, c)`; a span inside one period gives none. | same |
| D4 | Arguments given in local time give the same starts as their UTC moments; every result is UTC. | same |
| D5 | Pure: no I/O, the same arguments give equal lists. | same (runs without any fake) |

## Painting (P)

| Id | Rule | Test |
| --- | --- | --- |
| P1 | Off (the default): `dateLines()` is empty and a recording canvas shows no date line points; every other paint call equals those with the lines on (FR-005, SC-004). | `test/widget/date_lines_test.dart` |
| P2 | On: one entry per period start of the visible span from the first candle's start, `x = frame.xOfTime(time)`; for each of 15m, 1h, 4h, 1d, 1w at the smallest and largest zoom the entries equal exactly `periodStarts(max(candles.first.time, frame.timeAt(0)), frame.timeAt(frame.chartWidth) + 1 ms, datePeriodFor(interval))` (data-model.md `CandleChartPainter.dateLines`), none missing or extra (FR-001, FR-002, SC-001, US1 scenarios 1–2). | same |
| P3 | A start inside a candle (January 1st in a weekly candle) gets the x between that candle's slot edges that `xOfTime()` gives; starts in the empty area right of the newest candle are included; none before the first candle; a start at the left or right plot edge is included (US1 scenarios 4–5, edge cases). | same |
| P4 | After a pan, a zoom or a live candle the entries are those of the new frame (US1 scenario 3). While a newly chosen interval loads and the previous interval's candles are still shown, the entries follow P2 with the chosen interval over the candles shown; once the new candles arrive they are those of the new candles (spec edge case). | same; the interval switch while loading in `test/widget/date_lines_flow_test.dart` |
| P5 | Each line is drawn at its `x` clamped to `0 … chartWidth` and spans `0 … plotHeight` (the price pane and every sub-pane, whatever their number and order), dashed `dateLineDash` / `dateLineGap`, width `dateLineWidth`, in `dateLineColor`; all date line points are painted in one call, the first call after the grid lines, the price axis labels drawn with them (right of the plot, so never crossed by a line) and the pane separators, so it precedes every later call: bands, moon marks, candles, overlays, drawings and their selection handles, sub-pane values and their axis labels, the crosshair, the last price label and the time labels; no text is drawn for them (FR-003, FR-004, US1 scenario 6, edge cases). | same (recording canvas, with moon marks, drawings, a selection, the crosshair and two sub-panes) |
| P6 | With the price range moved (022), with moon marks on (023) and with drawings and a selection: the lines are unchanged and the price range, sub-pane ranges, drawings, alert levels, crosshair values and the remembered view are the same with lines on and off; the gesture geometry is the same too: `ChartFrame.hitDrawing()`, `indexAt()` (through the viewport), `priceAt()` and `timeAt()` give equal results at the same points with lines on and off (FR-006, SC-004, edge cases). No candles: no lines. | same |

## Setting (S)

| Id | Rule | Test |
| --- | --- | --- |
| S1 | `Key('date-lines-switch')` in the indicator sheet, after the moon phase switch, is off by default; turning it on shows the lines at once, off removes them at once; two taps from the chart (indicators button, switch); with the lines on, tapping a drawing still selects it and a horizontal drag still pans the chart (US2 scenarios 1–2, SC-002, FR-006 gestures). | `test/widget/date_lines_flow_test.dart` |
| S2 | Turned on in one chart, every other chart (another symbol, another market, another interval) shows them (US2 scenario 3). | same |
| S3 | Stored under `dateLines`; a restart (new `AppState` on the same preferences) keeps it; a missing or non-bool value reads as off. | `test/state/app_state_test.dart`, `test/data/settings_store_test.dart` |
| S4 | "Reset this chart", "Make default" and the moon phase switch leave it unchanged (US2 scenario 4, FR-005). | `test/state/app_state_test.dart` |
| S5 | `setDateLines()` with the current value returns true without notifying or writing; a change notifies once and writes once. | same |
| S6 | The switch title and hint read in Traditional Chinese and English (US2 scenario 5, FR-007). | `test/widget/date_lines_flow_test.dart`; `test/l10n/app_strings_test.dart` (both texts present and different per language) |

## Performance (M)

| Id | Rule | Test |
| --- | --- | --- |
| M1 | One paint of 1 000 candles of each interval (15m, 1h, 4h, 1d, 1w; all in view, two sub-panes) costs at most 1 ms more with the lines on, median of 101 after a warm-up, run alone (FR-008, SC-003). | `test/widget/date_lines_perf_test.dart` |

## Not in scope

Hand-placed vertical lines (a later feature), labels on the lines or the time axis, other periods (quarters, hours),
user-chosen periods, local or exchange time zones, thinning lines when zoomed out.
