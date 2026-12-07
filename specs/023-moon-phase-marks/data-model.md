# Data Model: Moon Phase Marks

**Feature**: `023-moon-phase-marks` | **Date**: 2026-12-07 | **Research**: [research.md](research.md)

## MoonPhase (enum, `lib/models/moon_phase.dart`)

| Value | Meaning | Lunation offset | Mark (D5) |
| --- | --- | --- | --- |
| `newMoon` | Sun and Moon at the same ecliptic longitude | `k` (integer) | filled disc |
| `fullMoon` | Sun and Moon 180° apart | `k + 0.5` | ring |

No display text: names go through `AppStrings.moonPhaseName(MoonPhase)`.

## MoonPhaseEvent (immutable, `lib/models/moon_phase.dart`)

| Field | Type | Rule |
| --- | --- | --- |
| `phase` | `MoonPhase` | |
| `time` | `DateTime` | UTC, millisecond resolution |

- Value equality and `hashCode` on both fields; `toString()` for test messages.
- Computed, never stored or sent anywhere.

## Functions (pure, `lib/models/moon_phase.dart`)

| Function | Result |
| --- | --- |
| `moonPhaseEvents(DateTime from, DateTime to)` | Every new and full moon with `from ≤ time < to`, in time order; empty when `to ≤ from`. Lunation numbers start one before the estimate for `from` and stop at the first event at or after `to`, so no event at either end is missed. |
| `moonPhaseIn(DateTime start, DateTime end)` | The first event with `start ≤ time < end`, or null (D6). |
| `moonPhaseMoment(double k)` | The UTC moment of lunation `k` (integer: new moon, `.5`: full moon) by Meeus chapter 49 minus ΔT (D1, D2); the function the others use, public for tests. |
| `deltaTSeconds(double year)` | The ΔT polynomial of D2, `year` clamped to 2005–2050. |

Invariants (tested, contract C2): events alternate new / full; consecutive events of one phase are 29.2–29.9 days
apart; a new moon and the next full moon are 13.5–16.0 days apart (so at most one event lies in a weekly candle).

## Setting `moonPhases` (app-wide)

| Layer | Member | Rule |
| --- | --- | --- |
| `SettingsStore` | `Future<bool?> loadMoonPhases()` | key `moonPhases`; a missing or non-bool value → null |
| `SettingsStore` | `Future<void> saveMoonPhases(bool on)` | `setBool('moonPhases', on)` |
| `AppState` | `bool get moonPhases` | false until loaded; `load()` reads `loadMoonPhases() ?? false` |
| `AppState` | `Future<bool> setMoonPhases(bool on)` | always valid: unchanged → true, no notify, no write; changed → set, `notifyListeners()`, save, true |

State: `off` (default) ⇄ `on`, only through `setMoonPhases()`. `resetSymbol()`, `makeDefault()`, `removeSymbol()` and
language changes leave it alone (FR-005).

## Chart inputs

| Class | Member | Rule |
| --- | --- | --- |
| `CandleChart` | `final bool moonPhases` (default false) | passed to the painter; read for the legend |
| `CandleChartPainter` | `final bool moonPhases` (default false) | compared in `shouldRepaint` |
| `CandleChartPainter` | `static const double moonMarkRadius = 5`, `moonMarkInset = 3` | D5 |
| `CandleChartPainter` | `List<({MoonPhaseEvent event, Offset center})> moonMarks(Size size)` | empty when off or without candles; otherwise one entry per event of `moonPhaseEvents(from, to)` (D4) with `center = (frame.xOfTime(time), layout.priceBottom − inset − radius)` |
| `ChartFrame` | `DateTime slotEnd(int index)` | the next candle's start, or `candles[index].time + interval` for the newest |

## Texts (`AppStrings`, both languages)

| Member | English | Notes |
| --- | --- | --- |
| `moonPhasesTitle` | `Moon phases` | switch row title |
| `moonPhasesHint` | `New and full moons, on every chart` | switch row hint: the setting is app-wide |
| `moonPhaseName(MoonPhase)` | `New moon` / `Full moon` | |
| `moonPhaseLegend(String name, String moment)` | `$name $moment UTC` | `moment` from `formatUtcMoment()` |

`formatUtcMoment(DateTime)` (`lib/util/format.dart`): `yyyy-MM-dd HH:mm` of the UTC moment rounded to the nearest
minute.

## Stored data

| Key | Type | Content |
| --- | --- | --- |
| `moonPhases` | `bool` | Moon phase marks on every chart (023); written by `setMoonPhases()` when it changes. Missing or not a bool: off |

No other key or format changes; nothing is migrated.
