# Moon Phase Marks (legacy design format)

- Date: 2026-12-07
- Branch: `023-moon-phase-marks`
- Status: Implemented

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec on its own, without copying
> from `plan.md`, so `format-comparison.md` can compare the two. Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Some traders look for price turns near new and full moons. Today the user has to look the dates up elsewhere and find
the candles by eye. With this feature a chart can show, on any symbol and interval, a small moon symbol at the bottom of
the price pane at every new and full moon moment in view, upcoming ones in the empty area included. A long press on a
candle that holds a phase moment tells which phase and when (UTC). One switch for the whole app, off by default.

## Requirements and Constraints

- Functional
  - New and full moons only; each one marked once at its moment, on every interval and zoom; no line across the pane;
    the two phases look different.
  - Marks follow pans, zooms, live candles and the empty area; nothing before the first loaded candle.
  - One app-wide switch in the indicator settings, kept across restarts, untouched by "Reset this chart" and
    "Make default".
  - Legend with the crosshair: phase name and UTC moment; nothing without the crosshair.
  - English and Traditional Chinese texts.
- Non-functional
  - Within 10 minutes of published moments for 2009–2040; computed on the device, offline.
  - At most 1 ms more per frame on 1 000 candles.
- Constraints
  - Chart geometry only through `ChartFrame` (moment → x shared with drawings, 009).
  - Pure, Flutter-free logic for calculations, with unit tests; no new packages unless the SDK cannot do it.
  - Texts only through `AppStrings`; models carry no display text.
  - The price range is never changed by anything but candles, indicators and the user's move (022).

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Meeus's phase algorithm (chapter 49) evaluated in the painter for the visible time span on every paint | Always exactly the span in view, empty area included; no extra state | The painter calls the astronomy model; work repeated each frame (small) |
| B | Same algorithm, evaluated once per candle list by `ChartScreen` for `[first candle start, newest start + (count / 2 + 1) × interval)` (the whole span the viewport can ever show, the empty area being at most half the visible candles) and passed to `CandleChart` as `List<MoonPhaseEvent>`; the painter only maps them to x and skips those outside the plot | The painter stays a function of its inputs like overlays and bands; the events are computed once per load or live candle, not per frame; the legend reads the same list | `ChartScreen` must know how far the empty area can reach; a list of up to about 500 events kept per chart |
| C | A table of moments for 2009–2040 bundled with the app | Exact to the published minute | Ends in 2040; nothing before 2009; data to maintain; still needs a check |

**Choice**: Option B, because it keeps the painter's inputs complete (as overlays, bands and drawings are), computes
the events once per candle list instead of once per frame, and gives the legend the same list the marks come from.
Option C fails the "any date" need and option A puts a model call into every frame for no visible gain.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph models
    MP["moon_phase.dart (MoonPhase, MoonPhaseEvent, moonPhaseEvents())"]:::new
  end
  subgraph data
    SS["SettingsStore (moonPhases key)"]:::changed
  end
  subgraph state
    AS["AppState (moonPhases, setMoonPhases())"]:::changed
  end
  subgraph screens
    CS["ChartScreen (events per candle list)"]:::changed
  end
  subgraph widgets
    IS["IndicatorSheet (moon switch)"]:::changed
    CC["CandleChart / CandleChartPainter (marks, legend line)"]:::changed
  end
  subgraph l10n
    STR["AppStrings (switch, phase names, legend)"]:::changed
  end
  AS --> SS
  CS --> AS
  CS --> MP
  CS --> CC
  IS --> AS
  CC --> STR
  IS --> STR
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

```mermaid
flowchart TD
  A["User turns the moon switch on in the indicator sheet"] --> B["AppState.setMoonPhases(true): notify, store moonPhases"]
  B --> C["Every open ChartScreen rebuilds (ListenableBuilder on the state)"]
  C --> D{"moonPhases on and candles loaded?"}
  D -- no --> E["CandleChart without events: chart as today"]
  D -- yes --> F["events = moonPhaseEvents(first start, newest start + (count / 2 + 1) × interval)<br/>(kept until the candle list changes)"]
  F --> G["CandleChart(moonEvents: events)"]
  G --> H["Painter: for each event, x = frame.xOfTime(time);<br/>skip when outside the plot; draw disc / ring at the pane bottom"]
  G --> I{"Crosshair on a candle?"}
  I -- yes --> J["Event with candle start ≤ time < next start (or start + interval)?"]
  J -- yes --> K["Legend: phase name + UTC moment"]
  J -- no --> L["Legend as today"]
  I -- no --> L
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class MoonPhase {
    <<enumeration>>
    newMoon
    fullMoon
  }
  class MoonPhaseEvent {
    +MoonPhase phase
    +DateTime time
  }
  class AppState {
    +bool moonPhases
    +setMoonPhases(bool on) Future~bool~
  }
  class SettingsStore {
    +loadMoonPhases() Future~bool?~
    +saveMoonPhases(bool on) Future~void~
  }
  class CandleChart {
    +List~MoonPhaseEvent~ moonEvents
  }
  class CandleChartPainter {
    +List~MoonPhaseEvent~ moonEvents
  }
  MoonPhaseEvent --> MoonPhase
  AppState --> SettingsStore
  CandleChart --> MoonPhaseEvent
  CandleChart ..> CandleChartPainter : creates
  CandleChartPainter ..> ChartFrame : xOfTime()
  ChartScreen ..> AppState : moonPhases
  ChartScreen ..> MoonPhaseEvent : moonPhaseEvents()
  IndicatorSheet ..> AppState : setMoonPhases()
```

### Data and persistence

- New key `moonPhases` (bool), default off; a missing or non-bool value is off. Not part of `IndicatorSetup`, so reset
  and make default never touch it; no migration.
- The events are computed, kept only in `ChartScreen` for the current candle list, never stored.

## Impact on Existing Code

- `lib/models/moon_phase.dart` (new): the algorithm (mean lunation + periodic and planetary terms, then TT → UTC),
  `moonPhaseEvents(from, to)`.
- `lib/data/settings_store.dart`, `lib/state/app_state.dart`: the setting.
- `lib/screens/chart_screen.dart`: computes the events when on (memoized on the candle list and interval), passes them.
- `lib/widgets/candle_chart.dart`: `moonEvents` on the widget and painter (compared in `shouldRepaint` by identity),
  the marks in the clipped price pane, the legend line.
- `lib/widgets/indicator_sheet.dart`: the switch row.
- `lib/l10n/*`: four texts; `lib/util/format.dart`: a UTC date-and-time format.
- Stored data of earlier versions is unaffected.

## Test Plan

- Unit tests: computed moments against a recorded table of published moments for 2009–2040 (≤ 10 minutes, one to one);
  span bounds; alternation and spacing; the UTC format.
- State / persistence: default off, set and reload, unchanged value neither notifies nor writes, reset and make default
  keep it, unreadable stored value.
- Widget flows: switch on / off in the sheet changes the chart at once; another symbol and interval show marks; marks at
  `xOfTime()` of each event, once, in the empty area too, not before the first candle; marks stay at the bottom after a
  vertical price move; legend with and without the crosshair, in both languages; paint cost with 1 000 candles.

## Open Items

- How far right the events must reach: the empty area is at most half the visible candles, and the visible count at
  most the candle count, so `count / 2 + 1` intervals past the newest start is enough; to be checked against
  `ChartViewport.clamp()` during implementation.
- Mark colour and size: a neutral colour from the theme, about 10 px across.

## Decision Log

Where the implementation differs from this design, and why.

- 2026-12-07: the events are computed by the painter for the visible span on every paint (`moonMarks()`), not by
  `ChartScreen` once per candle list (option B here). The Spec Kit plan chose this (research D4) and the timing test
  showed the cost small (at most about 0.4 ms for 477 marks on 1 000 weekly candles); `ChartScreen` only passes the
  switch, so the open item on how far the empty area reaches was not needed.
- Marks: radius 5 px, 3 px above the pane bottom, in the chart's text colour, painted after the band fill and before
  the candles (the open item on colour and size).
- Status: Implemented.
