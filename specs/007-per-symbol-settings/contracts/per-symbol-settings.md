# Contract: Per-Symbol Settings and Remembered Views

Feature: [../spec.md](../spec.md) · Data model: [../data-model.md](../data-model.md) · Decisions: [../research.md](../research.md)

These are the interfaces between the parts of the app that this feature adds or changes. Tests are written against them.

## AppState (`lib/state/app_state.dart`)

### Reading

| Member | Returns |
| --- | --- |
| `IndicatorSetup get defaultSetup` | the default setup |
| `IndicatorSetup setupFor(String symbol)` | the symbol's own setup, else `defaultSetup` |
| `bool hasOwnSetup(String symbol)` | whether the symbol has its own setup |
| `RememberedView? viewFor(String symbol, String interval)` | the remembered view, else `null` (the default view) |

Removed: the getters `indicators`, `bollinger`, `volume`, `delta`, `cvd`, `rsi`, `macd`, `paneOrder`.

### Setup mutators (per symbol)

The signatures are today's with `String symbol` added first:

```dart
Future<bool> addIndicator(String symbol, IndicatorConfig config);
Future<void> removeIndicator(String symbol, String id);
Future<bool> setBollinger(String symbol, BollingerConfig config);
Future<bool> setVolume(String symbol, VolumeConfig config);
Future<bool> setDelta(String symbol, DeltaConfig config);
Future<bool> setCvd(String symbol, CvdConfig config);
Future<bool> setRsi(String symbol, RsiConfig config);
Future<bool> setMacd(String symbol, MacdConfig config);
Future<bool> setPaneOrder(String symbol, List<ChartPane> order);
Future<bool> movePaneBy(String symbol, ChartPane pane, int step);
```

Rules (CLAUDE.md "AppState mutators", now per symbol):

1. **Invalid input**: return `false` and change nothing. The invalid cases are the same as today.
2. **Unchanged input**: return `true` without a notification or a write. `removeIndicator` with an unknown id returns and
   does nothing.
3. **Valid change**:
   - The symbol's setup, or a copy of `defaultSetup` when it has none, gets the change.
   - `notifyListeners()`, then `SettingsStore.saveSetup(symbol, setup)`; return `true`.
4. **Isolation**: neither `defaultSetup` nor any other symbol changes (FR-006).

### Lifecycle and actions

| Method | Effect | Notifies | Writes |
| --- | --- | --- | --- |
| `Future<void> openSymbol(String symbol)` | when the symbol has no own setup: stores a copy of `defaultSetup` as its own; otherwise nothing | never (safe from `initState`) | `setup.<SYMBOL>` (only on the copy) |
| `Future<void> saveView(String symbol, String interval, RememberedView view)` | when it differs from the stored view: stores it | never | `view.<SYMBOL>.<interval>` |
| `Future<void> resetSymbol(String symbol)` | own setup = copy of `defaultSetup`; removes the views of every interval of the symbol | yes | `setup.<SYMBOL>`; removes `view.<SYMBOL>.*` |
| `Future<void> makeDefault(String symbol)` | `defaultSetup = setupFor(symbol)`; no symbol's own setup changes | yes, when it changed | `defaultSetup` |

`load()`: see [data-model.md](../data-model.md) "Loading".

## SettingsStore (`lib/data/settings_store.dart`)

| Method | Contract |
| --- | --- |
| `Future<({bool present, IndicatorSetup? setup})> loadDefaultSetup()` | `present: false` when the key is absent. `present: true, setup: null` when the stored value is unreadable or of another type |
| `Future<void> saveDefaultSetup(IndicatorSetup setup)` | writes `defaultSetup` |
| `Future<IndicatorSetup> loadLegacySetup()` | builds a setup from the legacy keys with today's loaders; each missing or unreadable part takes its default |
| `Future<Map<String, IndicatorSetup>> loadSetups()` | every readable `setup.<SYMBOL>`; unreadable keys and empty symbols are skipped |
| `Future<void> saveSetup(String symbol, IndicatorSetup setup)` | writes `setup.<SYMBOL>` |
| `Future<Map<ChartKey, RememberedView>> loadViews()` | every readable `view.<SYMBOL>.<interval>`; unreadable values and keys are skipped |
| `Future<void> saveView(ChartKey key, RememberedView view)` | writes `key.storageKey` |
| `Future<void> removeViews(String symbol)` | removes every `view.<SYMBOL>.*` key |

- **Removed**: `saveIndicators`, `saveBollinger`, `saveVolume`, `saveDelta`, `saveCvd`, `saveRsi`, `saveMacd`,
  `savePaneOrder`. The legacy keys are never written again.
- **Kept**: the legacy `load*` methods, used by `loadLegacySetup()`.
- **Errors**: no method throws for stored data. A value of the wrong type under a key counts as unreadable.

## ChartViewport (`lib/widgets/chart_viewport.dart`)

```dart
RememberedView remember(List<Candle> candles);
static ChartViewport restore(RememberedView? view, List<Candle> candles);
```

The rules are those of data-model "Conversions". Both functions are pure, and the result of `restore` is clamped for
`candles.length`.

## CandleChart (`lib/widgets/candle_chart.dart`)

New constructor parameters:

| Parameter | Type | Contract |
| --- | --- | --- |
| `initialView` | `RememberedView?` | applied with `ChartViewport.restore` in `initState` and whenever `viewResetCount` changes. It is ignored at other times, including when only this parameter changes |
| `onViewChanged` | `ValueChanged<RememberedView>?` | called with `_view.remember(candles)` after a scale gesture ends (`onScaleEnd`) and after each wheel zoom step. Never called for live updates, loads or the crosshair |

Unchanged: `follow()` between resets, the long-press crosshair and the empty-area limits (FR-004).

## ChartScreen (`lib/screens/chart_screen.dart`)

- `initState`: `unawaited(state.openSymbol(symbol))` before the feed starts.
- Chart: `CandleChart(viewResetCount: _feed.viewResetCount + _manualResets, initialView: state.viewFor(symbol,
  _feed.interval), onViewChanged: _saveView, ...)`.
- `_saveView(view)` ignores the view while `_feed.loading` is true. During an interval switch the chart still shows the
  previous interval's candles until the new load succeeds, while `_feed.interval` already names the new interval, so a
  view saved then would land under the wrong chart key. Otherwise it calls `state.saveView(symbol, _feed.interval, view)`.
- `_manualResets` (an `int`, raised by `onReset`) exists only together with the reset action (US3); before that the
  chart gets `viewResetCount: _feed.viewResetCount`.
- Indicators: computed from `state.setupFor(symbol)`.
- Indicator sheet: `IndicatorSheet(state: ..., symbol: ..., onReset: () => setState(() => _manualResets++))`.

## IndicatorSheet (`lib/widgets/indicator_sheet.dart`)

Constructor: `IndicatorSheet({required AppState state, required String symbol, VoidCallback? onReset})`.

- Every read uses `state.setupFor(symbol)`, and every change calls a mutator with `symbol`.
- **Reset**: `TextButton(key: Key('reset-symbol'))` opens an `AlertDialog`.
  - Cancel: `Key('cancel-reset')` closes the dialog and changes nothing.
  - Confirm: `Key('confirm-reset')` runs `resetSymbol(symbol)`, then `onReset?.call()`, then closes the dialog and the sheet.
- **Make default**: `TextButton(key: Key('make-default'))` opens an `AlertDialog`.
  - Cancel: `Key('cancel-make-default')`.
  - Confirm: `Key('confirm-make-default')` runs `makeDefault(symbol)` and closes the dialog; the sheet stays open.

## AppStrings (`lib/l10n/app_strings.dart`; zh-Hant and en, FR-013)

| Member | Use |
| --- | --- |
| `String get resetChart` | reset button |
| `String resetChartMessage(String symbol)` | reset dialog text: the symbol's indicators return to the default setup and all of its charts to the default view |
| `String get makeDefault` | "make default" button |
| `String makeDefaultMessage(String symbol)` | dialog text: symbols opened for the first time from now on start with this symbol's setup; others stay unchanged |
| `String get cancel` | dialog cancel |
| `String get confirm` | dialog confirm |

The dialog titles reuse `resetChart` and `makeDefault`. The symbol is passed in as is.
