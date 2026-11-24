# Data Model: Indicator Settings and Visible Range Remembered per Symbol and Interval

Feature: [spec.md](spec.md) · Decisions: [research.md](research.md) · Interfaces: [contracts/per-symbol-settings.md](contracts/per-symbol-settings.md)

## IndicatorSetup (new, `lib/models/indicator_setup.dart`)

An immutable bundle of every indicator setting of one symbol (spec "Indicator setup"; FR-005).

| Field | Type | Default (`IndicatorSetup.defaults`) | Validation |
| --- | --- | --- | --- |
| `indicators` | `List<IndicatorConfig>` (unmodifiable) | `IndicatorConfig.defaults` | ids unique, sorted by period, each period 2–999 |
| `bollinger` | `BollingerConfig` | `BollingerConfig.defaults` | `isValid` |
| `volume` | `VolumeConfig` | `VolumeConfig.defaults` | `isValid` |
| `delta` | `DeltaConfig` | `DeltaConfig.defaults` | `isValid` |
| `cvd` | `CvdConfig` | `CvdConfig.defaults` | `isValid` |
| `rsi` | `RsiConfig` | `RsiConfig.defaults` | `isValid` |
| `macd` | `MacdConfig` | `MacdConfig.defaults` | `isValid` |
| `paneOrder` | `List<ChartPane>` (unmodifiable) | `ChartPane.defaultOrder` | `isValidPaneOrder` |

- `copyWith(...)` replaces any field. `==` and `hashCode` compare every field (lists element by element).
- `toJson()` returns `{"v": 1, "indicators": [...], "bollinger": {...}, "volume": {...}, "delta": {...}, "cvd": {...},
  "rsi": {...}, "macd": {...}, "paneOrder": ["price", ...]}`. Each member uses the existing config's `toJson()`, and the
  pane order uses `ChartPane.name`.
- `IndicatorSetup.fromJson(Object? json)` returns `IndicatorSetup?`:
  - `null` when `json` is not a map, `v` is not `1`, or a present member is malformed or invalid (Decision 11).
  - A missing member takes its default.
  - The pane order goes through `parsePaneOrder()`, so pane types missing from it are appended.
  - Duplicate or out-of-range moving averages make the whole setup `null`.

## ChartKey (new, `lib/models/remembered_view.dart`)

| Field | Type | Note |
| --- | --- | --- |
| `symbol` | `String` | upper case, as in the watchlist (`BTCUSDT`) |
| `interval` | `String` | one of `ChartRoute.intervals` when written by the app |

- `==` / `hashCode` compare both fields.
- `storageKey` is `'view.<symbol>.<interval>'`.
- `ChartKey.parseStorageKey(String key)` returns `ChartKey?`, or `null` when the key does not have the form
  `view.<symbol>.<interval>` with both parts non-empty. The split is on the last `.`.

## RememberedView (new, `lib/models/remembered_view.dart`)

The view of one chart key (spec "Remembered view"; FR-001).

| Field | Type | Meaning | Validation |
| --- | --- | --- | --- |
| `visible` | `double` | number of candles shown | finite, ≥ `RememberedView.minVisible` (10, equal to `ChartViewport.minVisible`; a test asserts the two are equal) |
| `lastTime` | `DateTime?` (UTC) | start time of the last candle in view; `null` = at the newest candle | — |
| `rightGap` | `double` | empty area right of the newest candle, in candles; used only when `lastTime == null` | finite, ≥ 0; ignored and read as 0 when `lastTime != null` |

- `RememberedView.atNewest` (`const RememberedView(visible: 120)`) is the default view; it equals `ChartViewport()`.
- `toJson()` returns `{"v": 1, "visible": 40.0, "rightGap": 0.0}`, plus `"lastTime": <milliseconds since epoch, UTC>` when
  set.
- `RememberedView.fromJson(Object? json)` returns `RememberedView?`: `null` for another version, a missing or invalid
  `visible`, a negative or non-finite `rightGap`, or a `lastTime` that is not an integer. A stored `rightGap` next to a
  `lastTime` is not an error: it is ignored and the value is read with `rightGap: 0`, and `toJson()` never writes both.
- `==` / `hashCode` compare all three fields.

### Conversions (pure, `lib/widgets/chart_viewport.dart`; Decision 5)

| Function | Input | Output |
| --- | --- | --- |
| `ChartViewport.remember(List<Candle> candles)` (instance method) | the view and the candles shown | `RememberedView`. `offset ≤ 0` or no candles → `lastTime: null, rightGap: max(0, -offset)`. Otherwise `i = count - 1 - offset.floor()` clamped (the last, possibly partly visible, candle: the one the price legend shows, `ceil(count - offset) - 1`) to `0..count-1`; `i == count - 1` → at the newest candle with `rightGap: 0`; else `lastTime: candles[i].time` |
| `ChartViewport.restore(RememberedView? view, List<Candle> candles)` (static) | a remembered view or `null` | `ChartViewport` clamped for `candles.length`. `null` → `ChartViewport()`. `lastTime == null` → `offset: -rightGap`. Else `i` = last index with `time ≤ lastTime`, or 0 when every candle is later; `offset: count - 1 - i` |

Round trip: for any clamped view `v` whose `offset` is an integer or `≤ 0`,
`ChartViewport.restore(v.remember(c), c) == v` with the same candles `c` (tested).

## AppState (changed, `lib/state/app_state.dart`)

| Member | Before | After |
| --- | --- | --- |
| default setup | the eight global fields | `IndicatorSetup _defaultSetup`, getter `defaultSetup` |
| setups | — | `Map<String, IndicatorSetup> _setups` (symbol → own setup) |
| views | — | `Map<ChartKey, RememberedView> _views` |
| watchlist, language | unchanged | unchanged (FR-011) |

### State transitions of one symbol's setup

```mermaid
stateDiagram-v2
  [*] --> NoOwnSetup
  NoOwnSetup --> OwnSetup: openSymbol() copies defaultSetup
  NoOwnSetup --> OwnSetup: a mutator on this symbol (copy of defaultSetup, then the change)
  OwnSetup --> OwnSetup: a valid mutator (setup.SYMBOL written)
  OwnSetup --> OwnSetup: resetSymbol() (copy of defaultSetup, views removed)
  OwnSetup --> OwnSetup: makeDefault() (defaultSetup = this setup; no symbol changes)
  OwnSetup --> NoOwnSetup: stored setup unreadable at the next load
```

A mutator called on a symbol without its own setup starts from a copy of the default. This keeps the API total, for tests
and for a chart restored before `openSymbol()` has run.

### Loading (`AppState.load()`)

1. Watchlist and language as today.
2. Default setup (Decision 3): the `defaultSetup` key, then the built-in defaults when it is unreadable, then the legacy keys
   when it is absent.
3. `setup.*` keys → `_setups`; unreadable entries are skipped.
4. `view.*` keys → `_views`; unreadable entries or keys are skipped.
5. `notifyListeners()` once.

## Stored data (SharedPreferences)

| Key | Type | Content | Written by |
| --- | --- | --- | --- |
| `defaultSetup` | JSON string (`IndicatorSetup` v1) | the default setup | `makeDefault()` |
| `setup.<SYMBOL>` | JSON string (`IndicatorSetup` v1) | the symbol's own setup | `openSymbol()` (first open), every valid mutator, `resetSymbol()` |
| `view.<SYMBOL>.<interval>` | JSON string (`RememberedView` v1) | the chart's view | `saveView()`; removed by `resetSymbol()` |
| `indicators`, `bollinger`, `volume`, `delta`, `cvd`, `rsi`, `macd`, `paneOrder` | as today | the setup of earlier versions | never (read only while `defaultSetup` is absent) |
| `watchlist`, `language` | as today | unchanged | as today |

Example (`setup.BTCUSDT`):

```json
{"v":1,"indicators":[{"type":"sma","period":20,"color":4294940672}],"bollinger":{"enabled":true,"period":20,"multiplier":2.0},
 "volume":{"enabled":true,"maPeriod":20},"delta":{"enabled":false},"cvd":{"enabled":false,"reset":"none"},
 "rsi":{"enabled":false,"period":14},"macd":{"enabled":false,"fast":12,"slow":26,"signal":9},
 "paneOrder":["price","volume","delta","rsi","macd"]}
```

The member layouts are those of the existing `toJson()` methods. The example shows their shape and is not a separate
contract.
