# Data Model: Vertical Date Lines

**Feature**: `025-vertical-date-lines` | **Date**: 2026-12-08 | **Research**: [research.md](research.md)

## DatePeriod (enum, `lib/models/date_period.dart`)

| Value | Starts at (UTC) | Used for intervals (D1) |
| --- | --- | --- |
| `day` | 00:00 | up to 1 hour (15m, 1h) |
| `week` | Monday 00:00 | above 1 hour, below 1 day (4h) |
| `month` | the 1st, 00:00 | 1 day up to below 1 week (1d) |
| `year` | January 1st, 00:00 | 1 week and more (1w) |

No display text: the lines carry no label (FR-004).

## Functions (pure, `lib/models/date_period.dart`)

| Function | Result |
| --- | --- |
| `DatePeriod datePeriodFor(Duration interval)` | The period of the table above. |
| `List<DateTime> periodStarts(DateTime from, DateTime to, DatePeriod period)` | Every UTC start `t` of `period` with `from ≤ t < to`, ascending; empty when `to ≤ from`. Arguments in local time are taken by their UTC moment. Months and years by calendar arithmetic (D1). |

Invariants (tested, contract D2): consecutive day starts are 24 h apart, week starts 7 days apart and on Mondays,
month starts on the 1st with 28–31 days between them, year starts on January 1st with 365 or 366 days between them.

## Setting `dateLines` (app-wide)

| Layer | Member | Rule |
| --- | --- | --- |
| `SettingsStore` | `Future<bool?> loadDateLines()` | key `dateLines`; a missing or non-bool value → null |
| `SettingsStore` | `Future<void> saveDateLines(bool on)` | `setBool('dateLines', on)` |
| `AppState` | `bool get dateLines` | false until loaded; `load()` reads `loadDateLines() ?? false` |
| `AppState` | `Future<bool> setDateLines(bool on)` | always valid: unchanged → true, no notify, no write; changed → set, `notifyListeners()`, save, true |

State: `off` (default) ⇄ `on`, only through `setDateLines()`. `resetSymbol()`, `makeDefault()`, `removeSymbol()`,
`setMoonPhases()` and language changes leave it alone (FR-005).

## Chart inputs

| Class | Member | Rule |
| --- | --- | --- |
| `CandleChart` | `final bool showDateLines` (default false) | passed to the painter |
| `CandleChartPainter` | `final bool showDateLines` (default false) | compared in `shouldRepaint` |
| `CandleChartPainter` | `static const double dateLineDash = 4`, `dateLineGap = 4`, `dateLineWidth = 1` | D3 |
| `CandleChartPainter` | `Color get dateLineColor` | `textColor` at 35 % opacity (D3) |
| `CandleChartPainter` | `List<({DateTime time, double x})> dateLines(Size size)` | empty when off or without candles; otherwise one entry per `periodStarts(from, to, datePeriodFor(interval))` with `from = max(candles.first.time, frame.timeAt(0))`, `to = frame.timeAt(frame.chartWidth) + 1 ms`, `x = frame.xOfTime(time)` (D2) |

The switch field is `showDateLines` because Dart does not allow a field and the method `dateLines(Size)` to share a
name in one class; `CandleChart` uses the same name for symmetry.

## Texts (`AppStrings`, both languages)

| Member | English | Notes |
| --- | --- | --- |
| `dateLinesTitle` | `Date lines` | switch row title |
| `dateLinesHint` | `Day, week, month or year starts by interval, on every chart` | switch row hint: the setting is app-wide |

## Stored data

| Key | Type | Content |
| --- | --- | --- |
| `dateLines` | `bool` | Date lines on every chart (025); written by `setDateLines()` when it changes. Missing or not a bool: off |

No other key or format changes; nothing is migrated.
