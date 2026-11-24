# Research: Indicator Settings and Visible Range Remembered per Symbol and Interval

Feature: [spec.md](spec.md) · Plan: [plan.md](plan.md)

The spec has no open clarification. The two scope questions were answered on 2026-11-23: the setup is per symbol, and new
symbols copy a shared default setup. The decisions below settle the technical unknowns of the Technical Context.

## Decision 1: One value class for the indicator setup

- **Decision**: `IndicatorSetup` is an immutable class that bundles the existing configs and the pane order:
  - `List<IndicatorConfig> indicators`, `BollingerConfig`, `VolumeConfig`, `DeltaConfig`, `CvdConfig`, `RsiConfig`,
    `MacdConfig`;
  - `List<ChartPane> paneOrder`.

  It has `defaults` (today's built-in values), `copyWith`, `==`, and `toJson` / `fromJson`. `AppState` stores
  `IndicatorSetup` values, and every mutator builds a new one with `copyWith`.
- **Rationale**: copy on first open, reset and "use as default" are single assignments of a value. The setup has one JSON
  form, used both for `defaultSetup` and for each `setup.<SYMBOL>`.
- **Alternatives considered**:
  - Eight separate maps (`symbol → MacdConfig`, …): reset, copy and default need eight places each, and a new indicator
    type needs edits everywhere.
  - A mutable setup object shared by reference: a copy that is not deep would let one symbol's change leak into another
    (FR-006).

## Decision 2: The symbol is an explicit parameter of every mutator

- **Decision**:
  - The getters `AppState.indicators`, `macd`, … are removed. `setupFor(symbol)` returns the symbol's own setup, or the
    default setup when the symbol has none yet.
  - Every mutator takes the symbol first, for example `setRsi(String symbol, RsiConfig config)` and
    `movePaneBy(String symbol, ChartPane pane, int step)`. Validation and return values stay as they are; the one write is
    `setup.<SYMBOL>`.
- **Rationale**:
  - Removing the getters makes the analyzer find every place that still reads the global setup.
  - An explicit symbol keeps `AppState` free of a "current chart", which on the web would also have to follow reloads.
- **Alternatives considered**:
  - `AppState.currentSymbol` set by the chart page: it is hidden state, and a stale value would apply changes to the wrong
    symbol.
  - A per-symbol facade object (`state.forSymbol(s).setRsi(...)`): one more class, and listeners are still on `AppState`.
    It may be added later if call sites become noisy.

## Decision 3: The legacy setup is read as the default, not migrated

- **Decision**: the default setup is decided as follows.
  - `defaultSetup` key present and readable → that setup.
  - `defaultSetup` present but unreadable → `IndicatorSetup.defaults` (spec edge case).
  - `defaultSetup` absent → a setup built from the legacy keys (`indicators`, `bollinger`, `volume`, `delta`, `cvd`, `rsi`,
    `macd`, `paneOrder`), each falling back to its built-in default as today. A first install gives the built-in defaults
    (FR-008).

  The legacy keys are never written again and never deleted. `defaultSetup` is written only by `makeDefault()`.
- **Rationale**:
  - There is no migration step that could fail halfway, and nothing is lost (SC-004).
  - Downgrading to the previous version still finds its own keys.
  - The legacy loaders already exist and are tested.
- **Alternatives considered**:
  - Migrate on the first start: write `defaultSetup` and delete the legacy keys. This adds a one-time path that must be
    tested, and it loses data on a downgrade.
  - Keep writing the legacy keys as the default: then `makeDefault()` would need eight writes.

## Decision 4: One SharedPreferences key per symbol setup and per chart view

- **Decision**:
  - `setup.<SYMBOL>` holds one setup as JSON, and `view.<SYMBOL>.<interval>` holds one view as JSON.
  - `AppState.load()` enumerates `prefs.getKeys()` by prefix and decodes every key. A key that cannot be decoded is
    skipped, so its symbol or chart falls back to the default (FR-012).
- **Rationale**:
  - Corruption stays isolated to one symbol or one chart.
  - A gesture rewrites one small value, not a map of hundreds of entries.
  - `SharedPreferences.getInstance()` already holds every key in memory, so 200 decodes at start are negligible (SC-003).
- **Alternatives considered**:
  - One JSON map per kind (`setups`, `views`): one corrupt byte loses every symbol, and every gesture end rewrites the
    whole map.
  - `SharedPreferencesAsync` / `SharedPreferencesWithCache`: a migration of the whole store, out of scope.

## Decision 5: What a remembered view holds

- **Decision**: `RememberedView` has three fields:
  - `visible` (double): the number of candles shown.
  - `lastTime` (`DateTime?`, UTC): the start time of the last candle in view; `null` means "at the newest candle".
  - `rightGap` (double, ≥ 0): the empty area right of the newest candle, used only when `lastTime` is `null`.

  It is captured from `ChartViewport`:
  - When `offset ≤ 0`: `lastTime = null` and `rightGap = -offset`.
  - Otherwise the last visible index is `count - 1 - offset.floor()`: the last candle at least partly in view, which is the
    candle the price legend shows (`ceil(count - offset) - 1`). When it is the newest candle the view counts as at the newest
    candle; otherwise `lastTime` is that candle's time.
  - Changed during implementation (T012): the plan used `offset.round()`, which named the neighbouring candle whenever the
    fraction was 0.5 or more. The flow tests compare the price legend, so the rule has to match it.

  It is restored for the loaded candles:
  - When `lastTime` is `null`: `offset = -rightGap`.
  - Otherwise: the last candle whose time is at or before `lastTime` (or the oldest candle, when every candle is later) gives
    `offset = count - 1 - index`.

  The result is clamped with `ChartViewport.clamp()`.
- **Rationale**:
  - FR-003: a view at the newest candle follows candles formed while away.
  - FR-003: a scrolled-back view returns to the same candle by time, and to the nearest one when it is gone.
  - Edge case: the remembered empty area stays within today's limits.
  - Edge case: candles are counted, not pixels, so a rotation or resize keeps the zoom.
  - Storing a time instead of an index survives new candles and a shorter history.
- **Alternatives considered**:
  - Storing `offset` as is: after new candles it points at different candles (it fails US1 scenario 1).
  - Storing the first visible candle's time: equivalent, but the "at the newest candle" case is naturally expressed by the
    right edge.
  - Storing pixel widths: fails the rotation edge case.

## Decision 6: When the view is saved

- **Decision**: `CandleChart` calls `onViewChanged(RememberedView)` at two moments: at the end of a scale gesture (drag or
  pinch, `onScaleEnd`) and after each wheel zoom step.
  - `AppState.saveView()` ignores a view equal to the stored one.
  - Otherwise it updates the map and writes the key. It does not notify listeners: no widget displays views.

  Live updates (`follow()`) and loads never trigger a save.
- **Rationale**:
  - A web page reload does not run `dispose()`, so saving when the page is left would lose the view (FR-009).
  - Saving at the end of a gesture costs one write per gesture.
  - Not notifying avoids rebuilding the chart page on every save.
- **Alternatives considered**:
  - Saving in `dispose()` or when the route is popped: lost on reload and when the app is killed.
  - Saving on every scale update: many writes per second during a drag.
  - A debounce timer: adds timer state to the widget and to the fake-clock tests, with no benefit over gesture end.

## Decision 7: Applying the remembered view in the chart

- **Decision**: `CandleChart` gains a nullable `initialView`.
  - It is applied in `initState` and whenever `viewResetCount` changes, through `ChartViewport.restore(initialView, candles)`.
    `null` gives the default view `ChartViewport()`: 120 candles at the newest.
  - `ChartScreen` passes `state.viewFor(symbol, _feed.interval)`.
  - The reset counter `ChartScreen` passes is `_feed.viewResetCount + _manualResets`. `_manualResets` is raised after
    "Reset this chart", so the open chart shows the default view at once.
- **Rationale**:
  - The reset trigger of `005` stays the single place where the view is replaced.
  - An interval switch already loads, so it picks up the new interval's view by itself (US1 scenario 3).
  - FR-004: once per load, then `follow()` as today.
- **Alternatives considered**:
  - A `GlobalKey` on `CandleChart` to call a reset method: an imperative call across widgets.
  - Rebuilding `CandleChart` with a new `Key`: it also drops the crosshair and gesture state on every interval switch, and
    it hides the reset rule of `005`.

## Decision 8: Copy on first open

- **Decision**: `ChartScreen.initState()` calls `state.openSymbol(symbol)`. When the symbol has no own setup, it stores a
  copy of the current default setup as `setup.<SYMBOL>`; otherwise it does nothing.
  - It never notifies listeners: the copy equals what `setupFor()` already returned, so nothing on screen changes.
  - It is called from `initState`, during a build, where a notification would rebuild other listeners (the watchlist)
    while the build is running, which Flutter reports as an error.
- **Rationale**: FR-007 says the copy is taken when the symbol is first opened. A later "use as default" must not change a
  symbol that was opened before it, even if that symbol was never edited (US3 scenario 3).
- **Alternatives considered**: copying lazily on the first change. It is simpler, but a symbol opened and left unchanged
  would then follow a later default, which the spec rules out.

## Decision 9: Scope of "Reset this chart"

- **Decision**: `resetSymbol(symbol)` replaces the symbol's setup with a copy of the current default setup and removes the
  remembered views of **every interval** of that symbol (`view.<SYMBOL>.*`). Other symbols stay unchanged.
- **Rationale**: the setup belongs to the symbol (clarification Q1), so "start over" applies to the symbol. Leaving the
  views of the other intervals would keep half of the old state.
- **Alternatives considered**: removing only the view of the interval on screen. It is less destructive, but after a reset
  the other intervals would still open at old positions, which reads as "the reset did not work".

## Decision 10: Where the two actions live in the UI

- **Decision**: at the end of `IndicatorSheet`, two `TextButton`s:
  - "Reset this chart" (`Key('reset-symbol')`);
  - "Make default" (`Key('make-default')`); its dialog explains that only symbols opened for the first time afterwards
    start with this setup.

  Each opens an `AlertDialog` with Cancel and Confirm (`Key('confirm-reset')`, `Key('confirm-make-default')`). After a
  confirmed reset the sheet closes, because its text fields hold the old values, and `ChartScreen` raises `_manualResets`
  through the new `onReset` callback. Both actions take one action and one confirmation (SC-005).
- **Rationale**:
  - The actions concern indicator settings, so they live with them.
  - Closing the sheet avoids re-initializing every text controller.
- **Alternatives considered**:
  - An app bar overflow menu on the chart page: one more menu, separated from the settings it resets.
  - Re-initializing the controllers and keeping the sheet open: more code for no user benefit.

## Decision 11: Versioned JSON

- **Decision**: both stored formats carry `"v": 1`. Decoding works as follows:
  - Any other version, or a malformed or invalid member, makes the whole value unreadable (`null`).
  - A missing member of a setup takes its built-in default, as missing pane types are appended today.
- **Rationale**: the spec edge case requires that data "from a future version" falls back without breaking other symbols.
  Members missing from a v1 setup keep working when a later version adds an indicator type.
- **Alternatives considered**: no version field. A future format change could then not be told apart from corrupt data.
