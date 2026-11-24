# Per-Symbol Indicator Settings and Remembered Chart Views (legacy design format)

- Date: 2026-11-23
- Branch: `007-per-symbol-settings`
- Status: Draft

> Required for every feature (Constitution "Dual Design Documents"). Written from the spec, without copying from
> `plan.md`, so `format-comparison.md` can compare the two. The Spec Kit artifacts remain authoritative for
> implementation.

## Background and Goals

Roadmap item 2. Today the app has one indicator setup for every chart, and every chart opens at the default zoom aligned
with the newest candle. The owner follows several markets with different indicators and keeps redoing the same zoom and
scroll. After this change:

- each chart (symbol + interval) opens the way it was left: the same number of candles, ending at the same candle, or at
  the newest candle when it was left there;
- each symbol has its own indicators, shared by its intervals, and a symbol opened for the first time starts from a
  default setup;
- one symbol can be reset, and any symbol's setup can be made the default.

Reference: TradingView keeps chart layouts per chart and offers "save as default" for indicator templates. Only the
behaviour is borrowed here, not its UI.

## Requirements and Constraints

- **Functional**
  - Remember the view per symbol + interval: the number of candles shown and the position, by time.
  - Remember the setup per symbol: moving averages, Bollinger Bands, volume, Delta, CVD, RSI, MACD and the pane order.
  - The first open of a symbol copies the default setup.
  - The old single setup becomes the default on update, with nothing lost.
  - Reset one symbol, and make a symbol's setup the default, each with a confirmation.
  - New texts in both languages.
- **Non-functional**
  - Survive a restart and a web reload.
  - 200 remembered charts must not slow down the start of the app or the opening of a chart.
  - Unreadable data affects only its own symbol or chart.
- **Constraints**
  - Indicator calculations stay pure functions.
  - No provider package: state is passed through constructors.
  - SharedPreferences is the only storage.
  - The live behaviour of 005 (`viewResetCount`, `follow()`, the empty area) stays.
  - No new package (Constitution IV).

## Options

| Option | Approach | Pros | Cons |
| --- | --- | --- | --- |
| A | Extend `AppState`: the default setup, a map of setups per symbol and a map of views per chart; mutators take the symbol | one state object, as today; one place to load and save | `AppState` grows; view saving goes through a notifier that has no reason to notify |
| B | Setups per symbol in `AppState`; views in a separate plain class `ChartViewMemory` (no `ChangeNotifier`), passed down like the repository | views never trigger rebuilds; a small class that is easy to test; `AppState` only gains setups | one more object to construct in `main.dart` and pass through `FinChartApp` → `ChartScreen` |
| C | One JSON document per symbol holding both the setup and the views of all its intervals | one key per symbol; a reset removes one key | every gesture rewrites the symbol's whole document; a corrupt document loses setup and views together |

**Choice**: Option B. Views are written often, at the end of every gesture, and are read only when a chart loads, so they
do not belong in a `ChangeNotifier` that the whole UI listens to. Setups are displayed state, so they stay in `AppState`.
Option C ties two kinds of data that change at very different rates.

## Design

### Component diagram

```mermaid
flowchart TB
  subgraph app
    M["main.dart"]:::changed
    APP["FinChartApp"]:::changed
  end
  subgraph screens
    CS["ChartScreen"]:::changed
  end
  subgraph widgets
    CC["CandleChart"]:::changed
    VP["ChartViewport (pure)"]:::changed
    IS["IndicatorSheet"]:::changed
  end
  subgraph state
    AS["AppState (default + per-symbol setups)"]:::changed
    VM["ChartViewMemory (views per chart)"]:::new
  end
  subgraph models
    SU["IndicatorSetup"]:::new
    RV["SavedView"]:::new
  end
  subgraph data
    SS["SettingsStore"]:::changed
  end
  M --> AS
  M --> VM
  APP --> CS
  CS --> AS
  CS --> VM
  CS --> CC
  CS --> IS
  CC --> VP
  VP ..> RV
  IS --> AS
  AS --> SS
  VM --> SS
  AS ..> SU
  VM ..> RV
  classDef new fill:#1b5e20,stroke:#66bb6a,color:#fff
  classDef changed fill:#0d47a1,stroke:#42a5f5,color:#fff
```

### Flow diagram

Opening a chart and leaving it:

```mermaid
flowchart TD
  A["Open symbol S, interval I"] --> B{"S has its own setup?"}
  B -- no --> C["Copy the default setup to S and save it"]
  B -- yes --> D["Use S's setup"]
  C --> D
  D --> E["Load candles"]
  E --> F{"Saved view for S + I?"}
  F -- no --> G["Default view: 120 candles at the newest"]
  F -- yes --> H{"Saved at the newest candle?"}
  H -- yes --> I["Align with the newest candle, keep the empty area"]
  H -- no --> J["End at the candle with the saved time, or the nearest earlier one"]
  G --> K["Clamp and show"]
  I --> K
  J --> K
  K --> L["User drags, pinches or wheels"]
  L --> M["Gesture ends: save the view for S + I"]
  K --> N["Live candle"]
  N --> O["follow() as in 005, nothing saved"]
```

Reset and "use as default":

```mermaid
flowchart TD
  R["Indicator sheet: Reset"] --> RC{"Confirm?"}
  RC -- no --> X["Nothing changes"]
  RC -- yes --> R1["S's setup := copy of the default"]
  R1 --> R2["Forget the views of all intervals of S"]
  R2 --> R3["Close the sheet; the chart shows the default view"]
  D0["Indicator sheet: Use as default"] --> DC{"Confirm?"}
  DC -- no --> X
  DC -- yes --> D1["Default := S's setup; other symbols unchanged"]
```

### Class diagram (inheritance and dependencies)

```mermaid
classDiagram
  class ChangeNotifier
  class AppState {
    -IndicatorSetup _default
    -Map~String, IndicatorSetup~ _setups
    +IndicatorSetup setupFor(String symbol)
    +Future~void~ ensureSetup(String symbol)
    +Future~bool~ setRsi(String symbol, RsiConfig config)
    +Future~void~ resetSetup(String symbol)
    +Future~void~ useAsDefault(String symbol)
  }
  class ChartViewMemory {
    -Map~String, SavedView~ _views
    +SavedView? viewOf(String symbol, String interval)
    +Future~void~ remember(String symbol, String interval, SavedView view)
    +Future~void~ forgetSymbol(String symbol)
    +Future~void~ load()
  }
  class IndicatorSetup {
    +List~IndicatorConfig~ indicators
    +BollingerConfig bollinger
    +VolumeConfig volume
    +DeltaConfig delta
    +CvdConfig cvd
    +RsiConfig rsi
    +MacdConfig macd
    +List~ChartPane~ paneOrder
    +copyWith()
    +toJson()
    +fromJson()$
  }
  class SavedView {
    +double candles
    +DateTime? endTime
    +double emptyArea
  }
  class ChartViewport {
    +SavedView toSaved(List~Candle~ candles)
    +ChartViewport fromSaved(SavedView? view, List~Candle~ candles)$
  }
  class CandleChart {
    +SavedView? savedView
    +ValueChanged~SavedView~? onViewSaved
  }
  class ChartScreen
  class IndicatorSheet
  class SettingsStore
  ChangeNotifier <|-- AppState
  AppState *-- IndicatorSetup
  ChartViewMemory *-- SavedView
  AppState --> SettingsStore
  ChartViewMemory --> SettingsStore
  ChartScreen --> AppState
  ChartScreen --> ChartViewMemory
  ChartScreen ..> CandleChart : builds
  ChartScreen ..> IndicatorSheet : opens
  IndicatorSheet --> AppState
  ChartScreen ..> ChartViewMemory : forgetSymbol on reset
  CandleChart ..> ChartViewport : uses
  ChartViewport ..> SavedView : converts
```

### Data and persistence

| Key | Content | Notes |
| --- | --- | --- |
| `setupDefault` | `IndicatorSetup` JSON with a version | absent → built from the old keys; unreadable → built-in defaults |
| `setup:<SYMBOL>` | `IndicatorSetup` JSON with a version | one key per symbol, so corruption stays local |
| `view:<SYMBOL>:<interval>` | `{"v":1,"candles":40,"endTime":<ms>|null,"emptyArea":0}` | written at the end of a gesture |
| old keys `indicators`, `macd`, … | unchanged | read only while `setupDefault` is absent; no longer written; kept for a downgrade |

Corrupt or future-version values are skipped when loading, so the symbol or chart falls back to the default.

## Impact on Existing Code

- **Models**: new `lib/models/indicator_setup.dart` and `lib/models/saved_view.dart`.
- **State**: new `lib/state/chart_view_memory.dart`. `AppState` drops the global indicator fields and getters, and its
  mutators take the symbol.
- **Storage**: `SettingsStore` gains the setup and view keys. The old savers go; the old loaders remain for the update.
- **Chart**:
  - `ChartViewport` gains the two conversions.
  - `CandleChart` gains `savedView` (applied on `viewResetCount`) and `onViewSaved` (`onScaleEnd`, wheel).
  - `ChartScreen` reads the setup of its symbol and wires the view memory.
- **Wiring**: `main.dart`, `FinChartApp` and `ChartScreen` construct and pass `ChartViewMemory`.
- **Indicator sheet**: `IndicatorSheet` gets the symbol and the two buttons with dialogs.
- **Texts**: `AppStrings` gains the texts in both languages.
- **Compatibility**: old settings become the default without a migration step.

## Test Plan

- **Unit tests**
  - `IndicatorSetup` and `SavedView` JSON: round trips, missing members, unknown version.
  - `ChartViewport` conversions: at the newest candle with and without an empty area, scrolled back, saved candle no
    longer loaded, rotation-independent candle count.
- **State / persistence**
  - `AppState`: isolation across symbols, copy on first open, reset, use as default, old keys becoming the default.
  - `ChartViewMemory`: remember, reload from the store, forget a symbol, skip a corrupt key.
- **Widget flows**
  - Leave and reopen a chart.
  - Switch intervals.
  - Restart with the same mock preferences.
  - Two symbols with different indicators.
  - Reset, with cancel and with confirm.
  - Use as default, then open a new symbol.

## Open Items

- Whether "reset" should forget the views of all intervals of the symbol or only the one on screen. Assumed: all of them.

## Decision Log

- 2026-11-23: Option B chosen in this document; the Spec Kit plan (authoritative for implementation) chose Option A, keeping
  the views in `AppState` with a `saveView()` that never notifies. That removes the cons of A named above (no rebuild on
  save) and avoids the extra constructor parameter of B. Implemented as A: no `ChartViewMemory`, `main.dart` and `app.dart`
  unchanged.
- 2026-11-23: open item resolved: a reset forgets the views of every interval of the symbol (spec updated during
  `/speckit-analyze`).
- 2026-11-24: implemented and checked (`scripts/check.sh` passes, 464 tests); manual validation passed. Two mechanisms not in
  this document were needed: an open chart returns to the default view after a reset through a counter added to
  `viewResetCount`, and no view is saved while a load runs (the previous interval's candles are still on screen).
