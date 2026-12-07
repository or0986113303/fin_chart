# Contract: Moon Phase Marks

**Feature**: `023-moon-phase-marks` | **Data model**: [../data-model.md](../data-model.md)

The user-facing behaviour the tests hold the app to. Each rule names the test that checks it.

## Computation (C)

| Id | Rule | Test |
| --- | --- | --- |
| C1 | `moonPhaseEvents(2009-01-01, 2041-01-01)` pairs one to one with the recorded table (same count, same phase in the same order) and every moment is within 10 minutes of its entry (FR-003, SC-001). | `test/models/moon_phase_test.dart` |
| C2 | Events are in time order, alternate new / full, consecutive events of one phase are 29.2–29.9 days apart and a new and the next full moon 13.5–16.0 days apart, over 1990–2060. | same |
| C3 | `from ≤ time < to`: an event exactly at `from` is included, one exactly at `to` is not; `to ≤ from` gives none; adjacent spans `[a, b)` and `[b, c)` together give exactly the events of `[a, c)`. | same |
| C4 | `moonPhaseIn(start, end)` returns the event of the span or null, with the same bounds as C3. | same |
| C5 | No network: the computation uses no I/O (it is a pure function of its arguments). | same (runs without any fake) |

## Marks (M)

| Id | Rule | Test |
| --- | --- | --- |
| M1 | Marks off (the default): `moonMarks()` is empty and a recording canvas shows no mark circle; every other paint call equals those with marks on (FR-001, US1 scenario 4). | `test/widget/moon_phase_marks_test.dart` |
| M2 | Marks on: one mark per event of the visible time span, `x = frame.xOfTime(event.time)` (the same x a drawing at that moment has; an event exactly at a candle's start at that slot's left edge), `y = layout.priceBottom − 8` (FR-002, edge case 1). | same |
| M3 | The span includes the empty area right of the newest candle (US1 scenario 3) and excludes moments before the first candle; a mark whose centre lies within the radius outside the plot is kept and clipped by the pane; without candles there are no marks and the "no data" text shows (edge cases). | same |
| M4 | On every interval (15m, 1h, 4h, 1d, 1w) and at the smallest and largest zoom, every event in view appears exactly once (SC-004, US1 scenario 5). | same |
| M5 | After a pan, a zoom or a live candle the marks are at `xOfTime()` of the new frame (US1 scenario 2). | same |
| M6 | With the price range moved (022) the marks keep `y = priceBottom − 8`; the price range, sub-panes, drawings, alert levels and the remembered view are the same with marks on and off (FR-006). | same |
| M7 | New moon: filled circle; full moon: stroked circle; radius 5 px at every zoom; no line is drawn for a mark; every mark is painted before the first candle, so candles stay on top (FR-002, clarification 4, US1 "do not cover the candles"). | same (recording canvas) |
| M8 | A frame on 1 000 candles (daily and weekly, all in view) costs at most 1 ms more with marks on (FR-009, SC-003). | `test/widget/moon_phase_perf_test.dart` |

## Legend (L)

| Id | Rule | Test |
| --- | --- | --- |
| L1 | Marks on, crosshair on a candle whose span `[time, slotEnd)` holds an event: `Key('moon-legend')` shows `moonPhaseLegend(name, formatUtcMoment(time))` (FR-008, US3 scenario 1). | `test/widget/moon_phase_flow_test.dart` |
| L2 | No crosshair, a crosshair on a candle without an event, or marks off: no `Key('moon-legend')` (FR-008, US3 scenario 2). | same |
| L3 | An event exactly at a candle's start belongs to that candle, not the one before (edge case 1). | same |
| L4 | In both languages the legend and the switch use that language's texts, and the legend is in the semantics tree (FR-007, US2 scenario 5, US3 scenario 3). | same |

## Setting (S)

| Id | Rule | Test |
| --- | --- | --- |
| S1 | `Key('moon-switch')` in the indicator sheet is off by default; turning it on shows marks at once, off removes them at once (US2 scenario 1, SC-002: indicators button, switch). | `test/widget/moon_phase_flow_test.dart` |
| S2 | Turned on in one chart, every other chart (another symbol, another market, another interval) has marks (US2 scenario 2). | same |
| S3 | Stored under `moonPhases`; a restart (new `AppState` on the same preferences) keeps it; a missing or non-bool value reads as off (US2 scenario 3). | `test/state/app_state_test.dart`, `test/data/settings_store_test.dart` |
| S4 | "Reset this chart" and "Make default" leave it unchanged (US2 scenario 4, FR-005). | `test/state/app_state_test.dart` |
| S5 | `setMoonPhases()` with the current value returns true without notifying or writing; a change notifies once and writes once. | same |

## Not in scope

Other phases (quarters), moon rise and set, eclipses, local time zones, user-placed vertical lines (a later feature),
marks in sub-panes.
